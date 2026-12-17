-- =====================================================================
-- admin.sql — Parte 11: painel do administrador e equipe
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Como entra alguém novo na equipe (sem você digitar senha de ninguém):
--  1. A dona (ou você) cria um CONVITE com nome, e-mail e perfil.
--  2. A pessoa abre o link de cadastro e cria a própria senha.
--  3. O banco liga o login novo à clínica do convite, sozinho.
-- =====================================================================

-- ---------- 1. E-mail visível na lista da equipe ----------
alter table usuarios add column if not exists email text;
update usuarios u set email = a.email from auth.users a where a.id = u.id and u.email is null;

-- ---------- 2. Convites ----------
create table if not exists convites (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  email       text not null,
  nome        text not null,
  perfil      text not null check (perfil in ('dono','profissional','recepcao')),
  criado_por  uuid default auth.uid(),
  criado_em   timestamptz default now(),
  usado_em    timestamptz,
  cancelado   boolean default false
);
create index if not exists convites_email_idx on convites (lower(email));

grant select, insert, update on convites to authenticated;
alter table convites enable row level security;
drop policy if exists "convites: dono e admin" on convites;
create policy "convites: dono e admin" on convites for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

-- Liga um login ao convite pendente do mesmo e-mail
create or replace function usar_convite(p_id uuid, p_email text) returns boolean
language plpgsql security definer set search_path = public as $$
declare cv convites;
begin
  select * into cv from convites
   where lower(email) = lower(p_email) and usado_em is null and not cancelado
   order by criado_em desc limit 1;
  if not found then return false; end if;
  insert into usuarios (id, clinica_id, nome, perfil, email)
  values (p_id, cv.clinica_id, cv.nome, cv.perfil, lower(p_email))
  on conflict (id) do nothing;
  update convites set usado_em = now() where id = cv.id;
  return true;
end $$;

-- Automático: ao criar um login novo
create or replace function vincular_convite() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform usar_convite(new.id, new.email);
  return new;
end $$;
drop trigger if exists ao_criar_login on auth.users;
create trigger ao_criar_login after insert on auth.users
  for each row execute function vincular_convite();

-- Para quem já tinha login antes do convite: o app chama ao entrar
create or replace function aceitar_convite() returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or exists (select 1 from usuarios where id = auth.uid()) then return false; end if;
  return usar_convite(auth.uid(), (select email from auth.users where id = auth.uid()));
end $$;
revoke execute on function usar_convite(uuid, text) from public, anon, authenticated;
grant execute on function aceitar_convite() to authenticated;

-- ---------- 3. A dona cuida da própria equipe ----------
drop policy if exists "dono gerencia equipe" on usuarios;
create policy "dono gerencia equipe" on usuarios for update
  using (clinica_id = minha_clinica() and meu_perfil() = 'dono' and perfil <> 'admin_sistema')
  with check (clinica_id = minha_clinica() and perfil in ('dono','profissional','recepcao'));
grant update (nome, perfil, ativo) on usuarios to authenticated;

-- ---------- 4. Funções do administrador do sistema ----------
-- Resumo de todas as clínicas
create or replace function resumo_clinicas() returns table (
  id uuid, nome text, apelido text, ativo boolean, online_ativo boolean, modulos jsonb, criado_em timestamptz,
  usuarios bigint, pacientes bigint, agendamentos_30d bigint, ultimo_acesso timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if meu_perfil() is distinct from 'admin_sistema' then return; end if;
  return query
  select c.id, c.nome, c.apelido, c.ativo, c.online_ativo, c.modulos, c.criado_em,
    (select count(*) from usuarios u where u.clinica_id = c.id and u.perfil <> 'admin_sistema'),
    (select count(*) from pacientes p where p.clinica_id = c.id),
    (select count(*) from agendamentos a where a.clinica_id = c.id and a.data >= current_date - 30),
    (select max(au.last_sign_in_at) from usuarios u join auth.users au on au.id = u.id
      where u.clinica_id = c.id and u.perfil <> 'admin_sistema')
  from clinicas c order by c.criado_em;
end $$;

-- O administrador "entra" numa clínica para configurar ou dar suporte
create or replace function entrar_clinica(p_clinica uuid) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if meu_perfil() is distinct from 'admin_sistema' then return false; end if;
  update usuarios set clinica_id = p_clinica where id = auth.uid();
  return true;
end $$;

-- Copia modelos (ficha, termos e, se quiser, serviços) de uma clínica para outra
create or replace function copiar_modelos(p_origem uuid, p_destino uuid, p_servicos boolean) returns text
language plpgsql security definer set search_path = public as $$
declare n_f int; n_t int; n_s int := 0; cat record; nova uuid;
begin
  if meu_perfil() is distinct from 'admin_sistema' then return 'Sem permissão.'; end if;
  insert into modelos_ficha (clinica_id, tipo, nome, campos, ativo, ordem)
    select p_destino, tipo, nome, campos, ativo, ordem from modelos_ficha where clinica_id = p_origem;
  get diagnostics n_f = row_count;
  insert into modelos_termo (clinica_id, nome, tipo, texto, ativo, ordem)
    select p_destino, nome, tipo, texto, ativo, ordem from modelos_termo where clinica_id = p_origem;
  get diagnostics n_t = row_count;
  if p_servicos then
    for cat in select * from categorias where clinica_id = p_origem loop
      insert into categorias (clinica_id, nome, ordem) values (p_destino, cat.nome, cat.ordem) returning id into nova;
      insert into servicos (clinica_id, categoria_id, nome, descricao, duracao_min, modalidades, ativo)
        select p_destino, nova, nome, descricao, duracao_min, modalidades, ativo from servicos
         where clinica_id = p_origem and categoria_id = cat.id;
    end loop;
    select count(*) into n_s from servicos where clinica_id = p_destino;
  end if;
  return format('%s modelos de ficha, %s termos e %s serviços copiados.', n_f, n_t, n_s);
end $$;

grant execute on function resumo_clinicas() to authenticated;
grant execute on function entrar_clinica(uuid) to authenticated;
grant execute on function copiar_modelos(uuid, uuid, boolean) to authenticated;

-- Módulos: todos ligados por padrão (o app trata módulo ausente como ligado)
alter table clinicas alter column modulos set default '{}'::jsonb;

-- Confere
select nome, perfil, email from usuarios;
