-- =====================================================================
-- JP Sistemas · Upgrade configurável por serviço
--  aceita_upgrade = o cliente pode adicionar upgrade a este atendimento
--  opcao_upgrade  = este serviço aparece na lista "Qual upgrade você quer?"
-- Pode rodar mais de uma vez.
-- =====================================================================
alter table servicos add column if not exists aceita_upgrade boolean default false;
alter table servicos add column if not exists opcao_upgrade  boolean default false;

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
        'id', s.id, 'nome', s.nome, 'descricao', s.descricao, 'foto', s.foto, 'duracao_min', s.duracao_min,
        'modalidades', s.modalidades, 'categoria', cat.nome,
        'aceita_upgrade', coalesce(s.aceita_upgrade, false), 'opcao_upgrade', coalesce(s.opcao_upgrade, false),
        'preco_clinica',   case when c.online_mostrar_preco then s.preco_clinica end,
        'preco_domicilio', case when c.online_mostrar_preco then s.preco_domicilio end,
        'preco_online',    case when c.online_mostrar_preco then s.preco_online end
      ) order by cat.ordem nulls last, s.nome), '[]'::jsonb)
      from servicos s left join categorias cat on cat.id = s.categoria_id
      where s.clinica_id = c.id and s.ativo));
end $$;
grant execute on function agenda_publica(text) to anon, authenticated;

-- Patrícia Castro Fisioterapia:
--  aceitam upgrade: tudo, menos fisioterapia (exceto Liberação miofascial)
--  aparecem na lista de upgrade: Drenagem facial, Liberação miofascial,
--  Drenagem linfática, Massagem redutora e Massagem relaxante
update servicos s set
  aceita_upgrade = (coalesce(c.nome, '') not ilike '%fisio%' or s.nome ilike 'libera%miofascial%'),
  opcao_upgrade  = (s.nome ilike 'drenagem facial%' or s.nome ilike 'libera%miofascial%' or s.nome ilike 'drenagem linf%'
                    or s.nome ilike 'massagem redutora%' or s.nome ilike 'massagem relaxante%')
from clinicas k, categorias c
where s.clinica_id = k.id and k.apelido = 'patricia-castro' and c.id = s.categoria_id
  and s.nome <> 'Upgrade';
