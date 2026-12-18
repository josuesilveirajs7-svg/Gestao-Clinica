-- =====================================================================
-- JP Sistemas · Replicar empresa (só o administrador do sistema)
-- Cria uma empresa nova a partir de outra: mesmo tipo, cores, fontes, horários, módulos,
-- serviços, categorias, produtos (com variações), pacotes, fichas e termos.
-- NÃO copia: clientes, agenda, pagamentos, pedidos, equipe, logo, contatos, chave Pix.
-- O estoque dos produtos começa zerado (cadastre as entradas em Estoque).
-- =====================================================================
alter table servicos add column if not exists foto text;

create or replace function replicar_empresa(p_origem uuid, p_nome text, p_apelido text) returns text
language plpgsql security definer set search_path = public as $$
declare nova uuid := gen_random_uuid(); ap text := lower(trim(coalesce(p_apelido, '')));
begin
  if meu_perfil() is distinct from 'admin_sistema' then return 'Sem permissão.'; end if;
  if trim(coalesce(p_nome, '')) = '' then return 'Informe o nome da nova empresa.'; end if;
  if ap !~ '^[a-z0-9][a-z0-9-]{1,38}$' then return 'Apelido inválido: use só letras minúsculas, números e hífen (mínimo 2).'; end if;
  if exists (select 1 from clinicas where apelido = ap) then return 'Esse apelido já existe. Escolha outro.'; end if;
  if not exists (select 1 from clinicas where id = p_origem) then return 'Empresa de origem não encontrada.'; end if;

  drop table if exists _mapa;
  create temp table _mapa on commit drop as
    select 'cat'::text as t, id as velho, gen_random_uuid() as novo from categorias where clinica_id = p_origem
    union all select 'srv', id, gen_random_uuid() from servicos where clinica_id = p_origem
    union all select 'ckp', id, gen_random_uuid() from categorias_produto where clinica_id = p_origem
    union all select 'prd', id, gen_random_uuid() from produtos where clinica_id = p_origem;

  insert into clinicas (id, nome, apelido, slogan, cor_primaria, cor_secundaria, cor_clara, cor_fundo, cor_texto, cor_destaque, cor_destaque2,
      fonte_titulo, fonte_texto, modalidades, modulos, horarios, intervalo_min, cidade, falta_desconta, online_ativo, online_mostrar_preco,
      online_antecedencia_h, online_dias, aviso_falta_h, mensagens, tipo, vocabulario, loja, online_pacotes, ativo)
  select nova, trim(p_nome), ap, slogan, cor_primaria, cor_secundaria, cor_clara, cor_fundo, cor_texto, cor_destaque, cor_destaque2,
      fonte_titulo, fonte_texto, modalidades, modulos, horarios, intervalo_min, cidade, falta_desconta, online_ativo, online_mostrar_preco,
      online_antecedencia_h, online_dias, aviso_falta_h, mensagens, tipo, vocabulario,
      case when loja is null then null else (loja - 'pix_chave' - 'pix_tipo' - 'pix_nome' - 'pix_cidade' - 'endereco_retirada') || '{"ativa": false}'::jsonb end,
      online_pacotes, true
    from clinicas where id = p_origem;

  insert into categorias (id, clinica_id, nome, ordem)
    select m.novo, nova, c.nome, c.ordem from categorias c join _mapa m on m.t = 'cat' and m.velho = c.id where c.clinica_id = p_origem;
  insert into servicos (id, clinica_id, categoria_id, nome, descricao, duracao_min, modalidades, preco_clinica, preco_domicilio, preco_online, ativo, comissao_pct, foto)
    select m.novo, nova, mc.novo, s.nome, s.descricao, s.duracao_min, s.modalidades, s.preco_clinica, s.preco_domicilio, s.preco_online, s.ativo, s.comissao_pct, s.foto
    from servicos s join _mapa m on m.t = 'srv' and m.velho = s.id left join _mapa mc on mc.t = 'cat' and mc.velho = s.categoria_id where s.clinica_id = p_origem;
  insert into categorias_produto (id, clinica_id, nome, ordem)
    select m.novo, nova, c.nome, c.ordem from categorias_produto c join _mapa m on m.t = 'ckp' and m.velho = c.id where c.clinica_id = p_origem;
  insert into produtos (id, clinica_id, categoria_id, nome, marca, descricao, preco, preco_promocional, fotos, controla_estoque, estoque, estoque_minimo, destaque, ativo, custo, codigo)
    select m.novo, nova, mc.novo, p.nome, p.marca, p.descricao, p.preco, p.preco_promocional, p.fotos, p.controla_estoque, 0, p.estoque_minimo, p.destaque, p.ativo, p.custo, p.codigo
    from produtos p join _mapa m on m.t = 'prd' and m.velho = p.id left join _mapa mc on mc.t = 'ckp' and mc.velho = p.categoria_id where p.clinica_id = p_origem;
  insert into produto_variantes (clinica_id, produto_id, nome, preco, estoque, ativo, ordem, custo)
    select nova, m.novo, v.nome, v.preco, 0, v.ativo, v.ordem, v.custo
    from produto_variantes v join _mapa m on m.t = 'prd' and m.velho = v.produto_id where v.clinica_id = p_origem;
  insert into pacotes (clinica_id, nome, servico_id, sessoes, preco, validade_dias, ativo)
    select nova, k.nome, ms.novo, k.sessoes, k.preco, k.validade_dias, k.ativo
    from pacotes k left join _mapa ms on ms.t = 'srv' and ms.velho = k.servico_id where k.clinica_id = p_origem;
  insert into modelos_ficha (clinica_id, tipo, nome, campos, ativo, ordem)
    select nova, tipo, nome, campos, ativo, ordem from modelos_ficha where clinica_id = p_origem;
  insert into modelos_termo (clinica_id, nome, tipo, texto, ativo, ordem)
    select nova, nome, tipo, texto, ativo, ordem from modelos_termo where clinica_id = p_origem;

  return 'ok';
end $$;
revoke all on function replicar_empresa(uuid, text, text) from public, anon;
grant execute on function replicar_empresa(uuid, text, text) to authenticated;
