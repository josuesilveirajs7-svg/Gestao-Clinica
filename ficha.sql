-- =====================================================================
-- ficha.sql — Parte 5: ficha clínica (anamnese, avaliação, plano, evolução)
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Dado de saúde é dado sensível (LGPD). Regras desta parte:
--  * Só DONO e PROFISSIONAL da clínica veem e escrevem a ficha.
--    Recepção e administrador do sistema NÃO veem.
--  * Nada se apaga nem se altera: correção = nova versão ligada à anterior.
--  * Fotos ficam em pasta privada, abertas só com link temporário.
--  * Cada abertura de ficha fica registrada na auditoria.
-- =====================================================================

-- Quem pode ver dados clínicos
create or replace function pode_ver_clinico() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select perfil in ('dono','profissional') from usuarios where id = auth.uid()), false)
$$;
grant execute on function pode_ver_clinico() to authenticated;

-- ---------- 1. Modelos de ficha (editáveis, sem mexer no código) ----------
-- campos: lista de { id, rotulo, tipo, opcoes, unidade }
-- tipos: titulo, texto, texto_longo, numero, escolha, multipla, sim_nao, escala, data
create table if not exists modelos_ficha (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  tipo        text not null check (tipo in ('anamnese','avaliacao','plano','evolucao')),
  nome        text not null,
  campos      jsonb not null default '[]',
  ativo       boolean default true,
  ordem       int default 0,
  criado_em   timestamptz default now()
);

-- ---------- 2. Registros clínicos ----------
-- Guarda uma cópia dos campos do modelo: mudar o modelo depois não estraga fichas antigas.
create table if not exists registros (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  paciente_id      uuid not null references pacientes(id),
  tipo             text not null check (tipo in ('anamnese','avaliacao','plano','evolucao')),
  modelo_id        uuid references modelos_ficha(id) on delete set null,
  modelo_nome      text,
  campos           jsonb not null default '[]',
  respostas        jsonb not null default '{}',
  agendamento_id   uuid references agendamentos(id),
  data             date not null default current_date,
  autor_id         uuid default auth.uid(),
  autor_nome       text,
  corrige_id       uuid references registros(id),   -- preenchido quando é correção
  motivo_correcao  text,
  criado_em        timestamptz default now()
);
create index if not exists registros_paciente_idx on registros (clinica_id, paciente_id);

-- ---------- 3. Fotos ----------
create table if not exists fotos (
  id           uuid primary key default gen_random_uuid(),
  clinica_id   uuid not null references clinicas(id) on delete cascade,
  paciente_id  uuid not null references pacientes(id),
  registro_id  uuid references registros(id),
  caminho      text not null,      -- caminho no Storage (pasta privada)
  legenda      text,
  autor_id     uuid default auth.uid(),
  criado_em    timestamptz default now()
);
create index if not exists fotos_paciente_idx on fotos (clinica_id, paciente_id);

insert into storage.buckets (id, name, public) values ('fotos', 'fotos', false)
on conflict (id) do nothing;

-- ---------- 4. Auditoria (quem viu ou registrou o quê) ----------
create table if not exists auditoria (
  id           bigint generated always as identity primary key,
  clinica_id   uuid not null references clinicas(id) on delete cascade,
  usuario_id   uuid default auth.uid(),
  acao         text not null,     -- ver_ficha, criar_registro, corrigir_registro, enviar_foto
  paciente_id  uuid,
  registro_id  uuid,
  em           timestamptz default now()
);
create index if not exists auditoria_clinica_idx on auditoria (clinica_id, em desc);

-- ---------- 5. Permissões e RLS ----------
grant select, insert, update on modelos_ficha to authenticated;
grant select, insert on registros, fotos, auditoria to authenticated;   -- sem update/delete: nada se apaga
alter table modelos_ficha enable row level security;
alter table registros     enable row level security;
alter table fotos         enable row level security;
alter table auditoria     enable row level security;

-- Modelos: a equipe clínica usa; dono e administrador editam
drop policy if exists "modelos: ver" on modelos_ficha;
create policy "modelos: ver" on modelos_ficha for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "modelos: editar" on modelos_ficha;
create policy "modelos: editar" on modelos_ficha for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

-- Registros e fotos: só dono e profissional da própria clínica
drop policy if exists "registros: ver" on registros;
create policy "registros: ver" on registros for select
  using (clinica_id = minha_clinica() and pode_ver_clinico());
drop policy if exists "registros: criar" on registros;
create policy "registros: criar" on registros for insert
  with check (clinica_id = minha_clinica() and pode_ver_clinico() and autor_id = auth.uid());

drop policy if exists "fotos: ver" on fotos;
create policy "fotos: ver" on fotos for select
  using (clinica_id = minha_clinica() and pode_ver_clinico());
