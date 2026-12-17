-- =====================================================================
-- PÁGINA DE AGENDAMENTO: apresentação (quem sou eu), Instagram,
-- registro profissional e endereço na página pública.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
alter table clinicas add column if not exists sobre jsonb not null default '{}'::jsonb;  -- {titulo, texto, foto_url}
alter table clinicas add column if not exists online_pacotes boolean not null default true;  -- oferecer pacotes no agendamento

create or replace function agenda_publica(p_apelido text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c clinicas;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return null; end if;
  return jsonb_build_object(
    'nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp, 'instagram', c.instagram,
    'registro', c.registro, 'responsavel', c.responsavel, 'endereco', c.endereco, 'cidade', c.cidade, 'sobre', c.sobre,
    'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara,
    'cor_fundo', c.cor_fundo, 'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
    'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto,
    'modalidades', c.modalidades, 'horarios', c.horarios, 'online_dias', c.online_dias,
    'mostrar_preco', c.online_mostrar_preco, 'online_pacotes', c.online_pacotes,
    'tipo', c.tipo, 'vocabulario', c.vocabulario,
    -- Pacotes do catálogo (preço só se a clínica mostra preços)
    'pacotes', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'nome', k.nome, 'servico_id', k.servico_id, 'sessoes', k.sessoes,
                  'preco', case when c.online_mostrar_preco then k.preco end) order by k.sessoes), '[]'::jsonb)
                from pacotes k where k.clinica_id = c.id and coalesce(k.ativo, true)),
    'servicos', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', s.id, 'nome', s.nome, 'descricao', s.descricao, 'duracao_min', s.duracao_min,
        'modalidades', s.modalidades, 'categoria', cat.nome,
        'preco_clinica',   case when c.online_mostrar_preco then s.preco_clinica end,
        'preco_domicilio', case when c.online_mostrar_preco then s.preco_domicilio end,
        'preco_online',    case when c.online_mostrar_preco then s.preco_online end
      ) order by cat.ordem nulls last, s.nome), '[]'::jsonb)
      from servicos s left join categorias cat on cat.id = s.categoria_id
      where s.clinica_id = c.id and s.ativo));
end $$;
grant execute on function agenda_publica(text) to anon, authenticated;

select nome, sobre from clinicas;
