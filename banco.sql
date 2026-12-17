-- =====================================================================
-- banco.sql — Estrutura inicial do sistema (Parte 1: clínicas e usuários)
-- Como usar: no Supabase, abra "SQL Editor", cole TUDO e clique em "Run".
-- Pode rodar de novo sem problema (usa "if not exists").
-- =====================================================================

-- ---------- 1. Tabela de clínicas (cada cliente do sistema) ----------
-- Tudo o que muda de uma clínica para outra fica aqui, NUNCA no código.
create table if not exists clinicas (
  id              uuid primary key default gen_random_uuid(),
  nome            text not null,                 -- nome que aparece no app
  apelido         text unique not null,          -- curto, sem espaço (ex.: patricia-castro)
  slogan          text,
  logo_url        text,                          -- link da logo no Storage
  -- Cores da marca (formato #RRGGBB)
  cor_primaria    text default '#004AAD',        -- botões e destaques principais
  cor_secundaria  text default '#042C60',        -- topo e títulos
  cor_clara       text default '#CADFFE',        -- fundos suaves, etiquetas
  cor_fundo       text default '#F8F8F8',        -- fundo das telas
  cor_texto       text default '#0F2427',        -- texto
  cor_destaque    text default '#FF8A5B',        -- alertas e chamadas
  cor_destaque2   text default '#FFC857',        -- detalhes
  -- Fontes (nomes do Google Fonts)
  fonte_titulo    text default 'Fraunces',
  fonte_texto     text default 'Open Sans',
  -- Contatos e dados profissionais
  whatsapp        text,
  instagram       text,
  email           text,
  endereco        text,
  registro        text,                          -- ex.: Crefito-6 394992-F
  modalidades     text[] default array['domicilio'], -- clinica, domicilio, online
  modulos         jsonb  default '{"agenda":true,"pacientes":true,"servicos":true,"ficha":true}',
  ativo           boolean default true,
  criado_em       timestamptz default now()
);

-- ---------- 2. Usuários (quem entra no sistema e de qual clínica é) ----------
-- O "id" é o mesmo do usuário criado em Authentication > Users.
create table if not exists usuarios (
  id          uuid primary key references auth.users(id) on delete cascade,
  clinica_id  uuid references clinicas(id),
  nome        text not null,
  perfil      text not null default 'profissional'
              check (perfil in ('admin_sistema','dono','profissional','recepcao')),
  ativo       boolean default true,
  criado_em   timestamptz default now()
);

-- ---------- 3. Funções de apoio para a segurança ----------
-- Devolve a clínica do usuário logado.
create or replace function minha_clinica() returns uuid
language sql stable security definer set search_path = public as $$
  select clinica_id from usuarios where id = auth.uid()
$$;

-- Devolve o perfil do usuário logado.
create or replace function meu_perfil() returns text
language sql stable security definer set search_path = public as $$
  select perfil from usuarios where id = auth.uid()
$$;

-- ---------- 3b. Permissões para o app (projetos novos do Supabase não dão sozinhos) ----------
grant usage on schema public to authenticated;
grant select, insert, update, delete on clinicas, usuarios to authenticated;
grant execute on function minha_clinica(), meu_perfil() to authenticated;

-- ---------- 4. RLS: cada clínica só vê os próprios dados ----------
alter table clinicas enable row level security;
alter table usuarios enable row level security;

drop policy if exists "ver minha clinica" on clinicas;
create policy "ver minha clinica" on clinicas for select
  using (id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "editar minha clinica" on clinicas;
create policy "editar minha clinica" on clinicas for update
  using ((id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "admin cria clinicas" on clinicas;
create policy "admin cria clinicas" on clinicas for insert
  with check (meu_perfil() = 'admin_sistema');

drop policy if exists "ver usuarios da minha clinica" on usuarios;
create policy "ver usuarios da minha clinica" on usuarios for select
  using (id = auth.uid() or clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "admin gerencia usuarios" on usuarios;
create policy "admin gerencia usuarios" on usuarios for all
  using (meu_perfil() = 'admin_sistema') with check (meu_perfil() = 'admin_sistema');

-- ---------- 5. Pasta das logos (Storage) ----------
-- Logos são públicas (aparecem até na tela de login). Fotos de paciente
-- NÃO vão aqui: terão uma pasta privada própria na próxima parte.
insert into storage.buckets (id, name, public)
values ('logos', 'logos', true)
on conflict (id) do nothing;

drop policy if exists "logo: dono envia" on storage.objects;
create policy "logo: dono envia" on storage.objects for insert to authenticated
  with check (bucket_id = 'logos' and (storage.foldername(name))[1] = minha_clinica()::text
              and meu_perfil() in ('dono','admin_sistema'));

drop policy if exists "logo: dono troca" on storage.objects;
create policy "logo: dono troca" on storage.objects for update to authenticated
  using (bucket_id = 'logos' and (storage.foldername(name))[1] = minha_clinica()::text
         and meu_perfil() in ('dono','admin_sistema'));

-- ---------- 6. Clínica piloto ----------
insert into clinicas (nome, apelido, slogan, whatsapp, instagram, email, registro, modalidades)
values ('Patrícia Castro Fisioterapia', 'patricia-castro',
        'Fisioterapia e estética no conforto da sua casa',
        '(85) 99617-9620', '@fisiopatriciapcast', 'fisiopatriciapcast@gmail.com',
        'Crefito-6 394992-F', array['domicilio'])
on conflict (apelido) do nothing;

-- ---------- 7. Ligar usuários à clínica (rodar DEPOIS de criar os logins) ----------
-- 1) Em Authentication > Users > Add user, crie o seu login e o da Patrícia.
-- 2) Troque os e-mails abaixo e rode só este bloco:
--
-- insert into usuarios (id, clinica_id, nome, perfil)
-- select u.id, c.id, 'Josué Silveira', 'admin_sistema'
--   from auth.users u, clinicas c
--  where u.email = 'SEU-EMAIL@gmail.com' and c.apelido = 'patricia-castro';
--
-- insert into usuarios (id, clinica_id, nome, perfil)
-- select u.id, c.id, 'Patrícia Castro', 'dono'
--   from auth.users u, clinicas c
--  where u.email = 'fisiopatriciapcast@gmail.com' and c.apelido = 'patricia-castro';
