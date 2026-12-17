-- =====================================================================
-- online.sql — Parte 8: agendamento online pelo paciente
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Segurança: a página pública NÃO acessa as tabelas. Ela só chama 3 funções
-- que devolvem o mínimo necessário (marca, serviços e horários livres) e
-- gravam um PEDIDO, que a clínica confirma na agenda.
-- =====================================================================

-- ---------- 1. Opções da clínica ----------
alter table clinicas add column if not exists online_ativo          boolean default false;
alter table clinicas add column if not exists online_mostrar_preco  boolean default false; -- COFFITO: cuidado com preço em divulgação
alter table clinicas add column if not exists online_antecedencia_h int default 2;         -- horas mínimas antes do horário
alter table clinicas add column if not exists online_dias           int default 30;        -- até quantos dias à frente

-- ---------- 2. Novo status "solicitado" (pedido online) ----------
alter table agendamentos drop constraint if exists agendamentos_status_check;
alter table agendamentos add constraint agendamentos_status_check
  check (status in ('solicitado','agendado','confirmado','atendido','faltou','cancelado'));
alter table agendamentos add column if not exists origem text default 'clinica';  -- clinica ou online

-- ---------- 3. Dados públicos da clínica (marca e serviços) ----------
create or replace function agenda_publica(p_apelido text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c clinicas;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return null; end if;
  return jsonb_build_object(
    'nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp,
    'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara,
    'cor_fundo', c.cor_fundo, 'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
    'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto,
    'modalidades', c.modalidades, 'horarios', c.horarios, 'online_dias', c.online_dias,
    'mostrar_preco', c.online_mostrar_preco,
    'servicos', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', s.id, 'nome', s.nome, 'descricao', s.descricao, 'duracao_min', s.duracao_min,
        'modalidades', s.modalidades, 'categoria', cat.nome,
        'preco_clinica',   case when c.online_mostrar_preco then s.preco_clinica end,
        'preco_domicilio', case when c.online_mostrar_preco then s.preco_domicilio end,
        'preco_online',    case when c.online_mostrar_preco then s.preco_online end
      ) order by cat.ordem nulls last, s.nome), '[]'::jsonb)
      from servicos s left join categorias cat on cat.id = s.categoria_id
      where s.clinica_id = c.id and s.ativo));
end $$;

-- ---------- 4. Horários livres de um dia para um serviço ----------
-- Considera: horário de atendimento, folga de deslocamento, atendimentos,
-- pedidos pendentes, bloqueios e a antecedência mínima. Passo de 30 min.
create or replace function horarios_livres(p_apelido text, p_data date, p_servico uuid) returns setof text
language plpgsql stable security definer set search_path = public as $$
declare
  c clinicas; dur int; faixa jsonb; ini int; fim int; t int;
  agora timestamp := now() at time zone 'America/Fortaleza';
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return; end if;
  select duracao_min into dur from servicos where id = p_servico and clinica_id = c.id and ativo;
  if not found then return; end if;
  if p_data < agora::date or p_data > agora::date + c.online_dias then return; end if;

  faixa := c.horarios -> extract(dow from p_data)::int::text;
  if faixa is null then return; end if;
  if exists (select 1 from bloqueios b where b.clinica_id = c.id and b.data = p_data and b.hora_inicio is null) then return; end if;

  ini := (extract(epoch from (faixa->>0)::time) / 60)::int;
  fim := (extract(epoch from (faixa->>1)::time) / 60)::int;
  t := ini;
  while t + dur <= fim loop
    if p_data + make_interval(mins => t) >= agora + make_interval(hours => c.online_antecedencia_h)
       and not exists (
         select 1 from agendamentos a
          where a.clinica_id = c.id and a.data = p_data and a.status not in ('cancelado','faltou')
            and t < (extract(epoch from a.hora) / 60)::int + a.duracao_min + c.intervalo_min
            and (extract(epoch from a.hora) / 60)::int < t + dur + c.intervalo_min)
       and not exists (
         select 1 from bloqueios b
          where b.clinica_id = c.id and b.data = p_data and b.hora_inicio is not null
            and t < (extract(epoch from b.hora_fim) / 60)::int
            and (extract(epoch from b.hora_inicio) / 60)::int < t + dur)
    then
      return next to_char(make_time(t / 60, t % 60, 0), 'HH24:MI');
    end if;
    t := t + 30;
  end loop;
end $$;

-- ---------- 5. Pedido de agendamento ----------
create or replace function solicitar_agendamento(
  p_apelido text, p_servico uuid, p_data date, p_hora text,
  p_nome text, p_telefone text, p_modalidade text, p_endereco text, p_obs text) returns jsonb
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
                            status, origem, observacoes, criado_por)
  values (c.id, pac, s.id, p_data, p_hora::time, s.duracao_min, mod,
          case mod when 'clinica' then s.preco_clinica when 'online' then s.preco_online else s.preco_domicilio end,
          'solicitado', 'online', obs, null);

  return jsonb_build_object('ok', true);
end $$;

-- A página pública (sem login) só pode chamar estas 3 funções
grant execute on function agenda_publica(text) to anon, authenticated;
grant execute on function horarios_livres(text, date, uuid) to anon, authenticated;
grant execute on function solicitar_agendamento(text, uuid, date, text, text, text, text, text, text) to anon, authenticated;

-- Confere
select nome, apelido, online_ativo from clinicas;
