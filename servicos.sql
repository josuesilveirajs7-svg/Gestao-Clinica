-- =====================================================================
-- servicos.sql — Parte 2: categorias e serviços
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- ---------- 1. Categorias de serviço (ex.: Fisioterapia, Estética facial) ----------
create table if not exists categorias (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  nome        text not null,
  ordem       int  default 0,
  criado_em   timestamptz default now()
);

-- ---------- 2. Serviços ----------
-- Cada serviço tem um preço por modalidade. Preço vazio = "a definir".
create table if not exists servicos (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  categoria_id     uuid references categorias(id) on delete set null,
  nome             text not null,
  descricao        text,
  duracao_min      int  default 60,                 -- duração em minutos
  modalidades      text[] default array['domicilio'], -- clinica, domicilio, online
  preco_clinica    numeric(10,2),
  preco_domicilio  numeric(10,2),
  preco_online     numeric(10,2),
  ativo            boolean default true,            -- nada se apaga: só desativa
  criado_em        timestamptz default now()
);

create index if not exists servicos_clinica_idx on servicos (clinica_id);
create index if not exists categorias_clinica_idx on categorias (clinica_id);

-- ---------- 3. Permissões e RLS ----------
grant select, insert, update, delete on categorias, servicos to authenticated;
alter table categorias enable row level security;
alter table servicos   enable row level security;

-- Todos da clínica veem; só dono e administrador cadastram e alteram.
drop policy if exists "categorias: ver" on categorias;
create policy "categorias: ver" on categorias for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "categorias: editar" on categorias;
create policy "categorias: editar" on categorias for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "servicos: ver" on servicos;
create policy "servicos: ver" on servicos for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "servicos: editar" on servicos;
create policy "servicos: editar" on servicos for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

-- ---------- 4. Serviços iniciais da clínica piloto (sem preço: ela define no app) ----------
-- Só insere se a clínica ainda não tiver categorias.
do $$
declare
  c uuid;  cat_fisio uuid;  cat_corpo uuid;  cat_facial uuid;
begin
  select id into c from clinicas where apelido = 'patricia-castro';
  if c is null or exists (select 1 from categorias where clinica_id = c) then return; end if;

  insert into categorias (clinica_id, nome, ordem) values (c, 'Fisioterapia', 1) returning id into cat_fisio;
  insert into categorias (clinica_id, nome, ordem) values (c, 'Estética corporal e bem-estar', 2) returning id into cat_corpo;
  insert into categorias (clinica_id, nome, ordem) values (c, 'Estética facial', 3) returning id into cat_facial;

  insert into servicos (clinica_id, categoria_id, nome, duracao_min) values
    (c, cat_fisio,  'Fisioterapia traumato-ortopédica', 60),
    (c, cat_fisio,  'Fisioterapia respiratória', 60),
    (c, cat_fisio,  'Acompanhamento pós-operatório', 60),
    (c, cat_fisio,  'Liberação miofascial', 60),
    (c, cat_fisio,  'Kinesio taping', 30),
    (c, cat_corpo,  'Massagem relaxante', 60),
    (c, cat_corpo,  'Massagem redutora', 60),
    (c, cat_corpo,  'Drenagem linfática', 60),
    (c, cat_corpo,  'Ciclotermia', 45),
    (c, cat_facial, 'Limpeza de pele', 90),
    (c, cat_facial, 'Drenagem facial', 45),
    (c, cat_facial, 'Toxina botulínica', 45);
end $$;

-- Confere
select cat.nome as categoria, s.nome as servico, s.duracao_min
  from servicos s left join categorias cat on cat.id = s.categoria_id
 order by cat.ordem, s.nome;
