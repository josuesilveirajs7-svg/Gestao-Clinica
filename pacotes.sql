-- =====================================================================
-- pacotes.sql — Parte 7: pacotes e sessões
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Como a sessão é descontada: o agendamento ligado a um pacote conta como
-- sessão usada quando vira "atendido" (e "faltou", se a clínica escolher).
-- =====================================================================

-- Falta conta como sessão usada? (cada clínica decide nas Configurações)
alter table clinicas add column if not exists falta_desconta boolean default false;

-- ---------- 1. Catálogo: pacotes que a clínica vende ----------
create table if not exists pacotes (
  id             uuid primary key default gen_random_uuid(),
  clinica_id     uuid not null references clinicas(id) on delete cascade,
  nome           text not null,                       -- ex.: Pacote 10 sessões de drenagem
  servico_id     uuid references servicos(id),        -- vazio = vale para qualquer serviço
  sessoes        int  not null check (sessoes > 0),
  preco          numeric(10,2),
  validade_dias  int,                                 -- vazio = sem validade
  ativo          boolean default true,
  criado_em      timestamptz default now()
);

-- ---------- 2. Pacotes vendidos para cada paciente ----------
create table if not exists pacotes_paciente (
  id             uuid primary key default gen_random_uuid(),
  clinica_id     uuid not null references clinicas(id) on delete cascade,
  paciente_id    uuid not null references pacientes(id),
  pacote_id      uuid references pacotes(id) on delete set null,
  nome           text not null,                       -- cópia do nome no dia da venda
  servico_id     uuid references servicos(id),
  sessoes_total  int  not null check (sessoes_total > 0),
  preco          numeric(10,2),
  data_compra    date not null default current_date,
  validade       date,
  pagamento_id   uuid references pagamentos(id),
  cancelado      boolean default false,
  observacoes    text,
  criado_por     uuid default auth.uid(),
  criado_em      timestamptz default now()
);
create index if not exists pacotes_paciente_idx on pacotes_paciente (clinica_id, paciente_id);

-- ---------- 3. Agendamento usa sessão de um pacote ----------
alter table agendamentos add column if not exists pacote_paciente_id uuid references pacotes_paciente(id);
create index if not exists agendamentos_pacote_idx on agendamentos (pacote_paciente_id);

-- ---------- 4. Permissões e RLS ----------
-- Toda a equipe consulta; dono e recepção vendem; só o dono mexe no catálogo.
grant select, insert, update on pacotes, pacotes_paciente to authenticated;
alter table pacotes          enable row level security;
alter table pacotes_paciente enable row level security;

drop policy if exists "pacotes: ver" on pacotes;
create policy "pacotes: ver" on pacotes for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "pacotes: editar" on pacotes;
create policy "pacotes: editar" on pacotes for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "pacotes_paciente: ver" on pacotes_paciente;
create policy "pacotes_paciente: ver" on pacotes_paciente for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "pacotes_paciente: vender" on pacotes_paciente;
create policy "pacotes_paciente: vender" on pacotes_paciente for insert
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());
drop policy if exists "pacotes_paciente: alterar" on pacotes_paciente;
create policy "pacotes_paciente: alterar" on pacotes_paciente for update
  using ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro())
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());

-- Confere
select count(*) as pacotes_no_catalogo from pacotes;
