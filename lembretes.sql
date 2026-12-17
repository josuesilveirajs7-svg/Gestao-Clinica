-- =====================================================================
-- lembretes.sql — Parte 12: central de lembretes por WhatsApp
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- Textos das mensagens, editáveis por clínica
-- Marcadores: {nome} {servico} {dia} {hora} {clinica} {endereco}
alter table clinicas add column if not exists mensagens jsonb default '{}'::jsonb;

-- Registro do que já foi enviado (para não mandar duas vezes)
create table if not exists lembretes_enviados (
  id              uuid primary key default gen_random_uuid(),
  clinica_id      uuid not null references clinicas(id) on delete cascade,
  tipo            text not null check (tipo in ('lembrete','aniversario','retorno')),
  paciente_id     uuid references pacientes(id),
  agendamento_id  uuid references agendamentos(id),
  referencia      text,                 -- ex.: ano do aniversário
  enviado_por     uuid default auth.uid(),
  enviado_em      timestamptz default now()
);
create index if not exists lembretes_clinica_idx on lembretes_enviados (clinica_id, tipo, enviado_em desc);

grant select, insert on lembretes_enviados to authenticated;
alter table lembretes_enviados enable row level security;
drop policy if exists "lembretes: equipe ver" on lembretes_enviados;
create policy "lembretes: equipe ver" on lembretes_enviados for select
  using (clinica_id = minha_clinica());
drop policy if exists "lembretes: equipe registra" on lembretes_enviados;
create policy "lembretes: equipe registra" on lembretes_enviados for insert
  with check (clinica_id = minha_clinica());

select count(*) as lembretes_registrados from lembretes_enviados;
