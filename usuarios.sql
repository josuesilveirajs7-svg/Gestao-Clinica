-- =====================================================================
-- usuarios.sql — Liga os logins à clínica da Patrícia
-- Rode DEPOIS de criar os dois logins em Authentication > Users.
-- Se usou outro e-mail no seu login, troque abaixo antes de rodar.
-- =====================================================================

-- Você: administrador do sistema (vê e configura tudo)
insert into usuarios (id, clinica_id, nome, perfil)
select u.id, c.id, 'Josué Silveira', 'admin_sistema'
  from auth.users u, clinicas c
 where u.email = 'josuesilveira.js7@gmail.com' and c.apelido = 'patricia-castro'
on conflict (id) do nothing;

-- Patrícia: dona da clínica
insert into usuarios (id, clinica_id, nome, perfil)
select u.id, c.id, 'Patrícia Castro', 'dono'
  from auth.users u, clinicas c
 where u.email = 'fisiopatriciapcast@gmail.com' and c.apelido = 'patricia-castro'
on conflict (id) do nothing;

-- Confere: deve mostrar 2 linhas
select nome, perfil from usuarios;
