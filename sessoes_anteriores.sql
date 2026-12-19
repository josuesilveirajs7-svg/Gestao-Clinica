-- =====================================================================
-- SESSÕES FEITAS ANTES DO SISTEMA: o pacote guarda quantas sessões o cliente
-- já tinha feito antes de entrar no app. Elas contam como "usadas".
-- Pode rodar quantas vezes quiser.
-- =====================================================================
alter table pacotes_paciente add column if not exists sessoes_anteriores int not null default 0;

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
  obs := concat_ws(E'\n', 'Sessão do pacote "' || v.nome || '" pedida pelo link do pacote.',
    case when nullif(trim(p_endereco), '') is not null then 'Endereço informado: ' || regexp_replace(trim(p_endereco), '[<>]', '', 'g') end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || regexp_replace(trim(p_obs), '[<>]', '', 'g') end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, pacote_paciente_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por)
  values (c.id, v.paciente_id, s.id, v.id, p_data, p_hora::time, s.duracao_min, mod, null, 'solicitado', 'online', obs, null);
  return jsonb_build_object('ok', true);
end $$;
grant execute on function agendar_sessao_pacote(uuid, uuid, date, text, text, text, text) to anon, authenticated;

-- =====================================================================
-- Ajuste dos pacotes do paciente que comprou antes do sistema (10 sessões cada)
--  Fisioterapia traumato-ortopédica -> 7 restantes (3 já feitas), nenhuma agendada
--  Liberação miofascial             -> 3 restantes (7 já feitas; a agendada está dentro dos 3)
-- Não mexe na agenda nem no financeiro. Troque o nome se o paciente for outro.
-- =====================================================================
do $$
declare
  v_nome text := 'Thiago Roberto Coradi';
  v_total int := 10;
  v_pac uuid; v_n int; r record; pk pacotes_paciente; v_usadas int;
begin
  select count(*) into v_n from pacientes where nome ilike '%' || v_nome || '%';
  if v_n <> 1 then raise exception 'Achei % pacientes com o nome "%". Confira o nome no começo do arquivo.', v_n, v_nome; end if;
  select id into v_pac from pacientes where nome ilike '%' || v_nome || '%';

  for r in select * from (values ('%traumato%', 7), ('%miofascial%', 3)) t(padrao, restantes) loop
    select count(*) into v_n from pacotes_paciente
     where paciente_id = v_pac and not coalesce(cancelado, false) and nome ilike r.padrao;
    if v_n <> 1 then raise exception 'Esperava 1 pacote "%" ativo e achei %.', r.padrao, v_n; end if;
    select * into pk from pacotes_paciente
     where paciente_id = v_pac and not coalesce(cancelado, false) and nome ilike r.padrao;

    select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou'))
      into v_usadas from agendamentos a join clinicas c on c.id = a.clinica_id where a.pacote_paciente_id = pk.id;

    update pacotes_paciente set sessoes_total = v_total,
      sessoes_anteriores = greatest(v_total - r.restantes - v_usadas, 0),
      observacoes = case when coalesce(observacoes, '') like '%Sessões anteriores ao sistema%' then observacoes
        else regexp_replace(concat_ws(E'\n', nullif(observacoes, ''), 'Sessões anteriores ao sistema: ' || greatest(v_total - r.restantes - v_usadas, 0) || ' já feitas antes do app.'), '(^|\n)Ajuste de sessões:[^\n]*', '', 'g') end
     where id = pk.id;
  end loop;
end $$;

-- Conferência: deve mostrar total 10 e restantes 7 e 3
select pk.nome, pk.sessoes_total,
       pk.sessoes_anteriores + count(*) filter (where a.status = 'atendido') as usadas,
       pk.sessoes_total - pk.sessoes_anteriores - count(*) filter (where a.status = 'atendido') as restantes,
       count(*) filter (where a.status in ('agendado','confirmado','solicitado')) as agendadas
from pacotes_paciente pk join pacientes p on p.id = pk.paciente_id
left join agendamentos a on a.pacote_paciente_id = pk.id
where p.nome ilike '%Thiago Roberto Coradi%' and not coalesce(pk.cancelado, false)
group by pk.id, pk.nome, pk.sessoes_total, pk.sessoes_anteriores;

-- =====================================================================
-- ASSINATURA NO RECIBO: imagem da assinatura da clínica (aparece em todos os
-- recibos). Envie a imagem em Configurações > Dados do recibo > Enviar assinatura.
-- =====================================================================
alter table clinicas add column if not exists assinatura_url text;
