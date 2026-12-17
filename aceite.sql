-- =====================================================================
-- ACEITE DOS TERMOS DE USO E CÓPIA DE SEGURANÇA
-- Guarda qual versão dos termos a dona aceitou, quando e quem aceitou.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
alter table clinicas add column if not exists termos_versao text;
alter table clinicas add column if not exists termos_aceitos_em timestamptz;
alter table clinicas add column if not exists termos_aceitos_por text;

-- Data da última cópia de segurança baixada (o início avisa a dona depois de 7 dias)
alter table clinicas add column if not exists ultima_copia_em timestamptz;

-- A dona registra o aceite da própria empresa (data e nome vêm do banco)
create or replace function aceitar_termos(p_versao text) returns boolean
language plpgsql security definer set search_path = public as $$
declare quem text;
begin
  if meu_perfil() is distinct from 'dono' then return false; end if;
  select coalesce(nome, '') || ' <' || coalesce(email, '') || '>' into quem from usuarios where id = auth.uid();
  update clinicas set termos_versao = p_versao, termos_aceitos_em = now(), termos_aceitos_por = quem
   where id = minha_clinica();
  return true;
end $$;
grant execute on function aceitar_termos(text) to authenticated;

-- Confere
select nome, termos_versao, termos_aceitos_em, termos_aceitos_por from clinicas;
