-- =====================================================================
-- JP Sistemas · Excluir empresa cliente (só o administrador do sistema)
-- Apaga a empresa e TUDO dela (pacientes, agenda, financeiro, produtos...).
-- Não dá para desfazer. A empresa "patricia-castro" é protegida.
-- =====================================================================
create or replace function excluir_empresa(p_clinica uuid, p_apelido text) returns text
language plpgsql security definer set search_path = public as $$
declare ap text; casa uuid; ids uuid[];
begin
  if meu_perfil() is distinct from 'admin_sistema' then return 'Sem permissão.'; end if;
  select apelido into ap from clinicas where id = p_clinica;
  if ap is null then return 'Empresa não encontrada.'; end if;
  if ap = 'patricia-castro' then return 'Esta empresa é protegida e não pode ser excluída.'; end if;
  if lower(trim(coalesce(p_apelido, ''))) <> lower(ap) then return 'Confirmação incorreta: digite o apelido da empresa.'; end if;
  select id into casa from clinicas where apelido = 'patricia-castro';
  if casa is null then return 'Não achei a empresa da Patrícia para onde levar o administrador.'; end if;

  -- administradores que estavam dentro dela voltam para a empresa da Patrícia
  update usuarios set clinica_id = casa where clinica_id = p_clinica and perfil = 'admin_sistema';
  -- demais usuários da empresa saem do sistema
  select array_agg(id) into ids from usuarios where clinica_id = p_clinica;
  delete from usuarios where clinica_id = p_clinica;
  if ids is not null then delete from auth.users where id = any(ids); end if;

  delete from clinicas where id = p_clinica;
  return 'ok';
end $$;
revoke all on function excluir_empresa(uuid, text) from public, anon;
grant execute on function excluir_empresa(uuid, text) to authenticated;
