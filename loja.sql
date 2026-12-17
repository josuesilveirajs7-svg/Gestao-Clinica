-- =====================================================================
-- JP LOJA: vitrine online, pedidos, estoque e cupons
-- Para empresas com tipo de negócio "loja". Pode rodar quantas vezes quiser.
-- Pagamento: Pix pelo site (cliente manda o comprovante) ou cartão/dinheiro
-- na entrega ou na retirada.
-- =====================================================================

-- Configuração da loja (chave Pix, entrega, frete por bairro, formas de pagamento...)
alter table clinicas add column if not exists loja jsonb not null default '{}'::jsonb;

-- ---------- 1. Categorias e produtos ----------
create table if not exists categorias_produto (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  nome        text not null,
  ordem       int default 0,
  criado_em   timestamptz default now()
);

create table if not exists produtos (
  id                 uuid primary key default gen_random_uuid(),
  clinica_id         uuid not null references clinicas(id) on delete cascade,
  categoria_id       uuid references categorias_produto(id) on delete set null,
  nome               text not null,
  marca              text,
  descricao          text,
  preco              numeric(10,2) not null check (preco >= 0),
  preco_promocional  numeric(10,2) check (preco_promocional >= 0),
  fotos              text[] not null default '{}',  -- links públicos das fotos
  controla_estoque   boolean not null default true,
  estoque            int not null default 0,         -- usado quando o produto não tem variações
  estoque_minimo     int not null default 3,         -- avisa quando chegar nisso
  destaque           boolean not null default false,
  ativo              boolean not null default true,  -- nada se apaga: só desativa
  criado_em          timestamptz default now(),
  atualizado_em      timestamptz default now()
);
create index if not exists produtos_clinica_idx on produtos (clinica_id);

-- Variações: sabor, tamanho, cor, volume... cada uma com o próprio estoque
create table if not exists produto_variantes (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  produto_id  uuid not null references produtos(id) on delete cascade,
  nome        text not null,                 -- ex.: Chocolate 900 g
  preco       numeric(10,2) check (preco >= 0), -- vazio = preço do produto
  estoque     int not null default 0,
  ativo       boolean not null default true,
  ordem       int default 0
);
create index if not exists variantes_produto_idx on produto_variantes (produto_id);

-- ---------- 2. Cupons ----------
create table if not exists cupons (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  codigo      text not null,
  tipo        text not null default 'percentual' check (tipo in ('percentual','valor','frete')),
  valor       numeric(10,2) not null default 0,
  minimo      numeric(10,2) default 0,       -- compra mínima
  validade    date,                          -- vazio = sem validade
  usos_max    int,                           -- vazio = ilimitado
  usos        int not null default 0,
  ativo       boolean not null default true,
  criado_em   timestamptz default now(),
  unique (clinica_id, codigo)
);

-- ---------- 3. Pedidos ----------
create table if not exists pedidos (
  id                uuid primary key default gen_random_uuid(),
  clinica_id        uuid not null references clinicas(id) on delete cascade,
  numero            int not null,
  paciente_id       uuid references pacientes(id),
  cliente_nome      text not null,
  cliente_telefone  text not null,
  entrega           text not null check (entrega in ('entrega','retirada')),
  endereco          text,
  bairro            text,
  frete             numeric(10,2) not null default 0,
  subtotal          numeric(10,2) not null default 0,
  desconto          numeric(10,2) not null default 0,
  total             numeric(10,2) not null default 0,
  cupom             text,
  pagamento         text not null check (pagamento in ('pix','cartao','dinheiro')),
  troco_para        numeric(10,2),
  pago              boolean not null default false,
  pago_em           timestamptz,
  status            text not null default 'novo'
                    check (status in ('novo','separando','saiu','pronto','entregue','cancelado')),
  observacoes       text,
  origem            text not null default 'site',
  criado_em         timestamptz default now(),
  atualizado_em     timestamptz default now(),
  unique (clinica_id, numero)
);
create index if not exists pedidos_clinica_idx on pedidos (clinica_id, criado_em desc);

