-- =====================================================================
-- ACOMPANHAR PACOTE: o paciente vê pelo link quantas sessões fez,
-- quantas estão agendadas e quantas faltam. O link usa o código do
-- pacote (longo e impossível de adivinhar). Não mostra nada clínico.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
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
  return jsonb_build_object('servico_id', v.servico_id,
    'nome', v.nome, 'sessoes_total', v.sessoes_total, 'usadas', usadas, 'agendadas', agendadas,
    'restantes', greatest(v.sessoes_total - usadas, 0), 'validade', v.validade, 'data_compra', v.data_compra,
    'cancelado', v.cancelado, 'paciente', split_part(coalesce(pac.nome, ''), ' ', 1),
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

-- Agendar uma sessão do pacote pelo link do pacote (sem pagar de novo).
-- O paciente e o serviço vêm do próprio pacote; o horário precisa estar livre
-- e o pacote precisa ter sessão sobrando.
create or replace function agendar_sessao_pacote(p_pacote uuid, p_servico uuid, p_data date, p_hora text,
  p_modalidade text, p_endereco text, p_obs text) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; s servicos; usadas int; agendadas int; pendentes int; mod text; obs text;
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
  obs := concat_ws(E'\n', 'Sessão do pacote "' || v.nome || '" pedida pelo link do pacote.',
    case when nullif(trim(p_endereco), '') is not null then 'Endereço informado: ' || regexp_replace(trim(p_endereco), '[<>]', '', 'g') end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || regexp_replace(trim(p_obs), '[<>]', '', 'g') end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, pacote_paciente_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por)
  values (c.id, v.paciente_id, s.id, v.id, p_data, p_hora::time, s.duracao_min, mod, null, 'solicitado', 'online', obs, null);
  return jsonb_build_object('ok', true);
end $$;
grant execute on function agendar_sessao_pacote(uuid, uuid, date, text, text, text, text) to anon, authenticated;
