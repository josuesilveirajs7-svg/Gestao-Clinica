-- =====================================================================
-- JP Sistemas · Recursos por tipo de negócio
--   Loja:  custo e margem, entrada/saída de estoque (com histórico),
--          venda no balcão (caixa), lucro nos relatórios
--   Salão/Estética: profissionais, comissão, agenda por profissional
-- Pode rodar mais de uma vez. Rode no SQL Editor do Supabase.
-- =====================================================================

-- ---------- Loja: custo e código do produto ----------
alter table produtos         add column if not exists custo  numeric(10,2) check (custo >= 0);
alter table produtos         add column if not exists codigo text;
alter table produto_variantes add column if not exists custo numeric(10,2) check (custo >= 0);
alter table pedido_itens     add column if not exists custo_unit numeric(10,2);   -- custo no dia da venda (para o lucro)

-- ---------- Loja: histórico de estoque ----------
create table if not exists movimentos_estoque (
  id           uuid primary key default gen_random_uuid(),
  clinica_id   uuid not null references clinicas(id) on delete cascade,
  produto_id   uuid not null references produtos(id) on delete cascade,
  variante_id  uuid references produto_variantes(id) on delete set null,
  tipo         text not null check (tipo in ('entrada','saida','perda','ajuste','venda','devolucao')),
  quantidade   int  not null,                 -- positivo entra, negativo sai
  saldo        int,                           -- estoque depois do movimento
  custo_unit   numeric(10,2),
  motivo       text,
  autor_id     uuid default auth.uid(),
  criado_em    timestamptz default now()
);
create index if not exists mov_estoque_idx on movimentos_estoque (clinica_id, criado_em desc);
create index if not exists mov_estoque_produto_idx on movimentos_estoque (produto_id, criado_em desc);
alter table movimentos_estoque enable row level security;
grant select on movimentos_estoque to authenticated;      -- só se grava pelas funções abaixo
drop policy if exists "movimentos_estoque: ver" on movimentos_estoque;
create policy "movimentos_estoque: ver" on movimentos_estoque for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

-- Entrada, saída, perda ou contagem (ajuste) de estoque
create or replace function mover_estoque(p_produto uuid, p_variante uuid, p_tipo text, p_qtd int,
                                         p_custo numeric default null, p_motivo text default null)
returns int language plpgsql security definer set search_path = public as $$
declare v_c uuid := minha_clinica(); p produtos; v produto_variantes; atual int; delta int; novo int;
begin
  if coalesce(meu_perfil(), '') not in ('dono', 'recepcao') then raise exception 'Sem permissão para mexer no estoque.'; end if;
  if p_tipo not in ('entrada', 'saida', 'perda', 'ajuste') then raise exception 'Tipo de movimento inválido.'; end if;
  select * into p from produtos where id = p_produto and clinica_id = v_c for update;
  if not found then raise exception 'Produto não encontrado.'; end if;
  if p_variante is not null then
    select * into v from produto_variantes where id = p_variante and produto_id = p.id for update;
    if not found then raise exception 'Variação não encontrada.'; end if;
    atual := v.estoque;
  else
    if exists (select 1 from produto_variantes where produto_id = p.id and ativo) then
      raise exception 'Este produto tem variações: escolha qual delas.';
    end if;
    atual := p.estoque;
  end if;
  if p_tipo = 'ajuste' then
    if p_qtd < 0 then raise exception 'A contagem não pode ser negativa.'; end if;
    delta := p_qtd - atual;
  else
    if p_qtd <= 0 then raise exception 'Informe uma quantidade maior que zero.'; end if;
    delta := case when p_tipo = 'entrada' then p_qtd else -p_qtd end;
  end if;
  novo := atual + delta;
  if novo < 0 then raise exception 'O estoque não pode ficar negativo (hoje: %).', atual; end if;
  if p_variante is not null then update produto_variantes set estoque = novo where id = p_variante;
  else update produtos set estoque = novo where id = p.id; end if;
  if p_tipo = 'entrada' and p_custo is not null and p_custo >= 0 then
    if p_variante is not null then update produto_variantes set custo = p_custo where id = p_variante;
    else update produtos set custo = p_custo where id = p.id; end if;
  end if;
  insert into movimentos_estoque (clinica_id, produto_id, variante_id, tipo, quantidade, saldo, custo_unit, motivo)
  values (v_c, p.id, p_variante, p_tipo, delta, novo, p_custo, left(nullif(trim(coalesce(p_motivo, '')), ''), 200));
  return novo;
