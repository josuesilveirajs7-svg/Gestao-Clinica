-- =====================================================================
-- pacientes.sql — Parte 3: cadastro de pacientes
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- Dados de saúde (anamnese, evolução) NÃO ficam aqui: vão na ficha clínica.
-- =====================================================================

create table if not exists pacientes (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  nome             text not null,
  telefone         text,                 -- WhatsApp do paciente
  email            text,
  data_nascimento  date,
  cpf              text,                 -- opcional, usado em recibos
  sexo             text,
  -- Endereço (essencial no atendimento a domicílio)
  cep              text,
  rua              text,
  numero           text,
  complemento      text,
  bairro           text,
  cidade           text,
  referencia       text,                 -- ponto de referência, portão, andar...
  -- Outros
  origem           text,                 -- como conheceu a clínica
  observacoes      text,                 -- recados práticos (não clínicos)
  ativo            boolean default true, -- nada se apaga: só desativa
  criado_por       uuid default auth.uid(),
  criado_em        timestamptz default now(),
  atualizado_em    timestamptz default now()
);

create index if not exists pacientes_clinica_idx on pacientes (clinica_id);

-- Atualiza a data de alteração sozinho
create or replace function marcar_atualizacao() returns trigger
language plpgsql as $$
begin new.atualizado_em = now(); return new; end $$;

drop trigger if exists pacientes_atualizado on pacientes;
create trigger pacientes_atualizado before update on pacientes
  for each row execute function marcar_atualizacao();

-- ---------- Permissões e RLS ----------
-- Toda a equipe da clínica cadastra e consulta pacientes (inclusive a recepção).
-- Ninguém apaga pelo app: só desativa.
grant select, insert, update on pacientes to authenticated;
alter table pacientes enable row level security;

drop policy if exists "pacientes: ver" on pacientes;
create policy "pacientes: ver" on pacientes for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "pacientes: cadastrar" on pacientes;
create policy "pacientes: cadastrar" on pacientes for insert
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "pacientes: alterar" on pacientes;
create policy "pacientes: alterar" on pacientes for update
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

-- Confere (deve mostrar 0 no começo)
select count(*) as pacientes_cadastrados from pacientes;