create table if not exists pedido_itens (
  id           uuid primary key default gen_random_uuid(),
  clinica_id   uuid not null references clinicas(id) on delete cascade,
  pedido_id    uuid not null references pedidos(id) on delete cascade,
  produto_id   uuid references produtos(id),
  variante_id  uuid references produto_variantes(id),
  nome         text not null,
  variante     text,
  quantidade   int not null check (quantidade > 0),
  preco_unit   numeric(10,2) not null,
  total        numeric(10,2) not null
);
create index if not exists pedido_itens_pedido_idx on pedido_itens (pedido_id);

-- Data de alteração
drop trigger if exists produtos_atualizado on produtos;
create trigger produtos_atualizado before update on produtos for each row execute function marcar_atualizacao();

-- Pedido cancelado devolve o estoque; pedido cancelado não volta atrás
create or replace function pedido_mudou() returns trigger
language plpgsql security definer set search_path = public as $$
declare it record;
begin
  new.atualizado_em := now();
  if old.status = 'cancelado' and new.status <> 'cancelado' then
    raise exception 'Pedido cancelado não pode ser reaberto.';
  end if;
  if new.pago and not old.pago then new.pago_em := now(); end if;
  if new.status = 'cancelado' and old.status <> 'cancelado' then
    for it in select * from pedido_itens where pedido_id = new.id loop
      if it.variante_id is not null then
        update produto_variantes v set estoque = v.estoque + it.quantidade
          from produtos p where v.id = it.variante_id and p.id = v.produto_id and p.controla_estoque;
      elsif it.produto_id is not null then
        update produtos set estoque = estoque + it.quantidade where id = it.produto_id and controla_estoque;
      end if;
    end loop;
  end if;
  return new;
end $$;
drop trigger if exists pedidos_mudou on pedidos;
create trigger pedidos_mudou before update on pedidos for each row execute function pedido_mudou();

-- ---------- 4. Permissões e RLS (a equipe vê só a própria loja) ----------
grant select, insert, update, delete on categorias_produto, produto_variantes, cupons to authenticated;
grant select, insert, update on produtos, pedidos, pedido_itens to authenticated;
alter table categorias_produto enable row level security;
alter table produtos           enable row level security;
alter table produto_variantes  enable row level security;
alter table cupons             enable row level security;
alter table pedidos            enable row level security;
alter table pedido_itens       enable row level security;

do $$
declare t text;
begin
  foreach t in array array['categorias_produto','produtos','produto_variantes','cupons','pedidos','pedido_itens'] loop
    execute format('drop policy if exists "%s: equipe" on %I', t, t);
    execute format('create policy "%s: equipe" on %I for all using (clinica_id = minha_clinica() or meu_perfil() = ''admin_sistema'') with check (clinica_id = minha_clinica() or meu_perfil() = ''admin_sistema'')', t, t);
  end loop;
end $$;

-- ---------- 5. Fotos dos produtos (públicas, aparecem na vitrine) ----------
insert into storage.buckets (id, name, public) values ('produtos', 'produtos', true) on conflict (id) do nothing;
drop policy if exists "produtos: equipe envia" on storage.objects;
create policy "produtos: equipe envia" on storage.objects for insert to authenticated
  with check (bucket_id = 'produtos' and (storage.foldername(name))[1] = minha_clinica()::text);
drop policy if exists "produtos: equipe troca" on storage.objects;
create policy "produtos: equipe troca" on storage.objects for update to authenticated
  using (bucket_id = 'produtos' and (storage.foldername(name))[1] = minha_clinica()::text);