end $$;

-- Item de pedido: guarda o custo do dia e registra a saída no histórico
create or replace function pedido_item_antes() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.custo_unit is null then
    select coalesce(v.custo, p.custo) into new.custo_unit
      from produtos p left join produto_variantes v on v.id = new.variante_id
     where p.id = new.produto_id;
  end if;
  return new;
end $$;
drop trigger if exists pedido_item_antes on pedido_itens;
create trigger pedido_item_antes before insert on pedido_itens for each row execute function pedido_item_antes();

create or replace function pedido_item_depois() returns trigger
language plpgsql security definer set search_path = public as $$
declare p produtos; saldo int;
begin
  if new.produto_id is null then return new; end if;
  select * into p from produtos where id = new.produto_id;
  if not found or not p.controla_estoque then return new; end if;
  if new.variante_id is not null then select estoque into saldo from produto_variantes where id = new.variante_id;
  else saldo := p.estoque; end if;
  insert into movimentos_estoque (clinica_id, produto_id, variante_id, tipo, quantidade, saldo, custo_unit, motivo)
  values (new.clinica_id, new.produto_id, new.variante_id, 'venda', -new.quantidade, saldo, new.custo_unit,
          'Pedido ' || coalesce((select numero::text from pedidos where id = new.pedido_id), ''));
  return new;
end $$;
drop trigger if exists pedido_item_depois on pedido_itens;
create trigger pedido_item_depois after insert on pedido_itens for each row execute function pedido_item_depois();

-- Pedido cancelado: o histórico mostra a devolução ao estoque
create or replace function pedido_cancelado_historico() returns trigger
language plpgsql security definer set search_path = public as $$
declare it record; saldo int;
begin
  if new.status = 'cancelado' and old.status <> 'cancelado' then
    for it in select i.*, p.controla_estoque from pedido_itens i join produtos p on p.id = i.produto_id where i.pedido_id = new.id loop
      if it.controla_estoque then
        if it.variante_id is not null then select estoque into saldo from produto_variantes where id = it.variante_id;
        else select estoque into saldo from produtos where id = it.produto_id; end if;
        insert into movimentos_estoque (clinica_id, produto_id, variante_id, tipo, quantidade, saldo, motivo)
        values (it.clinica_id, it.produto_id, it.variante_id, 'devolucao', it.quantidade, saldo, 'Pedido ' || new.numero || ' cancelado');
      end if;
    end loop;
  end if;
  return null;
end $$;
drop trigger if exists pedido_cancelado_historico on pedidos;
create trigger pedido_cancelado_historico after update on pedidos for each row execute function pedido_cancelado_historico();

