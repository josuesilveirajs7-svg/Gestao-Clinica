-- =====================================================================
-- TIPO DE NEGÓCIO (clínica, estética, salão, outro)
-- Cada cliente do sistema escolhe o tipo e as palavras que aparecem
-- nas telas (paciente/cliente, ficha clínica/ficha técnica...).
-- Também instala modelos prontos de ficha, termos e serviços para salão.
-- Pode rodar quantas vezes quiser.
-- =====================================================================

alter table clinicas add column if not exists tipo text not null default 'clinica';
alter table clinicas add column if not exists vocabulario jsonb not null default '{}'::jsonb;

-- Página pública de agendamento passa a receber o tipo e as palavras
create or replace function agenda_publica(p_apelido text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c clinicas;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return null; end if;
  return jsonb_build_object(
    'nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp,
    'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara,
    'cor_fundo', c.cor_fundo, 'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
    'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto,
    'modalidades', c.modalidades, 'horarios', c.horarios, 'online_dias', c.online_dias,
    'mostrar_preco', c.online_mostrar_preco,
    'tipo', c.tipo, 'vocabulario', c.vocabulario,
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

-- ---------------------------------------------------------------------
-- Modelos prontos para SALÃO / BARBEARIA / UNHAS (fichas, termos, serviços e pacotes)
-- Quem pode: o administrador do sistema (qualquer cliente) ou a dona
-- (só a própria empresa). Não duplica: pula o que já tem o mesmo nome.
-- ---------------------------------------------------------------------
create or replace function instalar_modelos(p_clinica uuid, p_tipo text, p_servicos boolean) returns text
language plpgsql security definer set search_path = public as $$
declare n_f int := 0; n_t int := 0; n_s int := 0; k int := 0; cat uuid; m record; s record;
begin
  if not coalesce(meu_perfil() = 'admin_sistema' or (meu_perfil() = 'dono' and minha_clinica() = p_clinica), false) then
    return 'Sem permissão.';
  end if;
  if p_tipo <> 'salao' then return 'Ainda não há modelos prontos para este tipo.'; end if;

  -- Fichas
  for m in select * from (values
    ('anamnese', 'Ficha da cliente', 1, '[
      {"id":"t1","rotulo":"Preferências","tipo":"titulo"},
      {"id":"conheceu","rotulo":"Como conheceu o salão?","tipo":"escolha","opcoes":["Instagram","Indicação","Google","Passou na frente","Outro"]},
      {"id":"preferida","rotulo":"Profissional preferida","tipo":"texto"},
      {"id":"gosta","rotulo":"Do que gosta (café, água, música, conversa...)","tipo":"texto"},
      {"id":"t2","rotulo":"Cuidados","tipo":"titulo"},
      {"id":"alergia","rotulo":"Tem alergia a algum produto?","tipo":"sim_nao"},
      {"id":"alergia_qual","rotulo":"Qual alergia?","tipo":"texto"},
      {"id":"gestante","rotulo":"Gestante ou amamentando?","tipo":"sim_nao"},
      {"id":"sensivel","rotulo":"Couro cabeludo ou pele sensível?","tipo":"sim_nao"},
      {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]'),
    ('avaliacao', 'Diagnóstico capilar', 2, '[
      {"id":"fio","rotulo":"Tipo de fio","tipo":"escolha","opcoes":["Liso","Ondulado","Cacheado","Crespo"]},
      {"id":"espessura","rotulo":"Espessura","tipo":"escolha","opcoes":["Fino","Médio","Grosso"]},
      {"id":"couro","rotulo":"Couro cabeludo","tipo":"escolha","opcoes":["Normal","Oleoso","Seco","Misto","Com caspa"]},
      {"id":"estado","rotulo":"Estado do fio","tipo":"multipla","opcoes":["Saudável","Ressecado","Poroso","Quebradiço","Elástico","Pontas duplas"]},
      {"id":"quimica","rotulo":"Química anterior","tipo":"multipla","opcoes":["Nenhuma","Coloração","Descoloração","Progressiva ou alisamento","Relaxamento","Permanente","Henna"]},
      {"id":"ultima_quimica","rotulo":"Data da última química","tipo":"data"},
      {"id":"teste_mecha","rotulo":"Teste de mecha feito?","tipo":"sim_nao"},
      {"id":"resultado_teste","rotulo":"Resultado do teste","tipo":"texto"},
      {"id":"objetivo","rotulo":"O que a cliente quer","tipo":"texto_longo"}]'),
    ('plano', 'Cronograma capilar', 3, '[
      {"id":"objetivo","rotulo":"Objetivo","tipo":"texto_longo"},
      {"id":"sessoes","rotulo":"Número de sessões","tipo":"numero"},
      {"id":"frequencia","rotulo":"Frequência","tipo":"escolha","opcoes":["Semanal","Quinzenal","Mensal"]},
      {"id":"etapas","rotulo":"Etapas (hidratação, nutrição, reconstrução)","tipo":"texto_longo"},
      {"id":"casa","rotulo":"Produtos para usar em casa","tipo":"texto_longo"},
      {"id":"reavaliacao","rotulo":"Reavaliar em","tipo":"data"}]'),
    ('evolucao', 'Atendimento – Cabelo', 4, '[
      {"id":"servico","rotulo":"Serviço feito","tipo":"texto"},
      {"id":"formula","rotulo":"Fórmula (marca, número, oxidante, proporção)","tipo":"texto_longo"},
      {"id":"pausa","rotulo":"Tempo de pausa (min)","tipo":"numero"},
      {"id":"produtos","rotulo":"Produtos usados","tipo":"texto_longo"},
      {"id":"satisfacao","rotulo":"Satisfação da cliente (0 a 10)","tipo":"escala"},
      {"id":"proxima","rotulo":"Anotar para a próxima vez","tipo":"texto_longo"}]'),
    ('evolucao', 'Atendimento – Unhas', 5, '[
      {"id":"servico","rotulo":"Serviço","tipo":"escolha","opcoes":["Manicure","Pedicure","Pé e mão","Alongamento em gel","Fibra de vidro","Esmaltação em gel","Manutenção"]},
      {"id":"cor","rotulo":"Cor ou esmalte","tipo":"texto"},
      {"id":"formato","rotulo":"Formato","tipo":"escolha","opcoes":["Quadrada","Redonda","Amendoada","Bailarina","Stiletto"]},
      {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]'),
    ('evolucao', 'Atendimento – Barbearia', 6, '[
      {"id":"servico","rotulo":"Serviço","tipo":"escolha","opcoes":["Corte","Barba","Corte e barba","Pigmentação","Sobrancelha"]},
      {"id":"maquina","rotulo":"Máquina e pentes usados","tipo":"texto"},
      {"id":"estilo","rotulo":"Estilo do corte","tipo":"texto"},
      {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]')
  ) as v(tipo, nome, ordem, campos) loop
    if not exists (select 1 from modelos_ficha where clinica_id = p_clinica and nome = m.nome) then
      insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos) values (p_clinica, m.tipo, m.nome, m.ordem, m.campos::jsonb);
      n_f := n_f + 1;
    end if;
  end loop;

  -- Termos
  for m in select * from (values
    ('Termo de responsabilidade – química', 'consentimento', 1,
'Eu, {paciente}, CPF {cpf}, declaro que fui informada por {profissional} sobre o procedimento químico que vou fazer (coloração, descoloração, alisamento ou similar), seus cuidados, riscos e resultados esperados.

Informei se tenho alergias, se estou gestante ou amamentando e quais químicas fiz antes. Entendo que o resultado pode variar conforme o histórico e o estado do meu cabelo, e que foi oferecido o teste de mecha e o teste de alergia antes do procedimento.

Comprometo-me a seguir as orientações de cuidado em casa.

{cidade}, {data}.'),
    ('Autorização de uso de imagem', 'imagem', 2,
'Eu, {paciente}, CPF {cpf}, autorizo {clinica} a registrar fotos e vídeos do meu atendimento, conforme a opção que escolhi abaixo.

Se eu autorizar a divulgação, as imagens poderão ser usadas nas redes sociais e materiais de divulgação, sem expor dados pessoais além da imagem, conforme a Lei Geral de Proteção de Dados (Lei nº 13.709/2018).

Esta autorização é gratuita e posso revogá-la a qualquer momento, por escrito ou mensagem.

{cidade}, {data}.')
  ) as v(nome, tipo, ordem, texto) loop
    if not exists (select 1 from modelos_termo where clinica_id = p_clinica and nome = m.nome) then
      insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values (p_clinica, m.nome, m.tipo, m.ordem, m.texto);
      n_t := n_t + 1;
    end if;
  end loop;

  -- Serviços de exemplo (preço em branco = a definir)
  if p_servicos then
    for m in select * from (values ('Cabelo', 1), ('Unhas', 2), ('Barbearia', 3)) as v(nome, ordem) loop
      select id into cat from categorias where clinica_id = p_clinica and nome = m.nome limit 1;
      if cat is null then
        insert into categorias (clinica_id, nome, ordem) values (p_clinica, m.nome, m.ordem) returning id into cat;
      end if;
      for s in select * from (values
        ('Cabelo', 'Corte feminino', 60), ('Cabelo', 'Escova', 45), ('Cabelo', 'Coloração', 120),
        ('Cabelo', 'Hidratação', 60), ('Cabelo', 'Progressiva', 180),
        ('Unhas', 'Manicure', 40), ('Unhas', 'Pedicure', 50), ('Unhas', 'Pé e mão', 80),
        ('Barbearia', 'Corte masculino', 30), ('Barbearia', 'Barba', 30)
      ) as x(categoria, nome, duracao) where x.categoria = m.nome loop
        if not exists (select 1 from servicos where clinica_id = p_clinica and nome = s.nome) then
          insert into servicos (clinica_id, categoria_id, nome, duracao_min, modalidades)
            values (p_clinica, cat, s.nome, s.duracao, array['clinica']);
          n_s := n_s + 1;
        end if;
      end loop;
      cat := null;
    end loop;
  end if;

  -- Pacotes de exemplo (preço em branco = a definir)
  if p_servicos then
    for m in select * from (values
      ('Pacote 4 escovas', 'Escova', 4, 60),
      ('Cronograma capilar – 8 hidratações', 'Hidratação', 8, 90),
      ('Mão do mês – 4 manicures', 'Manicure', 4, 35),
      ('Barba do mês – 4 barbas', 'Barba', 4, 35)
    ) as v(nome, servico, sessoes, validade) loop
      if not exists (select 1 from pacotes where clinica_id = p_clinica and nome = m.nome) then
        insert into pacotes (clinica_id, nome, servico_id, sessoes, validade_dias)
          values (p_clinica, m.nome, (select id from servicos where clinica_id = p_clinica and nome = m.servico limit 1), m.sessoes, m.validade);
        k := k + 1;
      end if;
    end loop;
  end if;

  return format('%s modelos de ficha, %s termos, %s serviços e %s pacotes instalados.', n_f, n_t, n_s, coalesce(k, 0));
end $$;
grant execute on function instalar_modelos(uuid, text, boolean) to authenticated;

-- Confere
select nome, tipo from clinicas;
