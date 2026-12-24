-- =====================================================================
-- CADASTRO RECONHECIDO NO AGENDAMENTO ONLINE: quem já é paciente (pelo WhatsApp
-- ou CPF) não precisa digitar CEP/endereço de novo. O endereço fica guardado
-- no cadastro e o pedido já usa ele. Pode rodar quantas vezes quiser.
-- =====================================================================
create or replace function cliente_publico(p_apelido text, p_telefone text default null,
  p_cpf text default null, p_nome text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c clinicas; pt pacientes; tel text; cpfn text; nm text; n int;
  de text := 'áàâãäéèêëíìîïóòôõöúùûüç'; para text := 'aaaaaeeeeiiiiooooouuuuc';
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return jsonb_build_object('existe', false); end if;
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  cpfn := regexp_replace(coalesce(p_cpf, ''), '\D', '', 'g');
  if length(tel) in (10, 11) or length(cpfn) = 11 then
    select * into pt from pacientes
     where clinica_id = c.id and coalesce(ativo, true)
       and ((length(tel) in (10, 11) and regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel)
         or (length(cpfn) = 11 and regexp_replace(coalesce(cpf, ''), '\D', '', 'g') = cpfn))
     order by criado_em limit 1;
    if found then
      return jsonb_build_object('existe', true, 'primeiro_nome', split_part(pt.nome, ' ', 1), 'bairro', nullif(pt.bairro, ''),
        'tem_endereco', (nullif(pt.rua, '') is not null and nullif(pt.numero, '') is not null));
    end if;
    return jsonb_build_object('existe', false);
  end if;
  -- Só o nome: não entrega nada, apenas avisa que há um cadastro igual (para a pessoa confirmar com WhatsApp ou CPF)
  nm := translate(lower(trim(coalesce(p_nome, ''))), de, para);
  if length(nm) >= 8 and position(' ' in nm) > 0 then
    select count(*) into n from pacientes where clinica_id = c.id and translate(lower(trim(nome)), de, para) = nm;
    if n >= 1 then return jsonb_build_object('existe', false, 'nome_igual', true); end if;
  end if;
  return jsonb_build_object('existe', false);
end $$;
grant execute on function cliente_publico(text, text, text, text) to anon, authenticated;

drop function if exists solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int, text, text, text, text, text, text, text);
create or replace function solicitar_agendamento(
  p_apelido text, p_servico uuid, p_data date, p_hora text,
  p_nome text, p_telefone text, p_modalidade text, p_endereco text, p_obs text, p_pacote_sessoes int default null,
  p_cep text default null, p_rua text default null, p_numero text default null, p_bairro text default null,
  p_complemento text default null, p_referencia text default null, p_cidade text default null,
  p_cpf text default null) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare
  c clinicas; s servicos; tel text; cpfn text; pac uuid; pendentes int; mod text; obs text; endereco text; pt pacientes;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível.'); end if;
  select * into s from servicos where id = p_servico and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Dados mínimos e limites contra abuso
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  if length(tel) not between 10 and 11 then return jsonb_build_object('ok', false, 'erro', 'WhatsApp inválido.'); end if;
  if length(trim(coalesce(p_nome, ''))) < 3 then return jsonb_build_object('ok', false, 'erro', 'Informe seu nome completo.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 or length(p_nome) > 100 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  -- O horário ainda precisa estar livre
  if p_hora not in (select horarios_livres(p_apelido, p_data, p_servico)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.');
  end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;

  -- Paciente: usa o cadastro existente pelo telefone (ou CPF), ou cria um novo
  cpfn := regexp_replace(coalesce(p_cpf, ''), '\D', '', 'g');
  select id into pac from pacientes
   where clinica_id = c.id and (regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel
        or (length(cpfn) = 11 and regexp_replace(coalesce(cpf, ''), '\D', '', 'g') = cpfn))
   order by ativo desc, criado_em limit 1;
  if pac is null then
    insert into pacientes (clinica_id, nome, telefone, origem, criado_por, cpf)
    values (c.id, trim(p_nome),
            '(' || substr(tel, 1, 2) || ') ' || case when length(tel) = 11
              then substr(tel, 3, 5) || '-' || substr(tel, 8) else substr(tel, 3, 4) || '-' || substr(tel, 7) end,
            'Agendamento online', null, case when length(cpfn) = 11 then cpfn end)
    returning id into pac;
  end if;

  -- Endereço informado pelo CEP: completa o cadastro do paciente (só o que estiver vazio)
  if coalesce(p_rua, '') <> '' then
    update pacientes set
      cep = coalesce(nullif(cep, ''), left(regexp_replace(p_cep, '[^0-9-]', '', 'g'), 9)),
      rua = coalesce(nullif(rua, ''), left(regexp_replace(p_rua, '[<>]', '', 'g'), 120)),
      numero = coalesce(nullif(numero, ''), left(regexp_replace(p_numero, '[<>]', '', 'g'), 20)),
      bairro = coalesce(nullif(bairro, ''), left(regexp_replace(p_bairro, '[<>]', '', 'g'), 80)),
      complemento = coalesce(nullif(complemento, ''), left(regexp_replace(p_complemento, '[<>]', '', 'g'), 80)),
      referencia = coalesce(nullif(referencia, ''), left(regexp_replace(p_referencia, '[<>]', '', 'g'), 150)),
      cidade = coalesce(nullif(cidade, ''), left(regexp_replace(p_cidade, '[<>]', '', 'g'), 60))
    where id = pac;
  end if;

  -- Sem endereço novo informado: usa o que já está no cadastro
  endereco := nullif(trim(coalesce(p_endereco, '')), '');
  if endereco is null and mod = 'domicilio' then
    select * into pt from pacientes where id = pac;
    endereco := nullif(concat_ws(' – ', nullif(concat_ws(', ', nullif(pt.rua, ''), nullif(pt.numero, '')), ''), nullif(pt.complemento, ''),
      nullif(pt.bairro, ''), nullif(pt.cidade, ''), case when nullif(pt.cep, '') is not null then 'CEP ' || pt.cep end,
      case when nullif(pt.referencia, '') is not null then 'Ref.: ' || pt.referencia end), '');
  end if;

  -- No máximo 3 pedidos pendentes por pessoa
  select count(*) into pendentes from agendamentos
   where clinica_id = c.id and paciente_id = pac and status = 'solicitado' and data >= current_date;
  if pendentes >= 3 then
    return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação. Fale com a clínica pelo WhatsApp.');
  end if;

  obs := concat_ws(E'\n',
    'Pedido online de ' || trim(p_nome) || '.',
    case when endereco is not null then 'Endereço: ' || endereco end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || trim(p_obs) end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por, pacote_sessoes)
  values (c.id, pac, s.id, p_data, p_hora::time, s.duracao_min, mod,
          case mod when 'clinica' then s.preco_clinica when 'online' then s.preco_online else s.preco_domicilio end,
          'solicitado', 'online', obs, null,
          case when p_pacote_sessoes between 2 and 50 then p_pacote_sessoes end);

  return jsonb_build_object('ok', true);
end $$;
grant execute on function solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int, text, text, text, text, text, text, text, text) to anon, authenticated;

create or replace function agendar_sessao_pacote(p_pacote uuid, p_servico uuid, p_data date, p_hora text,
  p_modalidade text, p_endereco text, p_obs text) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; s servicos; usadas int; agendadas int; pendentes int; mod text; obs text; endereco text; pt pacientes;
begin
  select * into v from pacotes_paciente where id = p_pacote for update;
  if not found or v.cancelado then return jsonb_build_object('ok', false, 'erro', 'Pacote não encontrado.'); end if;
  select * into c from clinicas where id = v.clinica_id and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível. Fale pelo WhatsApp.'); end if;
  if v.validade is not null and v.validade < current_date then
    return jsonb_build_object('ok', false, 'erro', 'Este pacote venceu. Fale pelo WhatsApp para renovar.'); end if;
  if p_data is null or (v.validade is not null and p_data > v.validade) then
    return jsonb_build_object('ok', false, 'erro', 'Escolha uma data dentro da validade do pacote.'); end if;

  -- Serviço: o do pacote; se o pacote vale para qualquer serviço, o escolhido
  select * into s from servicos where id = coalesce(v.servico_id, p_servico) and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Sessões sobrando (feitas + agendadas + pedidos pendentes)
  select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou')),
         count(*) filter (where a.status in ('agendado', 'confirmado', 'solicitado'))
    into usadas, agendadas from agendamentos a where a.pacote_paciente_id = v.id;
  usadas := usadas + coalesce(v.sessoes_anteriores, 0);
  if usadas + agendadas >= v.sessoes_total then
    return jsonb_build_object('ok', false, 'erro', 'Todas as sessões deste pacote já estão feitas ou agendadas.'); end if;
  select count(*) into pendentes from agendamentos where pacote_paciente_id = v.id and status = 'solicitado';
  if pendentes >= 2 then return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  if p_hora not in (select horarios_livres(c.apelido, p_data, s.id)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.'); end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;
  endereco := nullif(trim(coalesce(p_endereco, '')), '');
  if endereco is null and mod = 'domicilio' then
    select * into pt from pacientes where id = v.paciente_id;
    endereco := nullif(concat_ws(' – ', nullif(concat_ws(', ', nullif(pt.rua, ''), nullif(pt.numero, '')), ''), nullif(pt.complemento, ''),
      nullif(pt.bairro, ''), nullif(pt.cidade, ''), case when nullif(pt.cep, '') is not null then 'CEP ' || pt.cep end,
      case when nullif(pt.referencia, '') is not null then 'Ref.: ' || pt.referencia end), '');
  end if;
  obs := concat_ws(E'\n', 'Sessão do pacote "' || v.nome || '" pedida pelo link do pacote.',
    case when endereco is not null then 'Endereço: ' || regexp_replace(endereco, '[<>]', '', 'g') end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || regexp_replace(trim(p_obs), '[<>]', '', 'g') end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, pacote_paciente_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por)
  values (c.id, v.paciente_id, s.id, v.id, p_data, p_hora::time, s.duracao_min, mod, null, 'solicitado', 'online', obs, null);
  return jsonb_build_object('ok', true);
end $$;
grant execute on function agendar_sessao_pacote(uuid, uuid, date, text, text, text, text) to anon, authenticated;

create or replace function pacote_publico(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; pac pacientes; usadas int; agendadas int;
begin
  select * into v from pacotes_paciente where id = p_id;
  if not found then return null; end if;
  select * into c from clinicas where id = v.clinica_id and ativo;
  if not found then return null; end if;
  select * into pac from pacientes where id = v.paciente_id;
  select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou')),
         count(*) filter (where a.status in ('agendado', 'confirmado', 'solicitado'))
    into usadas, agendadas from agendamentos a where a.pacote_paciente_id = v.id;
  usadas := usadas + coalesce(v.sessoes_anteriores, 0);
  return jsonb_build_object('servico_id', v.servico_id,
    'nome', v.nome, 'sessoes_total', v.sessoes_total, 'usadas', usadas, 'agendadas', agendadas,
    'restantes', greatest(v.sessoes_total - usadas, 0), 'validade', v.validade, 'data_compra', v.data_compra,
    'cancelado', v.cancelado, 'tem_endereco', (nullif(pac.rua, '') is not null and nullif(pac.numero, '') is not null), 'paciente', split_part(coalesce(pac.nome, ''), ' ', 1),
    'sessoes', (select coalesce(jsonb_agg(jsonb_build_object('data', a.data, 'hora', to_char(a.hora, 'HH24:MI'), 'status', a.status)
                  order by a.data, a.hora), '[]'::jsonb)
                from agendamentos a where a.pacote_paciente_id = v.id and a.status <> 'cancelado'),
    'clinica', jsonb_build_object('nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp,
      'instagram', c.instagram, 'apelido', c.apelido, 'online_ativo', c.online_ativo, 'tipo', c.tipo, 'vocabulario', c.vocabulario,
      'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara, 'cor_fundo', c.cor_fundo,
      'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
      'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto));
end $$;
grant execute on function pacote_publico(uuid) to anon, authenticated;