-- ---------- Loja: venda no balcão ----------
-- p_itens: [{"produto": id, "variante": id ou null, "qtd": 2}]  (o preço vem sempre do banco)
create or replace function venda_balcao(p_itens jsonb, p_paciente uuid default null, p_nome text default null,
  p_pagamento text default 'dinheiro', p_desconto numeric default 0, p_pago boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_c uuid := minha_clinica(); it jsonb; p produtos; v produto_variantes; qtd int; preco numeric; sub numeric := 0;
  des numeric := greatest(coalesce(p_desconto, 0), 0); num int; ped uuid; pac pacientes; nome text; tel text; linhas jsonb := '[]'::jsonb; tem_var boolean;
begin
  if v_c is null or coalesce(meu_perfil(), '') not in ('dono', 'recepcao', 'profissional') then raise exception 'Sem permissão para vender.'; end if;
  if p_pagamento not in ('pix', 'cartao', 'dinheiro') then raise exception 'Escolha a forma de pagamento.'; end if;
  if jsonb_array_length(coalesce(p_itens, '[]'::jsonb)) not between 1 and 60 then raise exception 'Adicione pelo menos um item.'; end if;
  perform 1 from clinicas where id = v_c for update;                 -- evita dois números iguais
  for it in select * from jsonb_array_elements(p_itens) loop
    qtd := coalesce((it->>'qtd')::int, 0);
    if qtd < 1 or qtd > 500 then raise exception 'Quantidade inválida.'; end if;
    select * into p from produtos where id = (it->>'produto')::uuid and clinica_id = v_c and ativo for update;
    if not found then raise exception 'Um produto não está mais disponível.'; end if;
    tem_var := exists (select 1 from produto_variantes where produto_id = p.id and ativo);
    v := null;
    if tem_var then
      select * into v from produto_variantes where id = nullif(it->>'variante', '')::uuid and produto_id = p.id and ativo for update;
      if not found then raise exception 'Escolha a opção de %.', p.nome; end if;
      if p.controla_estoque and v.estoque < qtd then raise exception 'Só há % de % (%).', greatest(v.estoque, 0), p.nome, v.nome; end if;
      preco := coalesce(v.preco, p.preco_promocional, p.preco);
    else
      if p.controla_estoque and p.estoque < qtd then raise exception 'Só há % de %.', greatest(p.estoque, 0), p.nome; end if;
      preco := coalesce(p.preco_promocional, p.preco);
    end if;
    sub := sub + preco * qtd;
    linhas := linhas || jsonb_build_object('produto', p.id, 'variante', v.id, 'nome', p.nome, 'vnome', v.nome, 'qtd', qtd, 'preco', preco, 'controla', p.controla_estoque);
  end loop;
  if des > sub then des := sub; end if;
  if p_paciente is not null then
    select * into pac from pacientes where id = p_paciente and clinica_id = v_c;
    if not found then raise exception 'Cliente não encontrado.'; end if;
  end if;
  nome := coalesce(nullif(trim(coalesce(p_nome, '')), ''), pac.nome, 'Cliente do balcão');
  tel  := coalesce(pac.telefone, '');
  select coalesce(max(numero), 0) + 1 into num from pedidos where clinica_id = v_c;
  insert into pedidos (clinica_id, numero, paciente_id, cliente_nome, cliente_telefone, entrega, subtotal, desconto, total,
                       pagamento, pago, pago_em, status, origem)
  values (v_c, num, p_paciente, left(nome, 120), tel, 'retirada', sub, des, sub - des, p_pagamento,
          coalesce(p_pago, true), case when coalesce(p_pago, true) then now() end, 'entregue', 'balcao')
  returning id into ped;
  for it in select * from jsonb_array_elements(linhas) loop
    insert into pedido_itens (clinica_id, pedido_id, produto_id, variante_id, nome, variante, quantidade, preco_unit, total)
    values (v_c, ped, (it->>'produto')::uuid, nullif(it->>'variante', '')::uuid, it->>'nome', it->>'vnome',
            (it->>'qtd')::int, (it->>'preco')::numeric, (it->>'preco')::numeric * (it->>'qtd')::int);
    if (it->>'controla')::boolean then
      if nullif(it->>'variante', '') is not null then update produto_variantes set estoque = estoque - (it->>'qtd')::int where id = (it->>'variante')::uuid;
      else update produtos set estoque = estoque - (it->>'qtd')::int where id = (it->>'produto')::uuid; end if;
    end if;
  end loop;
  return jsonb_build_object('ok', true, 'id', ped, 'numero', num, 'total', sub - des);
end $$;

-- ---------- Salão e estética: profissionais e comissão ----------
create table if not exists profissionais (
  id            uuid primary key default gen_random_uuid(),
  clinica_id    uuid not null references clinicas(id) on delete cascade,
  nome          text not null,
  cor           text,
  comissao_pct  numeric(5,2) not null default 0 check (comissao_pct between 0 and 100),   -- % padrão
  ativo         boolean not null default true,
  criado_em     timestamptz default now()
);
create index if not exists profissionais_idx on profissionais (clinica_id);
alter table servicos     add column if not exists comissao_pct numeric(5,2) check (comissao_pct between 0 and 100); -- vazio = usa a do profissional
alter table agendamentos add column if not exists profissional_id uuid references profissionais(id) on delete set null;
create index if not exists agendamentos_prof_idx on agendamentos (profissional_id);

grant select, insert, update on profissionais to authenticated;
alter table profissionais enable row level security;
drop policy if exists "profissionais: equipe" on profissionais;
create policy "profissionais: equipe" on profissionais for all
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

-- Só usuários logados chamam as funções novas
revoke all on function mover_estoque(uuid, uuid, text, int, numeric, text), venda_balcao(jsonb, uuid, text, text, numeric, boolean) from public, anon;
grant execute on function mover_estoque(uuid, uuid, text, int, numeric, text), venda_balcao(jsonb, uuid, text, text, numeric, boolean) to authenticated;
revoke all on function pedido_item_antes(), pedido_item_depois(), pedido_cancelado_historico() from public, anon;
