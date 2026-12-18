-- =====================================================================
-- PACOTE PEDIDO PELO SITE: o agendamento guarda que o cliente quer fechar
-- um pacote (5, 10 sessões...). Na Agenda aparece o botão para vender o
-- pacote e essa sessão já entra nele. Pode rodar quantas vezes quiser.
-- =====================================================================
alter table agendamentos add column if not exists pacote_sessoes int;

drop function if exists solicitar_agendamento(text, uuid, date, text, text, text, text, text, text);
drop function if exists solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int);
create or replace function solicitar_agendamento(
  p_apelido text, p_servico uuid, p_data date, p_hora text,
  p_nome text, p_telefone text, p_modalidade text, p_endereco text, p_obs text, p_pacote_sessoes int default null,
  p_cep text default null, p_rua text default null, p_numero text default null, p_bairro text default null,
  p_complemento text default null, p_referencia text default null, p_cidade text default null) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare
  c clinicas; s servicos; tel text; pac uuid; pendentes int; mod text; obs text;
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

  -- Paciente: usa o cadastro existente pelo telefone, ou cria um novo
  select id into pac from pacientes
   where clinica_id = c.id and regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel
   order by ativo desc, criado_em limit 1;
  if pac is null then
    insert into pacientes (clinica_id, nome, telefone, origem, criado_por)
    values (c.id, trim(p_nome),
            '(' || substr(tel, 1, 2) || ') ' || case when length(tel) = 11
              then substr(tel, 3, 5) || '-' || substr(tel, 8) else substr(tel, 3, 4) || '-' || substr(tel, 7) end,
            'Agendamento online', null)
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

  -- No máximo 3 pedidos pendentes por pessoa
  select count(*) into pendentes from agendamentos
   where clinica_id = c.id and paciente_id = pac and status = 'solicitado' and data >= current_date;
  if pendentes >= 3 then
    return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação. Fale com a clínica pelo WhatsApp.');
  end if;

  obs := concat_ws(E'\n',
    'Pedido online de ' || trim(p_nome) || '.',
    case when nullif(trim(p_endereco), '') is not null then 'Endereço informado: ' || trim(p_endereco) end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || trim(p_obs) end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por, pacote_sessoes)
  values (c.id, pac, s.id, p_data, p_hora::time, s.duracao_min, mod,
          case mod when 'clinica' then s.preco_clinica when 'online' then s.preco_online else s.preco_domicilio end,
          'solicitado', 'online', obs, null,
          case when p_pacote_sessoes between 2 and 50 then p_pacote_sessoes end);

  return jsonb_build_object('ok', true);
end $$;
grant execute on function solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int, text, text, text, text, text, text, text) to anon, authenticated;
