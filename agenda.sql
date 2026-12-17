-- =====================================================================
-- agenda.sql — Parte 4: horários, agendamentos e bloqueios
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- ---------- 1. Horário de funcionamento (fica na clínica) ----------
-- horarios: {"1":["08:00","17:00"], "2":["12:00","21:00"], ...}
-- 0 = domingo ... 6 = sábado. Dia que não aparece = fechado.
alter table clinicas add column if not exists horarios jsonb
  default '{"1":["08:00","18:00"],"2":["08:00","18:00"],"3":["08:00","18:00"],"4":["08:00","18:00"],"5":["08:00","18:00"]}';
alter table clinicas add column if not exists intervalo_min int default 0;  -- folga entre atendimentos (deslocamento)

-- Clínica piloto: horários da Patrícia e 30 min de deslocamento entre atendimentos
update clinicas set
  horarios = '{"1":["08:00","17:00"],"2":["12:00","21:00"],"3":["08:00","17:00"],"4":["12:00","21:00"],"5":["12:00","21:00"],"6":["08:00","18:00"]}',
  intervalo_min = 30
where apelido = 'patricia-castro' and intervalo_min = 0;

-- ---------- 2. Agendamentos ----------
create table if not exists agendamentos (
  id            uuid primary key default gen_random_uuid(),
  clinica_id    uuid not null references clinicas(id) on delete cascade,
  paciente_id   uuid not null references pacientes(id),
  servico_id    uuid references servicos(id),
  data          date not null,
  hora          time not null,
  duracao_min   int  not null default 60,
  modalidade    text default 'domicilio',      -- clinica, domicilio, online
  preco         numeric(10,2),                 -- preço combinado neste atendimento
  status        text not null default 'agendado'
                check (status in ('agendado','confirmado','atendido','faltou','cancelado')),
  observacoes   text,
  criado_por    uuid default auth.uid(),
  criado_em     timestamptz default now(),
  atualizado_em timestamptz default now()
);
create index if not exists agendamentos_clinica_data_idx on agendamentos (clinica_id, data);
create index if not exists agendamentos_paciente_idx on agendamentos (paciente_id);

drop trigger if exists agendamentos_atualizado on agendamentos;
create trigger agendamentos_atualizado before update on agendamentos
  for each row execute function marcar_atualizacao();

-- ---------- 3. Bloqueios (folga, feriado, compromisso) ----------
create table if not exists bloqueios (
  id           uuid primary key default gen_random_uuid(),
  clinica_id   uuid not null references clinicas(id) on delete cascade,
  data         date not null,
  hora_inicio  time,            -- vazio = dia inteiro
  hora_fim     time,
  motivo       text,
  criado_em    timestamptz default now()
);
create index if not exists bloqueios_clinica_data_idx on bloqueios (clinica_id, data);

-- ---------- 4. Permissões e RLS ----------
-- Toda a equipe agenda. Agendamento não se apaga: cancela. Bloqueio pode ser apagado.
grant select, insert, update on agendamentos to authenticated;
grant select, insert, update, delete on bloqueios to authenticated;
alter table agendamentos enable row level security;
alter table bloqueios    enable row level security;

drop policy if exists "agendamentos: ver" on agendamentos;
create policy "agendamentos: ver" on agendamentos for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "agendamentos: criar" on agendamentos;
create policy "agendamentos: criar" on agendamentos for insert
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "agendamentos: alterar" on agendamentos;
create policy "agendamentos: alterar" on agendamentos for update
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "bloqueios: equipe" on bloqueios;
create policy "bloqueios: equipe" on bloqueios for all
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

-- Confere
select nome, horarios, intervalo_min from clinicas;
