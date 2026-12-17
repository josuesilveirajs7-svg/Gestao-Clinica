-- =====================================================================
-- termos.sql — Parte 9: termos assinados na tela (TCLE e uso de imagem)
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Regras: termo assinado não se altera nem se apaga. A autorização de imagem
-- pode ser REVOGADA (fica registrado quando e por quê).
-- Só dono e profissional (como a ficha clínica).
-- =====================================================================

-- ---------- 1. Modelos de termo (texto editável) ----------
-- Marcadores trocados na hora de assinar:
-- {paciente} {cpf} {nascimento} {clinica} {profissional} {registro} {cidade} {data}
create table if not exists modelos_termo (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  nome        text not null,
  tipo        text not null default 'consentimento' check (tipo in ('consentimento','imagem','outro')),
  texto       text not null,
  ativo       boolean default true,
  ordem       int default 0,
  criado_em   timestamptz default now()
);

-- ---------- 2. Termos assinados ----------
create table if not exists termos_assinados (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  paciente_id      uuid not null references pacientes(id),
  modelo_id        uuid references modelos_termo(id) on delete set null,
  nome_termo       text not null,
  tipo             text not null,
  texto_final      text not null,          -- texto exatamente como foi lido e assinado
  opcao_imagem     text,                   -- no termo de imagem: o que o paciente autorizou
  assinante_nome   text not null,          -- paciente ou responsável legal
  assinante_relacao text default 'Paciente',
  assinatura       text not null,          -- imagem da assinatura (PNG)
  profissional_id  uuid default auth.uid(),
  profissional_nome text,
  assinado_em      timestamptz default now(),
  revogado_em      timestamptz,
  revogado_motivo  text
);
create index if not exists termos_paciente_idx on termos_assinados (clinica_id, paciente_id);

-- ---------- 3. Permissões e RLS ----------
grant select, insert, update on modelos_termo to authenticated;
grant select, insert on termos_assinados to authenticated;
grant update (revogado_em, revogado_motivo) on termos_assinados to authenticated;  -- só a revogação pode mudar
alter table modelos_termo    enable row level security;
alter table termos_assinados enable row level security;

drop policy if exists "modelos_termo: ver" on modelos_termo;
create policy "modelos_termo: ver" on modelos_termo for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "modelos_termo: editar" on modelos_termo;
create policy "modelos_termo: editar" on modelos_termo for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "termos: ver" on termos_assinados;
create policy "termos: ver" on termos_assinados for select
  using (clinica_id = minha_clinica() and pode_ver_clinico());
drop policy if exists "termos: assinar" on termos_assinados;
create policy "termos: assinar" on termos_assinados for insert
  with check (clinica_id = minha_clinica() and pode_ver_clinico());
drop policy if exists "termos: revogar" on termos_assinados;
create policy "termos: revogar" on termos_assinados for update
  using (clinica_id = minha_clinica() and pode_ver_clinico())
  with check (clinica_id = minha_clinica() and pode_ver_clinico());

-- ---------- 4. Modelos iniciais (base para revisar com a profissional) ----------
do $$
declare c uuid;
begin
  select id into c from clinicas where apelido = 'patricia-castro';
  if c is null or exists (select 1 from modelos_termo where clinica_id = c) then return; end if;

  insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values
  (c, 'Termo de Consentimento Livre e Esclarecido (TCLE)', 'consentimento', 1,
'Eu, {paciente}, CPF {cpf}, declaro que fui informado(a) de forma clara por {profissional}, {registro}, sobre a avaliação, os procedimentos e as técnicas de fisioterapia e/ou estética indicados para o meu caso, seus objetivos, benefícios esperados, possíveis desconfortos, riscos e alternativas.

Declaro que tive a oportunidade de fazer perguntas e que elas foram respondidas. Entendo que os resultados variam de pessoa para pessoa e que não há garantia de resultado.

Comprometo-me a informar as minhas condições de saúde, os medicamentos em uso e qualquer alteração durante o tratamento, e a seguir as orientações recebidas.

Autorizo o registro das minhas informações no prontuário, que será mantido em sigilo conforme o Código de Ética da profissão e a Lei Geral de Proteção de Dados (Lei nº 13.709/2018). Sei que posso interromper o tratamento a qualquer momento.

{cidade}, {data}.'),

  (c, 'TCLE – Toxina botulínica', 'consentimento', 2,
'Eu, {paciente}, CPF {cpf}, declaro que fui informado(a) por {profissional}, {registro}, sobre o procedimento de aplicação de toxina botulínica, sua finalidade, a duração temporária do efeito, os cuidados antes e depois da aplicação e os possíveis efeitos adversos, como dor local, hematomas, inchaço, dor de cabeça, assimetria e queda temporária de pálpebra ou sobrancelha.

Declaro que informei se estou grávida ou amamentando, se tenho doenças neuromusculares, alergias, infecção no local ou se uso medicamentos que possam interferir no procedimento.

Entendo que o resultado depende de características individuais, que podem ser necessários retornos e que não há garantia de resultado. Comprometo-me a seguir as orientações pós-procedimento.

Autorizo o registro das informações no prontuário, mantido em sigilo conforme a Lei Geral de Proteção de Dados (Lei nº 13.709/2018).

{cidade}, {data}.'),

  (c, 'Autorização de uso de imagem', 'imagem', 3,
'Eu, {paciente}, CPF {cpf}, autorizo {profissional}, {registro}, a registrar fotos e vídeos das regiões tratadas durante a avaliação e o tratamento, conforme a opção que escolhi abaixo.

As imagens serão guardadas com segurança no prontuário. Se eu autorizar a divulgação, ela será feita sem expor meu nome e sem prometer resultados, respeitando o Código de Ética e as normas de publicidade do COFFITO e a Lei Geral de Proteção de Dados (Lei nº 13.709/2018).

Esta autorização é gratuita e posso revogá-la a qualquer momento, por escrito ou mensagem, sem prejuízo do meu tratamento.

{cidade}, {data}.');
end $$;

-- Confere
select nome, tipo from modelos_termo order by ordem;