-- ---------- 6. Vitrine pública (qualquer pessoa, sem login) ----------
create or replace function loja_publica(p_apelido text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c clinicas;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and tipo = 'loja'
    and coalesce((loja->>'ativa')::boolean, false);
  if not found then return null; end if;
  return jsonb_build_object(
    'nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp, 'instagram', c.instagram,
    'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara,
    'cor_fundo', c.cor_fundo, 'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
    'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto, 'tipo', c.tipo, 'vocabulario', c.vocabulario,
    'loja', c.loja,
    'categorias', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'nome', k.nome) order by k.ordem, k.nome), '[]'::jsonb)
                     from categorias_produto k where k.clinica_id = c.id),
    'produtos', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', p.id, 'nome', p.nome, 'marca', p.marca, 'descricao', p.descricao, 'categoria_id', p.categoria_id,
        'preco', p.preco, 'preco_promocional', p.preco_promocional, 'fotos', p.fotos, 'destaque', p.destaque,
        'controla_estoque', p.controla_estoque, 'estoque', least(p.estoque, 99),
        'variantes', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'nome', v.nome, 'preco', v.preco,
                        'estoque', least(v.estoque, 99)) order by v.ordem, v.nome), '[]'::jsonb)
                      from produto_variantes v where v.produto_id = p.id and v.ativo)
      ) order by p.destaque desc, p.nome), '[]'::jsonb)
      from produtos p where p.clinica_id = c.id and p.ativo));
end $$;

