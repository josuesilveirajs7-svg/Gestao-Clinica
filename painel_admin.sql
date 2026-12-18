-- =====================================================================
-- JP Sistemas · Painel do administrador: mostra também o tipo de cada empresa
-- =====================================================================
drop function if exists resumo_clinicas();
create or replace function resumo_clinicas() returns table (
  id uuid, nome text, apelido text, ativo boolean, online_ativo boolean, modulos jsonb, criado_em timestamptz,
  usuarios bigint, pacientes bigint, agendamentos_30d bigint, ultimo_acesso timestamptz, tipo text)
language plpgsql stable security definer set search_path = public as $$
begin
  if meu_perfil() is distinct from 'admin_sistema' then return; end if;
  return query
  select c.id, c.nome, c.apelido, c.ativo, c.online_ativo, c.modulos, c.criado_em,
    (select count(*) from usuarios u where u.clinica_id = c.id and u.perfil <> 'admin_sistema'),
    (select count(*) from pacientes p where p.clinica_id = c.id),
    (select count(*) from agendamentos a where a.clinica_id = c.id and a.data >= current_date - 30),
    (select max(au.last_sign_in_at) from usuarios u join auth.users au on au.id = u.id
      where u.clinica_id = c.id and u.perfil <> 'admin_sistema'),
    c.tipo
  from clinicas c order by c.criado_em;
end $$;
revoke all on function resumo_clinicas() from public, anon;
grant execute on function resumo_clinicas() to authenticated;
