-- =====================================================================
-- REFORÇO DE SEGURANÇA
-- 1. Funções internas: visitantes sem login não podem chamar.
-- 2. Textos digitados na página pública (agendamento e loja) não podem
--    levar código (< e > são removidos).
-- 3. Limite de pedidos por hora vindos da internet (contra robôs).
-- Pode rodar quantas vezes quiser.
-- =====================================================================

-- ---------- 1. Funções internas só para quem tem login ----------
do $$
declare f text;
begin
  foreach f in array array['aceitar_convite','aceitar_termos','copiar_modelos','entrar_clinica','instalar_modelos',
                           'resumo_clinicas','usar_convite','vincular_convite','marcar_atualizacao','pedido_mudou'] loop
    if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = f) then
      execute (select string_agg(format('revoke execute on function public.%I(%s) from anon, public', p.proname,
                 pg_get_function_identity_arguments(p.oid)), '; ')
               from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = f);
    end if;
  end loop;
end $$;
-- Quem tem login continua podendo usar as que precisa
grant execute on function aceitar_convite() to authenticated;
grant execute on function aceitar_termos(text) to authenticated;
grant execute on function copiar_modelos(uuid, uuid, boolean) to authenticated;
grant execute on function entrar_clinica(uuid) to authenticated;
grant execute on function instalar_modelos(uuid, text, boolean) to authenticated;
grant execute on function resumo_clinicas() to authenticated;

-- ---------- 2 e 3. Proteção dos dados que chegam pela internet ----------
-- Vale só para gravações feitas sem login (página pública).
create or replace function limpar_entrada_publica() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is not null then return new; end if;
  if tg_table_name = 'pacientes' then
    new.nome := regexp_replace(coalesce(new.nome, ''), '[<>]', '', 'g');
    new.telefone := regexp_replace(coalesce(new.telefone, ''), '[<>]', '', 'g');
  elsif tg_table_name = 'agendamentos' then
    new.observacoes := regexp_replace(new.observacoes, '[<>]', '', 'g');
    select count(*) into n from agendamentos where clinica_id = new.clinica_id and status = 'solicitado' and criado_em > now() - interval '1 hour';
    if n >= 30 then raise exception 'Muitos pedidos agora. Tente de novo mais tarde ou fale pelo WhatsApp.'; end if;
  elsif tg_table_name = 'pedidos' then
    new.cliente_nome := regexp_replace(new.cliente_nome, '[<>]', '', 'g');
    new.cliente_telefone := regexp_replace(new.cliente_telefone, '[<>]', '', 'g');
    new.endereco := regexp_replace(new.endereco, '[<>]', '', 'g');
    new.bairro := regexp_replace(new.bairro, '[<>]', '', 'g');
    new.observacoes := regexp_replace(new.observacoes, '[<>]', '', 'g');
    select count(*) into n from pedidos where clinica_id = new.clinica_id and criado_em > now() - interval '1 hour';
    if n >= 60 then raise exception 'Muitos pedidos agora. Tente de novo em alguns minutos.'; end if;
  end if;
  return new;
end $$;
revoke execute on function limpar_entrada_publica() from anon, public;

drop trigger if exists pacientes_entrada_publica on pacientes;
create trigger pacientes_entrada_publica before insert on pacientes for each row execute function limpar_entrada_publica();
drop trigger if exists agendamentos_entrada_publica on agendamentos;
create trigger agendamentos_entrada_publica before insert on agendamentos for each row execute function limpar_entrada_publica();
do $$ begin
  if to_regclass('public.pedidos') is not null then
    execute 'drop trigger if exists pedidos_entrada_publica on pedidos';
    execute 'create trigger pedidos_entrada_publica before insert on pedidos for each row execute function limpar_entrada_publica()';
  end if;
end $$;

-- Confere: funções que visitantes sem login podem chamar (devem ser só as públicas)
select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute') order by 1;