-- Cria o pedido: confere preços, estoque, frete, cupom e baixa o estoque.
-- p_itens: [{"produto": "<id>", "variante": "<id ou vazio>", "qtd": 2}, ...]
create or replace function criar_pedido(p_apelido text, p_itens jsonb, p_nome text, p_telefone text,
  p_entrega text, p_endereco text, p_bairro text, p_pagamento text, p_troco numeric, p_cupom text, p_obs text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  c clinicas; cfg jsonb; tel text; it jsonb; p produtos; v produto_variantes; qtd int; preco numeric;
  sub numeric := 0; fre numeric := 0; des numeric := 0; cp cupons; num int; ped uuid; pac uuid;
  b jsonb; achou boolean := false; linhas jsonb := '[]'::jsonb; tem_var boolean; n_itens int;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and tipo = 'loja'
    and coalesce((loja->>'ativa')::boolean, false) for update;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Loja indisponível no momento.'); end if;
  cfg := c.loja;

  -- Cliente
  if length(trim(coalesce(p_nome, ''))) < 3 then return jsonb_build_object('ok', false, 'erro', 'Informe seu nome.'); end if;
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  if length(tel) not in (10, 11) then return jsonb_build_object('ok', false, 'erro', 'WhatsApp inválido. Use DDD + número.'); end if;
  if (select count(*) from pedidos where clinica_id = c.id and regexp_replace(cliente_telefone, '\D', '', 'g') = tel
        and status = 'novo' and criado_em > now() - interval '2 hours') >= 3 then
    return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando. Fale com a loja pelo WhatsApp.');
  end if;

  -- Itens: preço e estoque sempre do banco, nunca do navegador
  n_itens := jsonb_array_length(coalesce(p_itens, '[]'::jsonb));
  if n_itens < 1 or n_itens > 40 then return jsonb_build_object('ok', false, 'erro', 'Carrinho vazio ou grande demais.'); end if;
  for it in select * from jsonb_array_elements(p_itens) loop
    qtd := coalesce((it->>'qtd')::int, 0);
    if qtd < 1 or qtd > 50 then return jsonb_build_object('ok', false, 'erro', 'Quantidade inválida.'); end if;
    select * into p from produtos where id = (it->>'produto')::uuid and clinica_id = c.id and ativo for update;
    if not found then return jsonb_build_object('ok', false, 'erro', 'Um produto do carrinho não está mais disponível.'); end if;
    tem_var := exists (select 1 from produto_variantes where produto_id = p.id and ativo);
    v := null;
    if tem_var then
      select * into v from produto_variantes where id = nullif(it->>'variante', '')::uuid and produto_id = p.id and ativo for update;
      if not found then return jsonb_build_object('ok', false, 'erro', 'Escolha a opção de ' || p.nome || '.'); end if;
      if p.controla_estoque and v.estoque < qtd then
        return jsonb_build_object('ok', false, 'erro', format('Só temos %s de %s (%s).', greatest(v.estoque, 0), p.nome, v.nome));
      end if;
      preco := coalesce(v.preco, p.preco_promocional, p.preco);
    else
      if p.controla_estoque and p.estoque < qtd then
        return jsonb_build_object('ok', false, 'erro', format('Só temos %s de %s.', greatest(p.estoque, 0), p.nome));
      end if;
      preco := coalesce(p.preco_promocional, p.preco);
    end if;
    sub := sub + preco * qtd;
    linhas := linhas || jsonb_build_object('produto', p.id, 'variante', v.id, 'nome', p.nome, 'vnome', v.nome,
                                           'qtd', qtd, 'preco', preco, 'controla', p.controla_estoque);
  end loop;

  -- Entrega ou retirada
  if p_entrega = 'retirada' then
    if not coalesce((cfg->>'retirada')::boolean, false) then return jsonb_build_object('ok', false, 'erro', 'Esta loja não tem retirada.'); end if;
  elsif p_entrega = 'entrega' then
    if not coalesce((cfg->>'entrega')::boolean, false) then return jsonb_build_object('ok', false, 'erro', 'Esta loja não faz entrega.'); end if;
    if length(trim(coalesce(p_endereco, ''))) < 8 then return jsonb_build_object('ok', false, 'erro', 'Informe o endereço de entrega.'); end if;
    for b in select * from jsonb_array_elements(coalesce(cfg->'bairros', '[]'::jsonb)) loop
      if lower(trim(b->>'nome')) = lower(trim(coalesce(p_bairro, ''))) then fre := coalesce((b->>'valor')::numeric, 0); achou := true; end if;
    end loop;
    if not achou then
      if cfg->>'frete_padrao' is null or cfg->>'frete_padrao' = '' then
        return jsonb_build_object('ok', false, 'erro', 'Ainda não entregamos neste bairro. Escolha retirar na loja ou fale conosco.');
      end if;
      fre := (cfg->>'frete_padrao')::numeric;
    end if;
    if coalesce((cfg->>'frete_gratis_acima')::numeric, 0) > 0 and sub >= (cfg->>'frete_gratis_acima')::numeric then fre := 0; end if;
  else
    return jsonb_build_object('ok', false, 'erro', 'Escolha entrega ou retirada.');
  end if;

  -- Pagamento
  if p_pagamento = 'pix' and coalesce(cfg->>'pix_chave', '') = '' then return jsonb_build_object('ok', false, 'erro', 'Pix indisponível. Escolha outra forma.'); end if;
  if p_pagamento = 'cartao' and not coalesce((cfg->>'aceita_cartao')::boolean, false) then return jsonb_build_object('ok', false, 'erro', 'Esta loja não aceita cartão.'); end if;
  if p_pagamento = 'dinheiro' and not coalesce((cfg->>'aceita_dinheiro')::boolean, false) then return jsonb_build_object('ok', false, 'erro', 'Esta loja não aceita dinheiro.'); end if;
  if p_pagamento not in ('pix','cartao','dinheiro') then return jsonb_build_object('ok', false, 'erro', 'Escolha a forma de pagamento.'); end if;

  if sub < coalesce((cfg->>'pedido_minimo')::numeric, 0) then
    return jsonb_build_object('ok', false, 'erro', 'O pedido mínimo é de R$ ' || to_char((cfg->>'pedido_minimo')::numeric, 'FM999G990D00') || '.');
  end if;

  -- Cupom
  if coalesce(trim(p_cupom), '') <> '' then
    select * into cp from cupons where clinica_id = c.id and upper(codigo) = upper(trim(p_cupom)) and ativo for update;
    if not found or (cp.validade is not null and cp.validade < current_date) or (cp.usos_max is not null and cp.usos >= cp.usos_max) then
      return jsonb_build_object('ok', false, 'erro', 'Cupom inválido ou vencido.');
    end if;
    if sub < coalesce(cp.minimo, 0) then
      return jsonb_build_object('ok', false, 'erro', 'Este cupom vale para compras a partir de R$ ' || to_char(cp.minimo, 'FM999G990D00') || '.');
    end if;
    if cp.tipo = 'percentual' then des := round(sub * least(cp.valor, 100) / 100, 2);
    elsif cp.tipo = 'valor' then des := least(cp.valor, sub);
    else des := fre; end if;
    update cupons set usos = usos + 1 where id = cp.id;
  end if;

  -- Cliente vira cadastro da loja (pelo WhatsApp)
  select id into pac from pacientes where clinica_id = c.id and regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel limit 1;
  if pac is null then
    insert into pacientes (clinica_id, nome, telefone, origem, criado_por)
    values (c.id, trim(p_nome), '(' || substr(tel, 1, 2) || ') ' || case when length(tel) = 11
              then substr(tel, 3, 5) || '-' || substr(tel, 8) else substr(tel, 3, 4) || '-' || substr(tel, 7) end,
            'Loja online', null)
    returning id into pac;
  end if;

  select coalesce(max(numero), 0) + 1 into num from pedidos where clinica_id = c.id;
  insert into pedidos (clinica_id, numero, paciente_id, cliente_nome, cliente_telefone, entrega, endereco, bairro, frete,
                       subtotal, desconto, total, cupom, pagamento, troco_para, observacoes)
  values (c.id, num, pac, trim(p_nome), p_telefone, p_entrega,
          case when p_entrega = 'entrega' then left(trim(p_endereco), 300) end,
          case when p_entrega = 'entrega' then left(trim(p_bairro), 80) end,
          fre, sub, des, greatest(sub + fre - des, 0), nullif(upper(trim(p_cupom)), ''), p_pagamento,
          case when p_pagamento = 'dinheiro' then p_troco end, left(nullif(trim(p_obs), ''), 500))
  returning id into ped;

  for it in select * from jsonb_array_elements(linhas) loop
    insert into pedido_itens (clinica_id, pedido_id, produto_id, variante_id, nome, variante, quantidade, preco_unit, total)
    values (c.id, ped, (it->>'produto')::uuid, nullif(it->>'variante', '')::uuid, it->>'nome', it->>'vnome',
            (it->>'qtd')::int, (it->>'preco')::numeric, (it->>'preco')::numeric * (it->>'qtd')::int);
    if (it->>'controla')::boolean then
      if nullif(it->>'variante', '') is not null then
        update produto_variantes set estoque = estoque - (it->>'qtd')::int where id = (it->>'variante')::uuid;
      else
        update produtos set estoque = estoque - (it->>'qtd')::int where id = (it->>'produto')::uuid;
      end if;
    end if;
  end loop;

  return jsonb_build_object('ok', true, 'id', ped, 'numero', num, 'total', greatest(sub + fre - des, 0));
end $$;

-- Acompanhar o pedido pelo link (o id é um código longo e impossível de adivinhar)
create or replace function pedido_publico(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'numero', p.numero, 'status', p.status, 'pago', p.pago, 'criado_em', p.criado_em,
    'cliente_nome', p.cliente_nome, 'entrega', p.entrega, 'endereco', p.endereco, 'bairro', p.bairro,
    'frete', p.frete, 'subtotal', p.subtotal, 'desconto', p.desconto, 'total', p.total, 'cupom', p.cupom,
    'pagamento', p.pagamento, 'troco_para', p.troco_para,
    'itens', (select coalesce(jsonb_agg(jsonb_build_object('nome', i.nome, 'variante', i.variante, 'quantidade', i.quantidade,
                'preco_unit', i.preco_unit, 'total', i.total)), '[]'::jsonb) from pedido_itens i where i.pedido_id = p.id),
    'loja', jsonb_build_object('nome', c.nome, 'apelido', c.apelido, 'whatsapp', c.whatsapp,
              'pix_chave', c.loja->>'pix_chave', 'pix_tipo', c.loja->>'pix_tipo', 'pix_nome', c.loja->>'pix_nome', 'pix_cidade', c.loja->>'pix_cidade',
              'endereco_retirada', c.loja->>'endereco_retirada'))
  from pedidos p join clinicas c on c.id = p.clinica_id where p.id = p_id
$$;

grant execute on function loja_publica(text) to anon, authenticated;
grant execute on function criar_pedido(text, jsonb, text, text, text, text, text, text, numeric, text, text) to anon, authenticated;
grant execute on function pedido_publico(uuid) to anon, authenticated;

-- Confere
select nome, tipo, loja from clinicas;