drop policy if exists "fotos: criar" on fotos;
create policy "fotos: criar" on fotos for insert
  with check (clinica_id = minha_clinica() and pode_ver_clinico());

-- Auditoria: todos registram a própria ação; só o dono consulta
drop policy if exists "auditoria: registrar" on auditoria;
create policy "auditoria: registrar" on auditoria for insert
  with check (clinica_id = minha_clinica() and usuario_id = auth.uid());
drop policy if exists "auditoria: dono consulta" on auditoria;
create policy "auditoria: dono consulta" on auditoria for select
  using (clinica_id = minha_clinica() and meu_perfil() = 'dono');

-- Arquivos de foto: pasta da clínica, só dono e profissional
drop policy if exists "fotos arquivo: enviar" on storage.objects;
create policy "fotos arquivo: enviar" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = minha_clinica()::text and pode_ver_clinico());
drop policy if exists "fotos arquivo: ver" on storage.objects;
create policy "fotos arquivo: ver" on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = minha_clinica()::text and pode_ver_clinico());

-- ---------- 6. Modelos iniciais da clínica piloto ----------
-- Ponto de partida: a Patrícia deve revisar e ajustar.
do $$
declare c uuid;
begin
  select id into c from clinicas where apelido = 'patricia-castro';
  if c is null or exists (select 1 from modelos_ficha where clinica_id = c) then return; end if;

  insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos) values
  (c, 'anamnese', 'Anamnese – Fisioterapia', 1, '[
    {"id":"t1","rotulo":"Queixa","tipo":"titulo"},
    {"id":"queixa","rotulo":"Queixa principal","tipo":"texto_longo"},
    {"id":"hda","rotulo":"História da doença atual","tipo":"texto_longo"},
    {"id":"inicio","rotulo":"Há quanto tempo?","tipo":"texto"},
    {"id":"eva","rotulo":"Dor agora (0 a 10)","tipo":"escala"},
    {"id":"piora","rotulo":"O que piora","tipo":"texto"},
    {"id":"melhora","rotulo":"O que melhora","tipo":"texto"},
    {"id":"t2","rotulo":"Histórico","tipo":"titulo"},
    {"id":"doencas","rotulo":"Doenças associadas","tipo":"multipla","opcoes":["Hipertensão","Diabetes","Cardiopatia","Osteoporose","Artrose","Hérnia de disco","Outra"]},
    {"id":"cirurgias","rotulo":"Cirurgias","tipo":"texto_longo"},
    {"id":"medicamentos","rotulo":"Medicamentos em uso","tipo":"texto_longo"},
    {"id":"exames","rotulo":"Exames de imagem / laudos","tipo":"texto_longo"},
    {"id":"atividade","rotulo":"Atividade física","tipo":"escolha","opcoes":["Sedentário","Pouco ativo","Ativo","Atleta"]},
    {"id":"profissao","rotulo":"Profissão / rotina","tipo":"texto"},
    {"id":"sono","rotulo":"Qualidade do sono","tipo":"escolha","opcoes":["Boa","Regular","Ruim"]},
    {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]'),

  (c, 'anamnese', 'Anamnese – Estética', 2, '[
    {"id":"objetivo","rotulo":"Objetivo do tratamento","tipo":"texto_longo"},
    {"id":"anteriores","rotulo":"Tratamentos estéticos anteriores","tipo":"texto_longo"},
    {"id":"gestante","rotulo":"Gestante ou amamentando?","tipo":"sim_nao"},
    {"id":"alergias","rotulo":"Alergias (cosméticos, medicamentos)","tipo":"texto"},
    {"id":"doencas","rotulo":"Condições de saúde","tipo":"multipla","opcoes":["Hipertensão","Diabetes","Problemas circulatórios","Trombose","Doença de pele","Marca-passo","Câncer (atual ou prévio)","Outra"]},
    {"id":"medicamentos","rotulo":"Medicamentos em uso","tipo":"texto_longo"},
    {"id":"anticoncepcional","rotulo":"Usa anticoncepcional?","tipo":"sim_nao"},
    {"id":"agua","rotulo":"Ingestão de água","tipo":"escolha","opcoes":["Menos de 1 L","1 a 2 L","Mais de 2 L"]},
    {"id":"intestino","rotulo":"Intestino","tipo":"escolha","opcoes":["Regular","Preso","Solto"]},
    {"id":"exercicio","rotulo":"Atividade física","tipo":"escolha","opcoes":["Não pratica","1 a 2x por semana","3x ou mais por semana"]},
    {"id":"fuma","rotulo":"Fuma?","tipo":"sim_nao"},
    {"id":"filtro","rotulo":"Usa filtro solar diariamente?","tipo":"sim_nao"},
    {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]'),

  (c, 'avaliacao', 'Avaliação – Traumato-ortopédica', 3, '[
    {"id":"regiao","rotulo":"Região avaliada","tipo":"texto"},
    {"id":"eva","rotulo":"Dor (0 a 10)","tipo":"escala"},
    {"id":"inspecao","rotulo":"Inspeção e postura","tipo":"texto_longo"},
    {"id":"palpacao","rotulo":"Palpação","tipo":"texto_longo"},
    {"id":"adm","rotulo":"Amplitude de movimento","tipo":"texto_longo"},
    {"id":"forca","rotulo":"Força muscular","tipo":"texto_longo"},
    {"id":"testes","rotulo":"Testes especiais","tipo":"texto_longo"},
    {"id":"funcional","rotulo":"Marcha / funcionalidade","tipo":"texto_longo"},
    {"id":"diagnostico","rotulo":"Diagnóstico cinético-funcional","tipo":"texto_longo"}]'),

  (c, 'avaliacao', 'Avaliação – Corporal', 4, '[
    {"id":"peso","rotulo":"Peso","tipo":"numero","unidade":"kg"},
    {"id":"altura","rotulo":"Altura","tipo":"numero","unidade":"cm"},
    {"id":"t1","rotulo":"Perimetria","tipo":"titulo"},
    {"id":"braco","rotulo":"Braço","tipo":"numero","unidade":"cm"},
    {"id":"cintura","rotulo":"Cintura","tipo":"numero","unidade":"cm"},
    {"id":"abdomen","rotulo":"Abdômen","tipo":"numero","unidade":"cm"},
    {"id":"quadril","rotulo":"Quadril","tipo":"numero","unidade":"cm"},
    {"id":"coxa","rotulo":"Coxa","tipo":"numero","unidade":"cm"},
    {"id":"t2","rotulo":"Análise","tipo":"titulo"},
    {"id":"biotipo","rotulo":"Biotipo","tipo":"escolha","opcoes":["Ginoide","Androide","Misto"]},
    {"id":"celulite","rotulo":"Celulite","tipo":"escolha","opcoes":["Não","Grau I","Grau II","Grau III","Grau IV"]},
    {"id":"flacidez","rotulo":"Flacidez","tipo":"escolha","opcoes":["Não","Leve","Moderada","Acentuada"]},
    {"id":"edema","rotulo":"Edema / retenção","tipo":"sim_nao"},
    {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]'),

  (c, 'avaliacao', 'Avaliação – Facial', 5, '[
    {"id":"fototipo","rotulo":"Fototipo (Fitzpatrick)","tipo":"escolha","opcoes":["I","II","III","IV","V","VI"]},
    {"id":"tipo_pele","rotulo":"Tipo de pele","tipo":"escolha","opcoes":["Normal","Seca","Oleosa","Mista","Sensível"]},
    {"id":"alteracoes","rotulo":"Alterações","tipo":"multipla","opcoes":["Acne","Manchas","Rugas finas","Rugas profundas","Flacidez","Poros dilatados","Olheiras","Cicatrizes"]},
    {"id":"rotina","rotulo":"Rotina de cuidados","tipo":"texto_longo"},
    {"id":"obs","rotulo":"Observações","tipo":"texto_longo"}]'),

  (c, 'plano', 'Plano de tratamento', 6, '[
    {"id":"objetivos","rotulo":"Objetivos","tipo":"texto_longo"},
    {"id":"condutas","rotulo":"Condutas / técnicas","tipo":"texto_longo"},
    {"id":"sessoes","rotulo":"Número de sessões","tipo":"numero"},
    {"id":"frequencia","rotulo":"Frequência","tipo":"escolha","opcoes":["1x por semana","2x por semana","3x por semana","Quinzenal"]},
    {"id":"reavaliacao","rotulo":"Reavaliar em","tipo":"data"},
    {"id":"orientacoes","rotulo":"Orientações para casa","tipo":"texto_longo"}]'),

  (c, 'evolucao', 'Evolução da sessão', 7, '[
    {"id":"eva_antes","rotulo":"Dor antes (0 a 10)","tipo":"escala"},
    {"id":"procedimento","rotulo":"Procedimento realizado","tipo":"texto_longo"},
    {"id":"parametros","rotulo":"Parâmetros dos aparelhos","tipo":"texto_longo"},
    {"id":"produtos","rotulo":"Produtos usados","tipo":"texto"},
    {"id":"resposta","rotulo":"Reação / resposta do paciente","tipo":"texto_longo"},
    {"id":"eva_depois","rotulo":"Dor depois (0 a 10)","tipo":"escala"},
    {"id":"proxima","rotulo":"Planejar para a próxima sessão","tipo":"texto"}]');
end $$;

-- Confere
select tipo, nome from modelos_ficha order by ordem;
