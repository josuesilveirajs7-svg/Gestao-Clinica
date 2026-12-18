-- =====================================================================
-- JP Sistemas · Kit inicial por tipo de negócio
-- Instala o que um negócio novo precisa para começar:
--   Loja     -> categorias de produtos e ajustes da loja (retirada, dinheiro e cartão)
--   Estética -> categorias e serviços de exemplo (sem preço)
--   Salão    -> use o botão de modelos prontos (fichas, termos e serviços)
-- Só cria o que ainda não existe, então pode rodar mais de uma vez.
-- =====================================================================
create or replace function instalar_inicial(p_clinica uuid, p_tipo text) returns text
language plpgsql security definer set search_path = public as $$
declare n int := 0; cat uuid; s record; k int := 0;
begin
  if not coalesce(meu_perfil() = 'admin_sistema' or (meu_perfil() = 'dono' and minha_clinica() = p_clinica), false) then
    return 'Sem permissão.';
  end if;

  if p_tipo = 'loja' then
    if not exists (select 1 from categorias_produto where clinica_id = p_clinica) then
      insert into categorias_produto (clinica_id, nome, ordem)
      select p_clinica, nome, ordem from (values ('Mais vendidos', 1), ('Promoções', 2), ('Novidades', 3)) v(nome, ordem);
      n := 3;
    end if;
    update clinicas set loja = jsonb_build_object('ativa', false, 'retirada', true, 'entrega', false, 'aceita_cartao', true, 'aceita_dinheiro', true) || coalesce(loja, '{}'::jsonb)
     where id = p_clinica;
    return case when n = 0 then 'A loja já tinha categorias; só os ajustes de venda foram conferidos.'
      else format('Loja pronta para começar: %s categorias criadas. Agora cadastre os produtos (com custo e estoque) e informe a chave Pix em Configurações.', n) end;
  end if;

  if p_tipo = 'estetica' then
    if exists (select 1 from servicos where clinica_id = p_clinica) then
      return 'Já existem serviços cadastrados, nada foi alterado.';
    end if;
    for s in select * from (values
      ('Facial', 'Limpeza de pele', 60), ('Facial', 'Peeling', 45), ('Facial', 'Microagulhamento', 60),
      ('Corporal', 'Drenagem linfática', 60), ('Corporal', 'Massagem modeladora', 60), ('Corporal', 'Massagem relaxante', 60),
      ('Depilação', 'Depilação com cera', 30)) v(categoria, nome, duracao) loop
      select id into cat from categorias where clinica_id = p_clinica and nome = s.categoria limit 1;
      if cat is null then
        k := k + 1;
        insert into categorias (clinica_id, nome, ordem) values (p_clinica, s.categoria, k) returning id into cat;
      end if;
      insert into servicos (clinica_id, categoria_id, nome, duracao_min, modalidades) values (p_clinica, cat, s.nome, s.duracao, array['clinica']);
      n := n + 1;
    end loop;
    return format('%s serviços de exemplo criados, sem preço. Ajuste preços e duração em Serviços e cadastre quem atende em Profissionais.', n);
  end if;

  return 'Este tipo não tem kit inicial. Para salão, use "Instalar modelos prontos".';
end $$;
revoke all on function instalar_inicial(uuid, text) from public, anon;
grant execute on function instalar_inicial(uuid, text) to authenticated;
