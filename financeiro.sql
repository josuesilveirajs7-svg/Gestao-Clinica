-- =====================================================================
-- financeiro.sql — Parte 6: recebimentos e recibos
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- ---------- 1. Dados que aparecem no recibo (ficam na clínica) ----------
alter table clinicas add column if not exists documento   text;  -- CPF ou CNPJ de quem recebe
alter table clinicas add column if not exists cidade      text;  -- "Fortaleza, 17 de dezembro de 2026"
alter table clinicas add column if not exists responsavel text;  -- nome que assina o recibo

update clinicas set cidade = 'Fortaleza', responsavel = 'Patrícia E. P. Castro da Silveira'
 where apelido = 'patricia-castro' and responsavel is null;

-- ---------- 2. Recebimentos ----------
create table if not exists pagamentos (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  paciente_id      uuid references pacientes(id),
  agendamento_id   uuid references agendamentos(id),
  descricao        text not null,
  valor            numeric(10,2) not null check (valor >= 0),
  forma            text,                 -- Pix, Cartão de crédito, Dinheiro...
  parcelas         int default 1,
  status           text not null default 'pago' check (status in ('pago','pendente','cancelado')),
  vencimento       date not null default current_date,  -- quando deve ser pago
  data_pagamento   date,                                 -- quando foi pago
  observacoes      text,
  criado_por       uuid default auth.uid(),
  criado_em        timestamptz default now(),
  atualizado_em    timestamptz default now()
);
create index if not exists pagamentos_clinica_venc_idx on pagamentos (clinica_id, vencimento);
create index if not exists pagamentos_agendamento_idx on pagamentos (agendamento_id);

drop trigger if exists pagamentos_atualizado on pagamentos;
create trigger pagamentos_atualizado before update on pagamentos
  for each row execute function marcar_atualizacao();

-- ---------- 3. Quem vê o financeiro: dono, recepção e administrador ----------
create or replace function pode_ver_financeiro() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select perfil in ('dono','recepcao','admin_sistema') from usuarios where id = auth.uid()), false)
$$;
grant execute on function pode_ver_financeiro() to authenticated;

-- Nada se apaga: recebimento errado é cancelado.
grant select, insert, update on pagamentos to authenticated;
alter table pagamentos enable row level security;

drop policy if exists "pagamentos: ver" on pagamentos;
create policy "pagamentos: ver" on pagamentos for select
  using ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());
drop policy if exists "pagamentos: criar" on pagamentos;
create policy "pagamentos: criar" on pagamentos for insert
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());
drop policy if exists "pagamentos: alterar" on pagamentos;
create policy "pagamentos: alterar" on pagamentos for update
  using ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro())
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());

-- Confere
select nome, cidade, responsavel from clinicas;
