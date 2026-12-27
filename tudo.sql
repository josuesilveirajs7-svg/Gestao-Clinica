-- tudo.sql — TODAS as partes do banco, na ordem. Pode rodar quantas vezes quiser.
-- (Não inclui usuarios.sql, que liga logins específicos.)

-- ################ banco.sql ################
-- =====================================================================
-- banco.sql — Estrutura inicial do sistema (Parte 1: clínicas e usuários)
-- Como usar: no Supabase, abra "SQL Editor", cole TUDO e clique em "Run".
-- Pode rodar de novo sem problema (usa "if not exists").
-- =====================================================================

-- ---------- 1. Tabela de clínicas (cada cliente do sistema) ----------
-- Tudo o que muda de uma clínica para outra fica aqui, NUNCA no código.
create table if not exists clinicas (
  id              uuid primary key default gen_random_uuid(),
  nome            text not null,                 -- nome que aparece no app
  apelido         text unique not null,          -- curto, sem espaço (ex.: patricia-castro)
  slogan          text,
  logo_url        text,                          -- link da logo no Storage
  -- Cores da marca (formato #RRGGBB)
  cor_primaria    text default '#004AAD',        -- botões e destaques principais
  cor_secundaria  text default '#042C60',        -- topo e títulos
  cor_clara       text default '#CADFFE',        -- fundos suaves, etiquetas
  cor_fundo       text default '#F8F8F8',        -- fundo das telas
  cor_texto       text default '#0F2427',        -- texto
  cor_destaque    text default '#FF8A5B',        -- alertas e chamadas
  cor_destaque2   text default '#FFC857',        -- detalhes
  -- Fontes (nomes do Google Fonts)
  fonte_titulo    text default 'Fraunces',
  fonte_texto     text default 'Open Sans',
  -- Contatos e dados profissionais
  whatsapp        text,
  instagram       text,
  email           text,
  endereco        text,
  registro        text,                          -- ex.: Crefito-6 394992-F
  modalidades     text[] default array['domicilio'], -- clinica, domicilio, online
  modulos         jsonb  default '{"agenda":true,"pacientes":true,"servicos":true,"ficha":true}',
  ativo           boolean default true,
  criado_em       timestamptz default now()
);

-- ---------- 2. Usuários (quem entra no sistema e de qual clínica é) ----------
-- O "id" é o mesmo do usuário criado em Authentication > Users.
create table if not exists usuarios (
  id          uuid primary key references auth.users(id) on delete cascade,
  clinica_id  uuid references clinicas(id),
  nome        text not null,
  perfil      text not null default 'profissional'
              check (perfil in ('admin_sistema','dono','profissional','recepcao')),
  ativo       boolean default true,
  criado_em   timestamptz default now()
);

-- ---------- 3. Funções de apoio para a segurança ----------
-- Devolve a clínica do usuário logado.
create or replace function minha_clinica() returns uuid
language sql stable security definer set search_path = public as $$
  select clinica_id from usuarios where id = auth.uid()
$$;

-- Devolve o perfil do usuário logado.
create or replace function meu_perfil() returns text
language sql stable security definer set search_path = public as $$
  select perfil from usuarios where id = auth.uid()
$$;

-- ---------- 3b. Permissões para o app (projetos novos do Supabase não dão sozinhos) ----------
grant usage on schema public to authenticated;
grant select, insert, update, delete on clinicas, usuarios to authenticated;
grant execute on function minha_clinica(), meu_perfil() to authenticated;

-- ---------- 4. RLS: cada clínica só vê os próprios dados ----------
alter table clinicas enable row level security;
alter table usuarios enable row level security;

drop policy if exists "ver minha clinica" on clinicas;
create policy "ver minha clinica" on clinicas for select
  using (id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "editar minha clinica" on clinicas;
create policy "editar minha clinica" on clinicas for update
  using ((id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "admin cria clinicas" on clinicas;
create policy "admin cria clinicas" on clinicas for insert
  with check (meu_perfil() = 'admin_sistema');

drop policy if exists "ver usuarios da minha clinica" on usuarios;
create policy "ver usuarios da minha clinica" on usuarios for select
  using (id = auth.uid() or clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "admin gerencia usuarios" on usuarios;
create policy "admin gerencia usuarios" on usuarios for all
  using (meu_perfil() = 'admin_sistema') with check (meu_perfil() = 'admin_sistema');

-- ---------- 5. Pasta das logos (Storage) ----------
-- Logos são públicas (aparecem até na tela de login). Fotos de paciente
-- NÃO vão aqui: terão uma pasta privada própria na próxima parte.
insert into storage.buckets (id, name, public)
values ('logos', 'logos', true)
on conflict (id) do nothing;

drop policy if exists "logo: dono envia" on storage.objects;
create policy "logo: dono envia" on storage.objects for insert to authenticated
  with check (bucket_id = 'logos' and (storage.foldername(name))[1] = minha_clinica()::text
              and meu_perfil() in ('dono','admin_sistema'));

drop policy if exists "logo: dono troca" on storage.objects;
create policy "logo: dono troca" on storage.objects for update to authenticated
  using (bucket_id = 'logos' and (storage.foldername(name))[1] = minha_clinica()::text
         and meu_perfil() in ('dono','admin_sistema'));

-- ---------- 6. Clínica piloto ----------
insert into clinicas (nome, apelido, slogan, whatsapp, instagram, email, registro, modalidades)
values ('Patrícia Castro Fisioterapia', 'patricia-castro',
        'Fisioterapia e estética no conforto da sua casa',
        '(85) 99617-9620', '@fisiopatriciapcast', 'fisiopatriciapcast@gmail.com',
        'Crefito-6 394992-F', array['domicilio'])
on conflict (apelido) do nothing;

-- ---------- 7. Ligar usuários à clínica (rodar DEPOIS de criar os logins) ----------
-- 1) Em Authentication > Users > Add user, crie o seu login e o da Patrícia.
-- 2) Troque os e-mails abaixo e rode só este bloco:
--
-- insert into usuarios (id, clinica_id, nome, perfil)
-- select u.id, c.id, 'Josué Silveira', 'admin_sistema'
--   from auth.users u, clinicas c
--  where u.email = 'SEU-EMAIL@gmail.com' and c.apelido = 'patricia-castro';
--
-- insert into usuarios (id, clinica_id, nome, perfil)
-- select u.id, c.id, 'Patrícia Castro', 'dono'
--   from auth.users u, clinicas c
--  where u.email = 'fisiopatriciapcast@gmail.com' and c.apelido = 'patricia-castro';

-- ################ servicos.sql ################
-- =====================================================================
-- servicos.sql — Parte 2: categorias e serviços
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- ---------- 1. Categorias de serviço (ex.: Fisioterapia, Estética facial) ----------
create table if not exists categorias (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  nome        text not null,
  ordem       int  default 0,
  criado_em   timestamptz default now()
);

-- ---------- 2. Serviços ----------
-- Cada serviço tem um preço por modalidade. Preço vazio = "a definir".
create table if not exists servicos (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  categoria_id     uuid references categorias(id) on delete set null,
  nome             text not null,
  descricao        text,
  duracao_min      int  default 60,                 -- duração em minutos
  modalidades      text[] default array['domicilio'], -- clinica, domicilio, online
  preco_clinica    numeric(10,2),
  preco_domicilio  numeric(10,2),
  preco_online     numeric(10,2),
  ativo            boolean default true,            -- nada se apaga: só desativa
  criado_em        timestamptz default now()
);

create index if not exists servicos_clinica_idx on servicos (clinica_id);
create index if not exists categorias_clinica_idx on categorias (clinica_id);

-- ---------- 3. Permissões e RLS ----------
grant select, insert, update, delete on categorias, servicos to authenticated;
alter table categorias enable row level security;
alter table servicos   enable row level security;

-- Todos da clínica veem; só dono e administrador cadastram e alteram.
drop policy if exists "categorias: ver" on categorias;
create policy "categorias: ver" on categorias for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "categorias: editar" on categorias;
create policy "categorias: editar" on categorias for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "servicos: ver" on servicos;
create policy "servicos: ver" on servicos for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "servicos: editar" on servicos;
create policy "servicos: editar" on servicos for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

-- ---------- 4. Serviços iniciais da clínica piloto (sem preço: ela define no app) ----------
-- Só insere se a clínica ainda não tiver categorias.
do $$
declare
  c uuid;  cat_fisio uuid;  cat_corpo uuid;  cat_facial uuid;
begin
  select id into c from clinicas where apelido = 'patricia-castro';
  if c is null or exists (select 1 from categorias where clinica_id = c) then return; end if;

  insert into categorias (clinica_id, nome, ordem) values (c, 'Fisioterapia', 1) returning id into cat_fisio;
  insert into categorias (clinica_id, nome, ordem) values (c, 'Estética corporal e bem-estar', 2) returning id into cat_corpo;
  insert into categorias (clinica_id, nome, ordem) values (c, 'Estética facial', 3) returning id into cat_facial;

  insert into servicos (clinica_id, categoria_id, nome, duracao_min) values
    (c, cat_fisio,  'Fisioterapia traumato-ortopédica', 60),
    (c, cat_fisio,  'Fisioterapia respiratória', 60),
    (c, cat_fisio,  'Acompanhamento pós-operatório', 60),
    (c, cat_fisio,  'Liberação miofascial', 60),
    (c, cat_fisio,  'Kinesio taping', 30),
    (c, cat_corpo,  'Massagem relaxante', 60),
    (c, cat_corpo,  'Massagem redutora', 60),
    (c, cat_corpo,  'Drenagem linfática', 60),
    (c, cat_corpo,  'Ciclotermia', 45),
    (c, cat_facial, 'Limpeza de pele', 90),
    (c, cat_facial, 'Drenagem facial', 45),
    (c, cat_facial, 'Toxina botulínica', 45);
end $$;

-- Confere
select cat.nome as categoria, s.nome as servico, s.duracao_min
  from servicos s left join categorias cat on cat.id = s.categoria_id
 order by cat.ordem, s.nome;

-- ################ pacientes.sql ################
-- =====================================================================
-- pacientes.sql — Parte 3: cadastro de pacientes
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- Dados de saúde (anamnese, evolução) NÃO ficam aqui: vão na ficha clínica.
-- =====================================================================

create table if not exists pacientes (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  nome             text not null,
  telefone         text,                 -- WhatsApp do paciente
  email            text,
  data_nascimento  date,
  cpf              text,                 -- opcional, usado em recibos
  sexo             text,
  -- Endereço (essencial no atendimento a domicílio)
  cep              text,
  rua              text,
  numero           text,
  complemento      text,
  bairro           text,
  cidade           text,
  referencia       text,                 -- ponto de referência, portão, andar...
  -- Outros
  origem           text,                 -- como conheceu a clínica
  observacoes      text,                 -- recados práticos (não clínicos)
  ativo            boolean default true, -- nada se apaga: só desativa
  criado_por       uuid default auth.uid(),
  criado_em        timestamptz default now(),
  atualizado_em    timestamptz default now()
);

create index if not exists pacientes_clinica_idx on pacientes (clinica_id);

-- Atualiza a data de alteração sozinho
create or replace function marcar_atualizacao() returns trigger
language plpgsql as $$
begin new.atualizado_em = now(); return new; end $$;

drop trigger if exists pacientes_atualizado on pacientes;
create trigger pacientes_atualizado before update on pacientes
  for each row execute function marcar_atualizacao();

-- ---------- Permissões e RLS ----------
-- Toda a equipe da clínica cadastra e consulta pacientes (inclusive a recepção).
-- Ninguém apaga pelo app: só desativa.
grant select, insert, update on pacientes to authenticated;
alter table pacientes enable row level security;

drop policy if exists "pacientes: ver" on pacientes;
create policy "pacientes: ver" on pacientes for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "pacientes: cadastrar" on pacientes;
create policy "pacientes: cadastrar" on pacientes for insert
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "pacientes: alterar" on pacientes;
create policy "pacientes: alterar" on pacientes for update
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

-- Confere (deve mostrar 0 no começo)
select count(*) as pacientes_cadastrados from pacientes;

-- ################ agenda.sql ################
-- =====================================================================
-- agenda.sql — Parte 4: horários, agendamentos e bloqueios
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- ---------- 1. Horário de funcionamento (fica na clínica) ----------
-- horarios: {"1":["08:00","17:00"], "2":["12:00","21:00"], ...}
-- 0 = domingo ... 6 = sábado. Dia que não aparece = fechado.
alter table clinicas add column if not exists horarios jsonb
  default '{"1":["08:00","18:00"],"2":["08:00","18:00"],"3":["08:00","18:00"],"4":["08:00","18:00"],"5":["08:00","18:00"]}';
alter table clinicas add column if not exists intervalo_min int default 0;  -- folga entre atendimentos (deslocamento)

-- Clínica piloto: horários da Patrícia e 30 min de deslocamento entre atendimentos
update clinicas set
  horarios = '{"1":["08:00","17:00"],"2":["12:00","21:00"],"3":["08:00","17:00"],"4":["12:00","21:00"],"5":["12:00","21:00"],"6":["08:00","18:00"]}',
  intervalo_min = 30
where apelido = 'patricia-castro' and intervalo_min = 0;

-- ---------- 2. Agendamentos ----------
create table if not exists agendamentos (
  id            uuid primary key default gen_random_uuid(),
  clinica_id    uuid not null references clinicas(id) on delete cascade,
  paciente_id   uuid not null references pacientes(id),
  servico_id    uuid references servicos(id),
  data          date not null,
  hora          time not null,
  duracao_min   int  not null default 60,
  modalidade    text default 'domicilio',      -- clinica, domicilio, online
  preco         numeric(10,2),                 -- preço combinado neste atendimento
  status        text not null default 'agendado'
                check (status in ('agendado','confirmado','atendido','faltou','cancelado')),
  observacoes   text,
  criado_por    uuid default auth.uid(),
  criado_em     timestamptz default now(),
  atualizado_em timestamptz default now()
);
create index if not exists agendamentos_clinica_data_idx on agendamentos (clinica_id, data);
create index if not exists agendamentos_paciente_idx on agendamentos (paciente_id);

drop trigger if exists agendamentos_atualizado on agendamentos;
create trigger agendamentos_atualizado before update on agendamentos
  for each row execute function marcar_atualizacao();

-- ---------- 3. Bloqueios (folga, feriado, compromisso) ----------
create table if not exists bloqueios (
  id           uuid primary key default gen_random_uuid(),
  clinica_id   uuid not null references clinicas(id) on delete cascade,
  data         date not null,
  hora_inicio  time,            -- vazio = dia inteiro
  hora_fim     time,
  motivo       text,
  criado_em    timestamptz default now()
);
create index if not exists bloqueios_clinica_data_idx on bloqueios (clinica_id, data);

-- ---------- 4. Permissões e RLS ----------
-- Toda a equipe agenda. Agendamento não se apaga: cancela. Bloqueio pode ser apagado.
grant select, insert, update on agendamentos to authenticated;
grant select, insert, update, delete on bloqueios to authenticated;
alter table agendamentos enable row level security;
alter table bloqueios    enable row level security;

drop policy if exists "agendamentos: ver" on agendamentos;
create policy "agendamentos: ver" on agendamentos for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "agendamentos: criar" on agendamentos;
create policy "agendamentos: criar" on agendamentos for insert
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "agendamentos: alterar" on agendamentos;
create policy "agendamentos: alterar" on agendamentos for update
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

drop policy if exists "bloqueios: equipe" on bloqueios;
create policy "bloqueios: equipe" on bloqueios for all
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema')
  with check (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');

-- Confere
select nome, horarios, intervalo_min from clinicas;

-- ################ ficha.sql ################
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

-- ################ financeiro.sql ################
-- =====================================================================
-- financeiro.sql — Parte 6: recebimentos e recibos
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- ---------- 1. Dados que aparecem no recibo (ficam na clínica) ----------
alter table clinicas add column if not exists documento   text;  -- CPF ou CNPJ de quem recebe
alter table clinicas add column if not exists cidade      text;  -- "Fortaleza, 17 de dezembro de 2026"
alter table clinicas add column if not exists responsavel text;  -- nome que assina o recibo

update clinicas set cidade = 'Fortaleza', responsavel = 'Patrícia E. P. Castro da Silveira'
 where apelido = 'patricia-castro' and responsavel is null;

-- ---------- 2. Recebimentos ----------
create table if not exists pagamentos (
  id               uuid primary key default gen_random_uuid(),
  clinica_id       uuid not null references clinicas(id) on delete cascade,
  paciente_id      uuid references pacientes(id),
  agendamento_id   uuid references agendamentos(id),
  descricao        text not null,
  valor            numeric(10,2) not null check (valor >= 0),
  forma            text,                 -- Pix, Cartão de crédito, Dinheiro...
  parcelas         int default 1,
  status           text not null default 'pago' check (status in ('pago','pendente','cancelado')),
  vencimento       date not null default current_date,  -- quando deve ser pago
  data_pagamento   date,                                 -- quando foi pago
  observacoes      text,
  criado_por       uuid default auth.uid(),
  criado_em        timestamptz default now(),
  atualizado_em    timestamptz default now()
);
create index if not exists pagamentos_clinica_venc_idx on pagamentos (clinica_id, vencimento);
create index if not exists pagamentos_agendamento_idx on pagamentos (agendamento_id);

drop trigger if exists pagamentos_atualizado on pagamentos;
create trigger pagamentos_atualizado before update on pagamentos
  for each row execute function marcar_atualizacao();

-- ---------- 3. Quem vê o financeiro: dono, recepção e administrador ----------
create or replace function pode_ver_financeiro() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select perfil in ('dono','recepcao','admin_sistema') from usuarios where id = auth.uid()), false)
$$;
grant execute on function pode_ver_financeiro() to authenticated;

-- Nada se apaga: recebimento errado é cancelado.
grant select, insert, update on pagamentos to authenticated;
alter table pagamentos enable row level security;

drop policy if exists "pagamentos: ver" on pagamentos;
create policy "pagamentos: ver" on pagamentos for select
  using ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());
drop policy if exists "pagamentos: criar" on pagamentos;
create policy "pagamentos: criar" on pagamentos for insert
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());
drop policy if exists "pagamentos: alterar" on pagamentos;
create policy "pagamentos: alterar" on pagamentos for update
  using ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro())
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());

-- Confere
select nome, cidade, responsavel from clinicas;

-- ################ pacotes.sql ################
-- =====================================================================
-- pacotes.sql — Parte 7: pacotes e sessões
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Como a sessão é descontada: o agendamento ligado a um pacote conta como
-- sessão usada quando vira "atendido" (e "faltou", se a clínica escolher).
-- =====================================================================

-- Falta conta como sessão usada? (cada clínica decide nas Configurações)
alter table clinicas add column if not exists falta_desconta boolean default false;

-- ---------- 1. Catálogo: pacotes que a clínica vende ----------
create table if not exists pacotes (
  id             uuid primary key default gen_random_uuid(),
  clinica_id     uuid not null references clinicas(id) on delete cascade,
  nome           text not null,                       -- ex.: Pacote 10 sessões de drenagem
  servico_id     uuid references servicos(id),        -- vazio = vale para qualquer serviço
  sessoes        int  not null check (sessoes > 0),
  preco          numeric(10,2),
  validade_dias  int,                                 -- vazio = sem validade
  ativo          boolean default true,
  criado_em      timestamptz default now()
);

-- ---------- 2. Pacotes vendidos para cada paciente ----------
create table if not exists pacotes_paciente (
  id             uuid primary key default gen_random_uuid(),
  clinica_id     uuid not null references clinicas(id) on delete cascade,
  paciente_id    uuid not null references pacientes(id),
  pacote_id      uuid references pacotes(id) on delete set null,
  nome           text not null,                       -- cópia do nome no dia da venda
  servico_id     uuid references servicos(id),
  sessoes_total  int  not null check (sessoes_total > 0),
  preco          numeric(10,2),
  data_compra    date not null default current_date,
  validade       date,
  pagamento_id   uuid references pagamentos(id),
  cancelado      boolean default false,
  observacoes    text,
  criado_por     uuid default auth.uid(),
  criado_em      timestamptz default now()
);
create index if not exists pacotes_paciente_idx on pacotes_paciente (clinica_id, paciente_id);

-- ---------- 3. Agendamento usa sessão de um pacote ----------
alter table agendamentos add column if not exists pacote_paciente_id uuid references pacotes_paciente(id);
create index if not exists agendamentos_pacote_idx on agendamentos (pacote_paciente_id);

-- ---------- 4. Permissões e RLS ----------
-- Toda a equipe consulta; dono e recepção vendem; só o dono mexe no catálogo.
grant select, insert, update on pacotes, pacotes_paciente to authenticated;
alter table pacotes          enable row level security;
alter table pacotes_paciente enable row level security;

drop policy if exists "pacotes: ver" on pacotes;
create policy "pacotes: ver" on pacotes for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "pacotes: editar" on pacotes;
create policy "pacotes: editar" on pacotes for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

drop policy if exists "pacotes_paciente: ver" on pacotes_paciente;
create policy "pacotes_paciente: ver" on pacotes_paciente for select
  using (clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema');
drop policy if exists "pacotes_paciente: vender" on pacotes_paciente;
create policy "pacotes_paciente: vender" on pacotes_paciente for insert
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());
drop policy if exists "pacotes_paciente: alterar" on pacotes_paciente;
create policy "pacotes_paciente: alterar" on pacotes_paciente for update
  using ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro())
  with check ((clinica_id = minha_clinica() or meu_perfil() = 'admin_sistema') and pode_ver_financeiro());

-- Confere
select count(*) as pacotes_no_catalogo from pacotes;

-- ################ online.sql ################
-- =====================================================================
-- online.sql — Parte 8: agendamento online pelo paciente
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Segurança: a página pública NÃO acessa as tabelas. Ela só chama 3 funções
-- que devolvem o mínimo necessário (marca, serviços e horários livres) e
-- gravam um PEDIDO, que a clínica confirma na agenda.
-- =====================================================================

-- ---------- 1. Opções da clínica ----------
alter table clinicas add column if not exists online_ativo          boolean default false;
alter table clinicas add column if not exists online_mostrar_preco  boolean default false; -- COFFITO: cuidado com preço em divulgação
alter table clinicas add column if not exists online_antecedencia_h int default 2;         -- horas mínimas antes do horário
alter table clinicas add column if not exists online_dias           int default 30;        -- até quantos dias à frente

-- ---------- 2. Novo status "solicitado" (pedido online) ----------
alter table agendamentos drop constraint if exists agendamentos_status_check;
alter table agendamentos add constraint agendamentos_status_check
  check (status in ('solicitado','agendado','confirmado','atendido','faltou','cancelado'));
alter table agendamentos add column if not exists origem text default 'clinica';  -- clinica ou online

-- ---------- 3. Dados públicos da clínica (marca e serviços) ----------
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

-- ---------- 4. Horários livres de um dia para um serviço ----------
-- Considera: horário de atendimento, folga de deslocamento, atendimentos,
-- pedidos pendentes, bloqueios e a antecedência mínima. Passo de 30 min.
create or replace function horarios_livres(p_apelido text, p_data date, p_servico uuid) returns setof text
language plpgsql stable security definer set search_path = public as $$
declare
  c clinicas; dur int; faixa jsonb; ini int; fim int; t int;
  agora timestamp := now() at time zone 'America/Fortaleza';
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return; end if;
  select duracao_min into dur from servicos where id = p_servico and clinica_id = c.id and ativo;
  if not found then return; end if;
  if p_data < agora::date or p_data > agora::date + c.online_dias then return; end if;

  faixa := c.horarios -> extract(dow from p_data)::int::text;
  if faixa is null then return; end if;
  if exists (select 1 from bloqueios b where b.clinica_id = c.id and b.data = p_data and b.hora_inicio is null) then return; end if;

  ini := (extract(epoch from (faixa->>0)::time) / 60)::int;
  fim := (extract(epoch from (faixa->>1)::time) / 60)::int;
  t := ini;
  while t + dur <= fim loop
    if p_data + make_interval(mins => t) >= agora + make_interval(hours => c.online_antecedencia_h)
       and not exists (
         select 1 from agendamentos a
          where a.clinica_id = c.id and a.data = p_data and a.status not in ('cancelado','faltou')
            and t < (extract(epoch from a.hora) / 60)::int + a.duracao_min + c.intervalo_min
            and (extract(epoch from a.hora) / 60)::int < t + dur + c.intervalo_min)
       and not exists (
         select 1 from bloqueios b
          where b.clinica_id = c.id and b.data = p_data and b.hora_inicio is not null
            and t < (extract(epoch from b.hora_fim) / 60)::int
            and (extract(epoch from b.hora_inicio) / 60)::int < t + dur)
    then
      return next to_char(make_time(t / 60, t % 60, 0), 'HH24:MI');
    end if;
    t := t + 30;
  end loop;
end $$;

-- ---------- 5. Pedido de agendamento ----------
create or replace function solicitar_agendamento(
  p_apelido text, p_servico uuid, p_data date, p_hora text,
  p_nome text, p_telefone text, p_modalidade text, p_endereco text, p_obs text) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare
  c clinicas; s servicos; tel text; pac uuid; pendentes int; mod text; obs text;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível.'); end if;
  select * into s from servicos where id = p_servico and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Dados mínimos e limites contra abuso
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  if length(tel) not between 10 and 11 then return jsonb_build_object('ok', false, 'erro', 'WhatsApp inválido.'); end if;
  if length(trim(coalesce(p_nome, ''))) < 3 then return jsonb_build_object('ok', false, 'erro', 'Informe seu nome completo.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 or length(p_nome) > 100 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  -- O horário ainda precisa estar livre
  if p_hora not in (select horarios_livres(p_apelido, p_data, p_servico)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.');
  end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;

  -- Paciente: usa o cadastro existente pelo telefone, ou cria um novo
  select id into pac from pacientes
   where clinica_id = c.id and regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel
   order by ativo desc, criado_em limit 1;
  if pac is null then
    insert into pacientes (clinica_id, nome, telefone, origem, criado_por)
    values (c.id, trim(p_nome),
            '(' || substr(tel, 1, 2) || ') ' || case when length(tel) = 11
              then substr(tel, 3, 5) || '-' || substr(tel, 8) else substr(tel, 3, 4) || '-' || substr(tel, 7) end,
            'Agendamento online', null)
    returning id into pac;
  end if;

  -- No máximo 3 pedidos pendentes por pessoa
  select count(*) into pendentes from agendamentos
   where clinica_id = c.id and paciente_id = pac and status = 'solicitado' and data >= current_date;
  if pendentes >= 3 then
    return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação. Fale com a clínica pelo WhatsApp.');
  end if;

  obs := concat_ws(E'\n',
    'Pedido online de ' || trim(p_nome) || '.',
    case when nullif(trim(p_endereco), '') is not null then 'Endereço informado: ' || trim(p_endereco) end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || trim(p_obs) end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por)
  values (c.id, pac, s.id, p_data, p_hora::time, s.duracao_min, mod,
          case mod when 'clinica' then s.preco_clinica when 'online' then s.preco_online else s.preco_domicilio end,
          'solicitado', 'online', obs, null);

  return jsonb_build_object('ok', true);
end $$;

-- A página pública (sem login) só pode chamar estas 3 funções
grant execute on function agenda_publica(text) to anon, authenticated;
grant execute on function horarios_livres(text, date, uuid) to anon, authenticated;
grant execute on function solicitar_agendamento(text, uuid, date, text, text, text, text, text, text) to anon, authenticated;

-- Confere
select nome, apelido, online_ativo from clinicas;

-- ################ termos.sql ################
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

-- ################ contrato.sql ################
-- =====================================================================
-- contrato.sql — Parte 10: contrato de pacote assinado na tela
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- Antecedência para desmarcar sem perder a sessão (aparece no contrato)
alter table clinicas add column if not exists aviso_falta_h int default 24;

-- Novo tipo de termo: contrato
alter table modelos_termo drop constraint if exists modelos_termo_tipo_check;
alter table modelos_termo add constraint modelos_termo_tipo_check check (tipo in ('consentimento','imagem','contrato','outro'));

-- Contrato fica ligado ao pacote e tem a assinatura das duas partes
alter table termos_assinados add column if not exists pacote_paciente_id uuid references pacotes_paciente(id);
alter table termos_assinados add column if not exists assinatura_profissional text;

-- Contrato não é dado clínico: dono, profissional e recepção podem coletar e ver.
drop policy if exists "termos: ver" on termos_assinados;
create policy "termos: ver" on termos_assinados for select
  using (clinica_id = minha_clinica() and (pode_ver_clinico() or (tipo = 'contrato' and pode_ver_financeiro())));
drop policy if exists "termos: assinar" on termos_assinados;
create policy "termos: assinar" on termos_assinados for insert
  with check (clinica_id = minha_clinica() and (pode_ver_clinico() or (tipo = 'contrato' and pode_ver_financeiro())));

-- Modelo base (revisar com advogado/contador antes de usar)
do $$
declare c uuid;
begin
  select id into c from clinicas where apelido = 'patricia-castro';
  if c is null or exists (select 1 from modelos_termo where clinica_id = c and tipo = 'contrato') then return; end if;
  insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values
  (c, 'Contrato de prestação de serviços – Pacote', 'contrato', 4,
'CONTRATANTE: {paciente}, CPF {cpf}, residente em {endereco}.
CONTRATADA: {profissional}, {registro}, CPF/CNPJ {documento}.

1. OBJETO. A CONTRATADA prestará ao(à) CONTRATANTE o pacote "{pacote}", com {sessoes} sessão(ões) de {servico}, realizadas {local}, em dias e horários combinados entre as partes.

2. VALOR E PAGAMENTO. O valor total é de {valor} ({valor_extenso}), pago por {forma_pagamento}.

3. VALIDADE. As sessões devem ser utilizadas até {validade}. Sessões não utilizadas até essa data poderão ser perdidas, salvo acordo entre as partes.

4. REMARCAÇÃO E FALTAS. O(A) CONTRATANTE poderá remarcar uma sessão avisando com pelo menos {aviso_horas} horas de antecedência. {regra_falta} Atrasos poderão reduzir o tempo da sessão para não prejudicar os próximos atendimentos.

5. CANCELAMENTO. O(A) CONTRATANTE pode cancelar este contrato a qualquer momento, mediante aviso. Nesse caso, receberá a devolução do valor proporcional às sessões não realizadas, calculado pelo valor do pacote dividido pelo número de sessões, podendo ser descontada taxa administrativa de até 10% sobre o valor a devolver. A CONTRATADA poderá cancelar o contrato por motivo justificado, devolvendo integralmente o valor das sessões não realizadas.

6. RESULTADOS. A CONTRATADA se compromete a empregar as técnicas adequadas ao caso, conforme avaliação. Os resultados variam de pessoa para pessoa e não há garantia de resultado, conforme o Código de Ética da profissão.

7. INFORMAÇÕES DE SAÚDE. O(A) CONTRATANTE se compromete a informar suas condições de saúde, medicamentos e qualquer alteração durante o tratamento.

8. SIGILO E DADOS. Os dados pessoais e de saúde serão tratados em sigilo, apenas para a prestação do serviço, conforme a Lei Geral de Proteção de Dados (Lei nº 13.709/2018).

9. FORO. Fica eleito o foro da comarca de {cidade} para dirimir questões deste contrato.

Por estarem de acordo, as partes assinam este contrato eletronicamente.

{cidade}, {data}.');
end $$;

select nome, tipo from modelos_termo order by ordem;

-- ################ admin.sql ################
-- =====================================================================
-- admin.sql — Parte 11: painel do administrador e equipe
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Como entra alguém novo na equipe (sem você digitar senha de ninguém):
--  1. A dona (ou você) cria um CONVITE com nome, e-mail e perfil.
--  2. A pessoa abre o link de cadastro e cria a própria senha.
--  3. O banco liga o login novo à clínica do convite, sozinho.
-- =====================================================================

-- ---------- 1. E-mail visível na lista da equipe ----------
alter table usuarios add column if not exists email text;
update usuarios u set email = a.email from auth.users a where a.id = u.id and u.email is null;

-- ---------- 2. Convites ----------
create table if not exists convites (
  id          uuid primary key default gen_random_uuid(),
  clinica_id  uuid not null references clinicas(id) on delete cascade,
  email       text not null,
  nome        text not null,
  perfil      text not null check (perfil in ('dono','profissional','recepcao')),
  criado_por  uuid default auth.uid(),
  criado_em   timestamptz default now(),
  usado_em    timestamptz,
  cancelado   boolean default false
);
create index if not exists convites_email_idx on convites (lower(email));

grant select, insert, update on convites to authenticated;
alter table convites enable row level security;
drop policy if exists "convites: dono e admin" on convites;
create policy "convites: dono e admin" on convites for all
  using ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema')
  with check ((clinica_id = minha_clinica() and meu_perfil() = 'dono') or meu_perfil() = 'admin_sistema');

-- Liga um login ao convite pendente do mesmo e-mail
create or replace function usar_convite(p_id uuid, p_email text) returns boolean
language plpgsql security definer set search_path = public as $$
declare cv convites;
begin
  select * into cv from convites
   where lower(email) = lower(p_email) and usado_em is null and not cancelado
   order by criado_em desc limit 1;
  if not found then return false; end if;
  insert into usuarios (id, clinica_id, nome, perfil, email)
  values (p_id, cv.clinica_id, cv.nome, cv.perfil, lower(p_email))
  on conflict (id) do nothing;
  update convites set usado_em = now() where id = cv.id;
  return true;
end $$;

-- Automático: ao criar um login novo
create or replace function vincular_convite() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform usar_convite(new.id, new.email);
  return new;
end $$;
drop trigger if exists ao_criar_login on auth.users;
create trigger ao_criar_login after insert on auth.users
  for each row execute function vincular_convite();

-- Para quem já tinha login antes do convite: o app chama ao entrar
create or replace function aceitar_convite() returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or exists (select 1 from usuarios where id = auth.uid()) then return false; end if;
  return usar_convite(auth.uid(), (select email from auth.users where id = auth.uid()));
end $$;
revoke execute on function usar_convite(uuid, text) from public, anon, authenticated;
grant execute on function aceitar_convite() to authenticated;

-- ---------- 3. A dona cuida da própria equipe ----------
drop policy if exists "dono gerencia equipe" on usuarios;
create policy "dono gerencia equipe" on usuarios for update
  using (clinica_id = minha_clinica() and meu_perfil() = 'dono' and perfil <> 'admin_sistema')
  with check (clinica_id = minha_clinica() and perfil in ('dono','profissional','recepcao'));
grant update (nome, perfil, ativo) on usuarios to authenticated;

-- ---------- 4. Funções do administrador do sistema ----------
-- Resumo de todas as clínicas
create or replace function resumo_clinicas() returns table (
  id uuid, nome text, apelido text, ativo boolean, online_ativo boolean, modulos jsonb, criado_em timestamptz,
  usuarios bigint, pacientes bigint, agendamentos_30d bigint, ultimo_acesso timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if meu_perfil() is distinct from 'admin_sistema' then return; end if;
  return query
  select c.id, c.nome, c.apelido, c.ativo, c.online_ativo, c.modulos, c.criado_em,
    (select count(*) from usuarios u where u.clinica_id = c.id and u.perfil <> 'admin_sistema'),
    (select count(*) from pacientes p where p.clinica_id = c.id),
    (select count(*) from agendamentos a where a.clinica_id = c.id and a.data >= current_date - 30),
    (select max(au.last_sign_in_at) from usuarios u join auth.users au on au.id = u.id
      where u.clinica_id = c.id and u.perfil <> 'admin_sistema')
  from clinicas c order by c.criado_em;
end $$;

-- O administrador "entra" numa clínica para configurar ou dar suporte
create or replace function entrar_clinica(p_clinica uuid) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if meu_perfil() is distinct from 'admin_sistema' then return false; end if;
  update usuarios set clinica_id = p_clinica where id = auth.uid();
  return true;
end $$;

-- Copia modelos (ficha, termos e, se quiser, serviços) de uma clínica para outra
create or replace function copiar_modelos(p_origem uuid, p_destino uuid, p_servicos boolean) returns text
language plpgsql security definer set search_path = public as $$
declare n_f int; n_t int; n_s int := 0; cat record; nova uuid;
begin
  if meu_perfil() is distinct from 'admin_sistema' then return 'Sem permissão.'; end if;
  insert into modelos_ficha (clinica_id, tipo, nome, campos, ativo, ordem)
    select p_destino, tipo, nome, campos, ativo, ordem from modelos_ficha where clinica_id = p_origem;
  get diagnostics n_f = row_count;
  insert into modelos_termo (clinica_id, nome, tipo, texto, ativo, ordem)
    select p_destino, nome, tipo, texto, ativo, ordem from modelos_termo where clinica_id = p_origem;
  get diagnostics n_t = row_count;
  if p_servicos then
    for cat in select * from categorias where clinica_id = p_origem loop
      insert into categorias (clinica_id, nome, ordem) values (p_destino, cat.nome, cat.ordem) returning id into nova;
      insert into servicos (clinica_id, categoria_id, nome, descricao, duracao_min, modalidades, ativo)
        select p_destino, nova, nome, descricao, duracao_min, modalidades, ativo from servicos
         where clinica_id = p_origem and categoria_id = cat.id;
    end loop;
    select count(*) into n_s from servicos where clinica_id = p_destino;
  end if;
  return format('%s modelos de ficha, %s termos e %s serviços copiados.', n_f, n_t, n_s);
end $$;

grant execute on function resumo_clinicas() to authenticated;
grant execute on function entrar_clinica(uuid) to authenticated;
grant execute on function copiar_modelos(uuid, uuid, boolean) to authenticated;

-- Módulos: todos ligados por padrão (o app trata módulo ausente como ligado)
alter table clinicas alter column modulos set default '{}'::jsonb;

-- Confere
select nome, perfil, email from usuarios;

-- ################ lembretes.sql ################
-- =====================================================================
-- lembretes.sql — Parte 12: central de lembretes por WhatsApp
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
-- =====================================================================

-- Textos das mensagens, editáveis por clínica
-- Marcadores: {nome} {servico} {dia} {hora} {clinica} {endereco}
alter table clinicas add column if not exists mensagens jsonb default '{}'::jsonb;

-- Registro do que já foi enviado (para não mandar duas vezes)
create table if not exists lembretes_enviados (
  id              uuid primary key default gen_random_uuid(),
  clinica_id      uuid not null references clinicas(id) on delete cascade,
  tipo            text not null check (tipo in ('lembrete','aniversario','retorno')),
  paciente_id     uuid references pacientes(id),
  agendamento_id  uuid references agendamentos(id),
  referencia      text,                 -- ex.: ano do aniversário
  enviado_por     uuid default auth.uid(),
  enviado_em      timestamptz default now()
);
create index if not exists lembretes_clinica_idx on lembretes_enviados (clinica_id, tipo, enviado_em desc);

grant select, insert on lembretes_enviados to authenticated;
alter table lembretes_enviados enable row level security;
drop policy if exists "lembretes: equipe ver" on lembretes_enviados;
create policy "lembretes: equipe ver" on lembretes_enviados for select
  using (clinica_id = minha_clinica());
drop policy if exists "lembretes: equipe registra" on lembretes_enviados;
create policy "lembretes: equipe registra" on lembretes_enviados for insert
  with check (clinica_id = minha_clinica());

select count(*) as lembretes_registrados from lembretes_enviados;

-- ################ notafiscal.sql ################
-- =====================================================================
-- notafiscal.sql — Parte 13: estrutura da nota fiscal de serviço (NFS-e)
-- Como usar: SQL Editor > New query > colar TUDO > Run.
-- Pode rodar de novo sem problema.
--
-- Etapa 1 (agora): o app prepara os dados da nota para copiar no emissor
-- (Emissor Nacional ou ISS Fortaleza) e guarda número e link da nota.
-- Etapa 2 (depois, com a contadora): emissão automática por API.
-- =====================================================================

-- Dados fiscais da clínica: emissor, CPBS/inscrição municipal, regime, código do serviço, alíquota...
alter table clinicas add column if not exists fiscal jsonb default '{}'::jsonb;

-- Nota ligada ao recebimento
alter table pagamentos add column if not exists nf_numero text;
alter table pagamentos add column if not exists nf_data   date;
alter table pagamentos add column if not exists nf_link   text;   -- link do PDF/consulta da nota
alter table pagamentos add column if not exists nf_status text check (nf_status in ('emitida','cancelada'));

select count(*) filter (where nf_numero is not null) as notas_registradas from pagamentos;

-- ################ negocio.sql ################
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

-- ################ aceite.sql ################
-- =====================================================================
-- ACEITE DOS TERMOS DE USO E CÓPIA DE SEGURANÇA
-- Guarda qual versão dos termos a dona aceitou, quando e quem aceitou.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
alter table clinicas add column if not exists termos_versao text;
alter table clinicas add column if not exists termos_aceitos_em timestamptz;
alter table clinicas add column if not exists termos_aceitos_por text;

-- Data da última cópia de segurança baixada (o início avisa a dona depois de 7 dias)
alter table clinicas add column if not exists ultima_copia_em timestamptz;

-- A dona registra o aceite da própria empresa (data e nome vêm do banco)
create or replace function aceitar_termos(p_versao text) returns boolean
language plpgsql security definer set search_path = public as $$
declare quem text;
begin
  if meu_perfil() is distinct from 'dono' then return false; end if;
  select coalesce(nome, '') || ' <' || coalesce(email, '') || '>' into quem from usuarios where id = auth.uid();
  update clinicas set termos_versao = p_versao, termos_aceitos_em = now(), termos_aceitos_por = quem
   where id = minha_clinica();
  return true;
end $$;
grant execute on function aceitar_termos(text) to authenticated;

-- Confere
select nome, termos_versao, termos_aceitos_em, termos_aceitos_por from clinicas;

-- ################ loja.sql ################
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

-- ################ pagina.sql ################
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

-- ################ seguranca.sql ################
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

-- ################ acompanhar.sql ################
-- =====================================================================
-- ACOMPANHAR PACOTE: o paciente vê pelo link quantas sessões fez,
-- quantas estão agendadas e quantas faltam. O link usa o código do
-- pacote (longo e impossível de adivinhar). Não mostra nada clínico.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
alter table pacotes_paciente add column if not exists sessoes_anteriores int not null default 0;

create or replace function pacote_publico(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; pac pacientes; usadas int; agendadas int;
begin
  select * into v from pacotes_paciente where id = p_id;
  if not found then return null; end if;
  select * into c from clinicas where id = v.clinica_id and ativo;
  if not found then return null; end if;
  select * into pac from pacientes where id = v.paciente_id;
  select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou')),
         count(*) filter (where a.status in ('agendado', 'confirmado', 'solicitado'))
    into usadas, agendadas from agendamentos a where a.pacote_paciente_id = v.id;
  usadas := usadas + coalesce(v.sessoes_anteriores, 0);
  return jsonb_build_object('servico_id', v.servico_id,
    'nome', v.nome, 'sessoes_total', v.sessoes_total, 'usadas', usadas, 'agendadas', agendadas,
    'restantes', greatest(v.sessoes_total - usadas, 0), 'validade', v.validade, 'data_compra', v.data_compra,
    'cancelado', v.cancelado, 'paciente', split_part(coalesce(pac.nome, ''), ' ', 1),
    'sessoes', (select coalesce(jsonb_agg(jsonb_build_object('data', a.data, 'hora', to_char(a.hora, 'HH24:MI'), 'status', a.status)
                  order by a.data, a.hora), '[]'::jsonb)
                from agendamentos a where a.pacote_paciente_id = v.id and a.status <> 'cancelado'),
    'clinica', jsonb_build_object('nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp,
      'instagram', c.instagram, 'apelido', c.apelido, 'online_ativo', c.online_ativo, 'tipo', c.tipo, 'vocabulario', c.vocabulario,
      'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara, 'cor_fundo', c.cor_fundo,
      'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
      'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto));
end $$;
grant execute on function pacote_publico(uuid) to anon, authenticated;

-- Agendar uma sessão do pacote pelo link do pacote (sem pagar de novo).
-- O paciente e o serviço vêm do próprio pacote; o horário precisa estar livre
-- e o pacote precisa ter sessão sobrando.
create or replace function agendar_sessao_pacote(p_pacote uuid, p_servico uuid, p_data date, p_hora text,
  p_modalidade text, p_endereco text, p_obs text) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; s servicos; usadas int; agendadas int; pendentes int; mod text; obs text;
begin
  select * into v from pacotes_paciente where id = p_pacote for update;
  if not found or v.cancelado then return jsonb_build_object('ok', false, 'erro', 'Pacote não encontrado.'); end if;
  select * into c from clinicas where id = v.clinica_id and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível. Fale pelo WhatsApp.'); end if;
  if v.validade is not null and v.validade < current_date then
    return jsonb_build_object('ok', false, 'erro', 'Este pacote venceu. Fale pelo WhatsApp para renovar.'); end if;
  if p_data is null or (v.validade is not null and p_data > v.validade) then
    return jsonb_build_object('ok', false, 'erro', 'Escolha uma data dentro da validade do pacote.'); end if;

  -- Serviço: o do pacote; se o pacote vale para qualquer serviço, o escolhido
  select * into s from servicos where id = coalesce(v.servico_id, p_servico) and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Sessões sobrando (feitas + agendadas + pedidos pendentes)
  select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou')),
         count(*) filter (where a.status in ('agendado', 'confirmado', 'solicitado'))
    into usadas, agendadas from agendamentos a where a.pacote_paciente_id = v.id;
  usadas := usadas + coalesce(v.sessoes_anteriores, 0);
  if usadas + agendadas >= v.sessoes_total then
    return jsonb_build_object('ok', false, 'erro', 'Todas as sessões deste pacote já estão feitas ou agendadas.'); end if;
  select count(*) into pendentes from agendamentos where pacote_paciente_id = v.id and status = 'solicitado';
  if pendentes >= 2 then return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  if p_hora not in (select horarios_livres(c.apelido, p_data, s.id)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.'); end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;
  obs := concat_ws(E'\n', 'Sessão do pacote "' || v.nome || '" pedida pelo link do pacote.',
    case when nullif(trim(p_endereco), '') is not null then 'Endereço informado: ' || regexp_replace(trim(p_endereco), '[<>]', '', 'g') end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || regexp_replace(trim(p_obs), '[<>]', '', 'g') end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, pacote_paciente_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por)
  values (c.id, v.paciente_id, s.id, v.id, p_data, p_hora::time, s.duracao_min, mod, null, 'solicitado', 'online', obs, null);
  return jsonb_build_object('ok', true);
end $$;
grant execute on function agendar_sessao_pacote(uuid, uuid, date, text, text, text, text) to anon, authenticated;

-- ################ pacote_online.sql ################
-- =====================================================================
-- PACOTE PEDIDO PELO SITE: o agendamento guarda que o cliente quer fechar
-- um pacote (5, 10 sessões...). Na Agenda aparece o botão para vender o
-- pacote e essa sessão já entra nele. Pode rodar quantas vezes quiser.
-- =====================================================================
alter table agendamentos add column if not exists pacote_sessoes int;

drop function if exists solicitar_agendamento(text, uuid, date, text, text, text, text, text, text);
drop function if exists solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int);
create or replace function solicitar_agendamento(
  p_apelido text, p_servico uuid, p_data date, p_hora text,
  p_nome text, p_telefone text, p_modalidade text, p_endereco text, p_obs text, p_pacote_sessoes int default null,
  p_cep text default null, p_rua text default null, p_numero text default null, p_bairro text default null,
  p_complemento text default null, p_referencia text default null, p_cidade text default null) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare
  c clinicas; s servicos; tel text; pac uuid; pendentes int; mod text; obs text;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível.'); end if;
  select * into s from servicos where id = p_servico and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Dados mínimos e limites contra abuso
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  if length(tel) not between 10 and 11 then return jsonb_build_object('ok', false, 'erro', 'WhatsApp inválido.'); end if;
  if length(trim(coalesce(p_nome, ''))) < 3 then return jsonb_build_object('ok', false, 'erro', 'Informe seu nome completo.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 or length(p_nome) > 100 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  -- O horário ainda precisa estar livre
  if p_hora not in (select horarios_livres(p_apelido, p_data, p_servico)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.');
  end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;

  -- Paciente: usa o cadastro existente pelo telefone, ou cria um novo
  select id into pac from pacientes
   where clinica_id = c.id and regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel
   order by ativo desc, criado_em limit 1;
  if pac is null then
    insert into pacientes (clinica_id, nome, telefone, origem, criado_por)
    values (c.id, trim(p_nome),
            '(' || substr(tel, 1, 2) || ') ' || case when length(tel) = 11
              then substr(tel, 3, 5) || '-' || substr(tel, 8) else substr(tel, 3, 4) || '-' || substr(tel, 7) end,
            'Agendamento online', null)
    returning id into pac;
  end if;

  -- Endereço informado pelo CEP: completa o cadastro do paciente (só o que estiver vazio)
  if coalesce(p_rua, '') <> '' then
    update pacientes set
      cep = coalesce(nullif(cep, ''), left(regexp_replace(p_cep, '[^0-9-]', '', 'g'), 9)),
      rua = coalesce(nullif(rua, ''), left(regexp_replace(p_rua, '[<>]', '', 'g'), 120)),
      numero = coalesce(nullif(numero, ''), left(regexp_replace(p_numero, '[<>]', '', 'g'), 20)),
      bairro = coalesce(nullif(bairro, ''), left(regexp_replace(p_bairro, '[<>]', '', 'g'), 80)),
      complemento = coalesce(nullif(complemento, ''), left(regexp_replace(p_complemento, '[<>]', '', 'g'), 80)),
      referencia = coalesce(nullif(referencia, ''), left(regexp_replace(p_referencia, '[<>]', '', 'g'), 150)),
      cidade = coalesce(nullif(cidade, ''), left(regexp_replace(p_cidade, '[<>]', '', 'g'), 60))
    where id = pac;
  end if;

  -- No máximo 3 pedidos pendentes por pessoa
  select count(*) into pendentes from agendamentos
   where clinica_id = c.id and paciente_id = pac and status = 'solicitado' and data >= current_date;
  if pendentes >= 3 then
    return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação. Fale com a clínica pelo WhatsApp.');
  end if;

  obs := concat_ws(E'\n',
    'Pedido online de ' || trim(p_nome) || '.',
    case when nullif(trim(p_endereco), '') is not null then 'Endereço informado: ' || trim(p_endereco) end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || trim(p_obs) end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por, pacote_sessoes)
  values (c.id, pac, s.id, p_data, p_hora::time, s.duracao_min, mod,
          case mod when 'clinica' then s.preco_clinica when 'online' then s.preco_online else s.preco_domicilio end,
          'solicitado', 'online', obs, null,
          case when p_pacote_sessoes between 2 and 50 then p_pacote_sessoes end);

  return jsonb_build_object('ok', true);
end $$;
grant execute on function solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int, text, text, text, text, text, text, text) to anon, authenticated;
-- =====================================================================
-- exclusoes.sql — excluir agendamento cancelado, paciente e pacote
-- Como usar: SQL Editor > New query > colar TUDO > Run. Pode rodar de novo.
-- =====================================================================

-- ---------- Agendamento cancelado ----------
create or replace function excluir_agendamento(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare v_clinica uuid := minha_clinica(); v_status text;
begin
  if coalesce(meu_perfil(), '') not in ('dono','profissional','recepcao') then
    raise exception 'Sem permissão para excluir agendamentos.';
  end if;
  select status into v_status from agendamentos where id = p_id and clinica_id = v_clinica;
  if not found then raise exception 'Agendamento não encontrado.'; end if;
  if v_status <> 'cancelado' then raise exception 'Só dá para excluir agendamentos cancelados.'; end if;
  update registros set agendamento_id = null where agendamento_id = p_id and clinica_id = v_clinica;
  update pagamentos set agendamento_id = null where agendamento_id = p_id and clinica_id = v_clinica;
  delete from lembretes_enviados where agendamento_id = p_id and clinica_id = v_clinica;
  delete from agendamentos where id = p_id and clinica_id = v_clinica;
end $$;

-- Apaga todos os cancelados de uma vez; devolve quantos
create or replace function excluir_agendamentos_cancelados() returns int
language plpgsql security definer set search_path = public as $$
declare v_clinica uuid := minha_clinica(); ids uuid[]; n int;
begin
  if coalesce(meu_perfil(), '') not in ('dono','profissional','recepcao') then
    raise exception 'Sem permissão para excluir agendamentos.';
  end if;
  select coalesce(array_agg(id), '{}') into ids from agendamentos where clinica_id = v_clinica and status = 'cancelado';
  n := coalesce(array_length(ids, 1), 0);
  if n = 0 then return 0; end if;
  update registros set agendamento_id = null where agendamento_id = any(ids) and clinica_id = v_clinica;
  update pagamentos set agendamento_id = null where agendamento_id = any(ids) and clinica_id = v_clinica;
  delete from lembretes_enviados where agendamento_id = any(ids) and clinica_id = v_clinica;
  delete from agendamentos where id = any(ids) and clinica_id = v_clinica;
  return n;
end $$;

-- ---------- Paciente (só a dona) ----------
-- Apaga tudo do paciente. Devolve os caminhos das fotos para o app remover do armazenamento.
create or replace function excluir_paciente(p_id uuid) returns text[]
language plpgsql security definer set search_path = public as $$
declare v_clinica uuid := minha_clinica(); caminhos text[];
begin
  if coalesce(meu_perfil(), '') <> 'dono' then raise exception 'Só a dona da empresa pode excluir pacientes.'; end if;
  if not exists (select 1 from pacientes where id = p_id and clinica_id = v_clinica) then
    raise exception 'Paciente não encontrado.';
  end if;
  select coalesce(array_agg(caminho), '{}') into caminhos from fotos
    where clinica_id = v_clinica and (paciente_id = p_id or registro_id in (select id from registros where paciente_id = p_id and clinica_id = v_clinica));
  delete from lembretes_enviados where paciente_id = p_id and clinica_id = v_clinica;
  update pedidos set paciente_id = null where paciente_id = p_id and clinica_id = v_clinica;
  update pacotes_paciente set pagamento_id = null where paciente_id = p_id and clinica_id = v_clinica;
  delete from pagamentos where paciente_id = p_id and clinica_id = v_clinica;
  delete from fotos where clinica_id = v_clinica and (paciente_id = p_id or registro_id in (select id from registros where paciente_id = p_id and clinica_id = v_clinica));
  update registros set corrige_id = null where paciente_id = p_id and clinica_id = v_clinica and corrige_id is not null;
  delete from registros where paciente_id = p_id and clinica_id = v_clinica;
  delete from agendamentos where paciente_id = p_id and clinica_id = v_clinica;
  delete from termos_assinados where paciente_id = p_id and clinica_id = v_clinica;
  delete from pacotes_paciente where paciente_id = p_id and clinica_id = v_clinica;
  delete from pacientes where id = p_id and clinica_id = v_clinica;
  insert into auditoria (clinica_id, acao, paciente_id) values (v_clinica, 'excluir_paciente', p_id);
  return caminhos;
end $$;

-- A dona pode apagar as fotos do armazenamento (pasta da própria empresa)
drop policy if exists "fotos arquivo: apagar" on storage.objects;
create policy "fotos arquivo: apagar" on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = minha_clinica()::text and meu_perfil() = 'dono');

-- ---------- Pacote vendido: apaga junto a cobrança do financeiro ----------
create or replace function excluir_pacote_paciente(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_clinica uuid := minha_clinica(); v_pac pacotes_paciente; v_pg pagamentos; n_atendidas int;
begin
  if coalesce(meu_perfil(), '') not in ('dono','recepcao') then raise exception 'Sem permissão para excluir pacotes.'; end if;
  select * into v_pac from pacotes_paciente where id = p_id and clinica_id = v_clinica;
  if not found then raise exception 'Pacote não encontrado.'; end if;
  select count(*) into n_atendidas from agendamentos where pacote_paciente_id = p_id and status = 'atendido';
  if n_atendidas > 0 then
    raise exception 'Este pacote já tem % sessão(ões) atendida(s). Use "Cancelar pacote" para manter o histórico.', n_atendidas;
  end if;
  if v_pac.pagamento_id is not null then
    select * into v_pg from pagamentos where id = v_pac.pagamento_id and clinica_id = v_clinica;
  end if;
  update agendamentos set pacote_paciente_id = null where pacote_paciente_id = p_id and clinica_id = v_clinica;
  update termos_assinados set pacote_paciente_id = null where pacote_paciente_id = p_id and clinica_id = v_clinica;
  update pacotes_paciente set pagamento_id = null where id = p_id;
  delete from pacotes_paciente where id = p_id and clinica_id = v_clinica;
  if v_pg.id is not null then delete from pagamentos where id = v_pg.id and clinica_id = v_clinica; end if;
  return jsonb_build_object('cobranca_removida', v_pg.id is not null, 'estava_paga', coalesce(v_pg.status = 'pago', false));
end $$;

revoke all on function excluir_agendamento(uuid), excluir_agendamentos_cancelados(), excluir_paciente(uuid), excluir_pacote_paciente(uuid) from public, anon;
grant execute on function excluir_agendamento(uuid), excluir_agendamentos_cancelados(), excluir_paciente(uuid), excluir_pacote_paciente(uuid) to authenticated;

-- ===== documentos_kit.sql =====
-- =====================================================================
-- documentos_kit.sql — documentação da Patrícia (Kit de Documentos do Atendimento)
-- Fichas de avaliação, evolução, TCLE, toxina, imagem e contrato.
-- Como usar: SQL Editor > New query > colar TUDO > Run. Pode rodar de novo
-- (volta estes modelos para a versão do kit). Fichas já preenchidas não mudam.
-- =====================================================================

do $kit$
declare c uuid;
begin
  select id into c from clinicas where apelido = 'patricia-castro';
  if c is null then raise notice 'Clínica patricia-castro não encontrada: nada a fazer.'; return; end if;

  -- Modelos antigos de exemplo ficam guardados, só saem da lista (dá para reativar)
  update modelos_ficha set ativo = false
   where clinica_id = c and nome in ('Anamnese – Fisioterapia','Anamnese – Estética','Avaliação – Traumato-ortopédica',
     'Avaliação – Corporal','Avaliação – Facial','Plano de tratamento','Evolução da sessão');


  if exists (select 1 from modelos_ficha where clinica_id = c and nome = 'Ficha de Avaliação Fisioterapêutica') then
    update modelos_ficha set tipo = 'avaliacao', ordem = 1, ativo = true, campos = $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "encaminhado_por", "rotulo": "Encaminhado por", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "fatores_de_alerta_para_a_saude", "rotulo": "Fatores de alerta para a saúde", "tipo": "titulo"}, {"id": "possui_alguma_destas_condicoes", "rotulo": "Possui alguma destas condições?", "tipo": "multipla", "opcoes": ["Gestante", "Histórico de câncer", "Febre sem motivo", "Perda de peso sem motivo", "Cirurgia recente", "Trauma recente", "Queda recente", "Problemas neurológicos", "Problemas de coagulação", "Marca-passo", "Trombose (atual ou anterior)", "Nenhuma"]}, {"id": "se_gestante_quantas_semanas", "rotulo": "Se gestante: quantas semanas", "tipo": "texto"}, {"id": "anamnese_historia_clinica", "rotulo": "Anamnese (história clínica)", "tipo": "titulo"}, {"id": "queixa_principal", "rotulo": "Queixa principal", "tipo": "texto_longo"}, {"id": "quando_e_como_o_problema_comec", "rotulo": "Quando e como o problema começou?", "tipo": "texto_longo"}, {"id": "como_evoluiu_ate_hoje", "rotulo": "Como evoluiu até hoje?", "tipo": "texto_longo"}, {"id": "tem_dificuldade_em_alguma_ativ", "rotulo": "Tem dificuldade em alguma atividade ou tarefa do dia a dia?", "tipo": "texto_longo"}, {"id": "precisou_restringir_trabalho_l", "rotulo": "Precisou restringir trabalho, lazer ou outras atividades?", "tipo": "texto_longo"}, {"id": "tratamentos_ja_realizados_para", "rotulo": "Tratamentos já realizados para esse problema e resultados", "tipo": "texto_longo"}, {"id": "doencas_atuais_e_anteriores_hi", "rotulo": "Doenças atuais e anteriores (hipertensão, diabetes, cardiopatias, etc.)", "tipo": "texto_longo"}, {"id": "cirurgias_e_internacoes_quais_", "rotulo": "Cirurgias e internações (quais e quando)", "tipo": "texto_longo"}, {"id": "antecedentes_familiares", "rotulo": "Antecedentes familiares", "tipo": "texto_longo"}, {"id": "medicamentos_em_uso_nome_dose_", "rotulo": "Medicamentos em uso (nome, dose e horários)", "tipo": "texto_longo"}, {"id": "alergias", "rotulo": "Alergias", "tipo": "texto"}, {"id": "habitos", "rotulo": "Hábitos", "tipo": "multipla", "opcoes": ["Tabagismo", "Etilismo", "Sedentarismo"]}, {"id": "atividade_fisica_qual_e_quanta", "rotulo": "Atividade física (qual e quantas vezes por semana)", "tipo": "texto"}, {"id": "sono", "rotulo": "Sono", "tipo": "escolha", "opcoes": ["Bom", "Regular", "Ruim"]}, {"id": "alteracao_emocional_constante", "rotulo": "Alteração emocional constante", "tipo": "multipla", "opcoes": ["Insônia", "Irritação", "Ansiedade", "Tristeza", "Medo", "Nega"]}, {"id": "avaliacao_da_dor", "rotulo": "Avaliação da dor", "tipo": "titulo"}, {"id": "dor_agora_escala_visual_analog", "rotulo": "Dor agora, escala visual analógica (0 = sem dor, 10 = pior dor imaginável)", "tipo": "escala"}, {"id": "marque_no_desenho_o_local_da_d", "rotulo": "Marque no desenho o local da dor", "tipo": "mapa", "imagem": "corpo.jpg"}, {"id": "tipo_de_dor", "rotulo": "Tipo de dor", "tipo": "multipla", "opcoes": ["Pontada", "Queimação", "Peso", "Choque", "Formigamento", "Latejante"]}, {"id": "frequencia_da_dor", "rotulo": "Frequência da dor", "tipo": "multipla", "opcoes": ["Constante", "Intermitente", "Só ao movimento", "Noturna"]}, {"id": "o_que_piora_o_que_melhora_a_do", "rotulo": "O que piora / o que melhora a dor", "tipo": "texto_longo"}, {"id": "exame_fisico", "rotulo": "Exame físico", "tipo": "titulo"}, {"id": "pa_mmhg", "rotulo": "PA (mmHg)", "tipo": "texto"}, {"id": "fc", "rotulo": "FC", "tipo": "numero", "unidade": "bpm"}, {"id": "fr", "rotulo": "FR", "tipo": "numero", "unidade": "irpm"}, {"id": "spo", "rotulo": "SpO₂", "tipo": "numero", "unidade": "%"}, {"id": "temperatura", "rotulo": "Temperatura", "tipo": "numero", "unidade": "°C"}, {"id": "glicemia", "rotulo": "Glicemia", "tipo": "texto"}, {"id": "peso", "rotulo": "Peso", "tipo": "numero", "unidade": "kg"}, {"id": "altura", "rotulo": "Altura", "tipo": "numero", "unidade": "m"}, {"id": "imc", "rotulo": "IMC", "tipo": "numero"}, {"id": "circunferencia_abdominal", "rotulo": "Circunferência abdominal", "tipo": "numero", "unidade": "cm"}, {"id": "inspecao_postura_deformidades_", "rotulo": "Inspeção (postura, deformidades, edema, cicatrizes, coloração da pele)", "tipo": "texto_longo"}, {"id": "palpacao_pontos_dolorosos_tonu", "rotulo": "Palpação (pontos dolorosos, tônus, temperatura, edema)", "tipo": "texto_longo"}, {"id": "amplitude_de_movimento_adm_gon", "rotulo": "Amplitude de movimento (ADM) — goniometria", "tipo": "tabela", "colunas": [{"nome": "Direito (°)"}, {"nome": "Esquerdo (°)"}, {"nome": "Referência (°)"}, {"nome": "Observação"}], "linhas_livres": 6, "rotulo_linha": "Articulação / movimento"}, {"id": "forca_muscular_escala_de_oxfor", "rotulo": "Força muscular — escala de Oxford (0 a 5)", "tipo": "tabela", "colunas": [{"nome": "Direito"}, {"nome": "Esquerdo"}, {"nome": "Observação"}], "linhas_livres": 6, "rotulo_linha": "Grupo muscular"}, {"id": "testes_especiais_nome_e_result", "rotulo": "Testes especiais (nome e resultado)", "tipo": "texto_longo"}, {"id": "sensibilidade_reflexos_e_coord", "rotulo": "Sensibilidade, reflexos e coordenação", "tipo": "texto_longo"}, {"id": "marcha_equilibrio_e_transferen", "rotulo": "Marcha, equilíbrio e transferências", "tipo": "texto_longo"}, {"id": "nivel_de_dependencia_funcional", "rotulo": "Nível de dependência funcional", "tipo": "escolha", "opcoes": ["Independente", "Dependência parcial", "Dependência total"]}, {"id": "dispositivos_de_auxilio_bengal", "rotulo": "Dispositivos de auxílio (bengala, andador, cadeira de rodas, órteses)", "tipo": "texto_longo"}, {"id": "exames_complementares", "rotulo": "Exames complementares", "tipo": "titulo"}, {"id": "apresentados_pelo_paciente", "rotulo": "Apresentados pelo paciente", "tipo": "texto_longo"}, {"id": "solicitados_pela_fisioterapeut", "rotulo": "Solicitados pela fisioterapeuta", "tipo": "texto_longo"}, {"id": "diagnostico_e_prognostico_fisi", "rotulo": "Diagnóstico e prognóstico fisioterapêuticos", "tipo": "titulo"}, {"id": "diagnostico_cinesiologico_func", "rotulo": "Diagnóstico cinesiológico-funcional", "tipo": "texto_longo"}, {"id": "prognostico_fisioterapeutico", "rotulo": "Prognóstico fisioterapêutico", "tipo": "texto_longo"}, {"id": "objetivos_e_metas", "rotulo": "Objetivos e metas", "tipo": "titulo"}, {"id": "objetivos_e_metas_2", "rotulo": "Objetivos e metas", "tipo": "tabela", "colunas": [{"nome": "Valor inicial"}, {"nome": "Meta"}, {"nome": "Prazo"}], "linhas_livres": 5, "rotulo_linha": "Desfecho (o que será medido)"}, {"id": "plano_terapeutico", "rotulo": "Plano terapêutico", "tipo": "titulo"}, {"id": "procedimentos_recursos_metodos", "rotulo": "Procedimentos, recursos, métodos e técnicas", "tipo": "texto_longo"}, {"id": "frequencia_sessoes_por_semana", "rotulo": "Frequência (sessões por semana)", "tipo": "texto"}, {"id": "duracao_de_cada_sessao", "rotulo": "Duração de cada sessão", "tipo": "texto"}, {"id": "numero_provavel_de_sessoes", "rotulo": "Número provável de sessões", "tipo": "numero"}, {"id": "orientacoes_ao_paciente_e_ao_c", "rotulo": "Orientações ao paciente e ao cuidador (exercícios e cuidados em casa)", "tipo": "texto_longo"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}, {"id": "alta_fisioterapeutica_preenche", "rotulo": "Alta fisioterapêutica (preencher no fim do tratamento)", "tipo": "titulo"}, {"id": "data_da_alta", "rotulo": "Data da alta", "tipo": "data"}, {"id": "total_de_sessoes_realizadas", "rotulo": "Total de sessões realizadas", "tipo": "numero"}, {"id": "motivo_da_alta", "rotulo": "Motivo da alta", "tipo": "multipla", "opcoes": ["Objetivos alcançados", "A pedido", "Abandono", "Encaminhamento"]}, {"id": "condicao_na_alta_e_orientacoes", "rotulo": "Condição na alta e orientações finais", "tipo": "texto_longo"}, {"id": "encaminhamentos", "rotulo": "Encaminhamentos", "tipo": "texto_longo"}, {"id": "assinatura_do_a_paciente_ou_re_2", "rotulo": "Assinatura do(a) paciente ou responsável legal (alta)", "tipo": "assinatura"}]$j$::jsonb
     where clinica_id = c and nome = 'Ficha de Avaliação Fisioterapêutica';
  else
    insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos)
    values (c, 'avaliacao', 'Ficha de Avaliação Fisioterapêutica', 1, $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "encaminhado_por", "rotulo": "Encaminhado por", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "fatores_de_alerta_para_a_saude", "rotulo": "Fatores de alerta para a saúde", "tipo": "titulo"}, {"id": "possui_alguma_destas_condicoes", "rotulo": "Possui alguma destas condições?", "tipo": "multipla", "opcoes": ["Gestante", "Histórico de câncer", "Febre sem motivo", "Perda de peso sem motivo", "Cirurgia recente", "Trauma recente", "Queda recente", "Problemas neurológicos", "Problemas de coagulação", "Marca-passo", "Trombose (atual ou anterior)", "Nenhuma"]}, {"id": "se_gestante_quantas_semanas", "rotulo": "Se gestante: quantas semanas", "tipo": "texto"}, {"id": "anamnese_historia_clinica", "rotulo": "Anamnese (história clínica)", "tipo": "titulo"}, {"id": "queixa_principal", "rotulo": "Queixa principal", "tipo": "texto_longo"}, {"id": "quando_e_como_o_problema_comec", "rotulo": "Quando e como o problema começou?", "tipo": "texto_longo"}, {"id": "como_evoluiu_ate_hoje", "rotulo": "Como evoluiu até hoje?", "tipo": "texto_longo"}, {"id": "tem_dificuldade_em_alguma_ativ", "rotulo": "Tem dificuldade em alguma atividade ou tarefa do dia a dia?", "tipo": "texto_longo"}, {"id": "precisou_restringir_trabalho_l", "rotulo": "Precisou restringir trabalho, lazer ou outras atividades?", "tipo": "texto_longo"}, {"id": "tratamentos_ja_realizados_para", "rotulo": "Tratamentos já realizados para esse problema e resultados", "tipo": "texto_longo"}, {"id": "doencas_atuais_e_anteriores_hi", "rotulo": "Doenças atuais e anteriores (hipertensão, diabetes, cardiopatias, etc.)", "tipo": "texto_longo"}, {"id": "cirurgias_e_internacoes_quais_", "rotulo": "Cirurgias e internações (quais e quando)", "tipo": "texto_longo"}, {"id": "antecedentes_familiares", "rotulo": "Antecedentes familiares", "tipo": "texto_longo"}, {"id": "medicamentos_em_uso_nome_dose_", "rotulo": "Medicamentos em uso (nome, dose e horários)", "tipo": "texto_longo"}, {"id": "alergias", "rotulo": "Alergias", "tipo": "texto"}, {"id": "habitos", "rotulo": "Hábitos", "tipo": "multipla", "opcoes": ["Tabagismo", "Etilismo", "Sedentarismo"]}, {"id": "atividade_fisica_qual_e_quanta", "rotulo": "Atividade física (qual e quantas vezes por semana)", "tipo": "texto"}, {"id": "sono", "rotulo": "Sono", "tipo": "escolha", "opcoes": ["Bom", "Regular", "Ruim"]}, {"id": "alteracao_emocional_constante", "rotulo": "Alteração emocional constante", "tipo": "multipla", "opcoes": ["Insônia", "Irritação", "Ansiedade", "Tristeza", "Medo", "Nega"]}, {"id": "avaliacao_da_dor", "rotulo": "Avaliação da dor", "tipo": "titulo"}, {"id": "dor_agora_escala_visual_analog", "rotulo": "Dor agora, escala visual analógica (0 = sem dor, 10 = pior dor imaginável)", "tipo": "escala"}, {"id": "marque_no_desenho_o_local_da_d", "rotulo": "Marque no desenho o local da dor", "tipo": "mapa", "imagem": "corpo.jpg"}, {"id": "tipo_de_dor", "rotulo": "Tipo de dor", "tipo": "multipla", "opcoes": ["Pontada", "Queimação", "Peso", "Choque", "Formigamento", "Latejante"]}, {"id": "frequencia_da_dor", "rotulo": "Frequência da dor", "tipo": "multipla", "opcoes": ["Constante", "Intermitente", "Só ao movimento", "Noturna"]}, {"id": "o_que_piora_o_que_melhora_a_do", "rotulo": "O que piora / o que melhora a dor", "tipo": "texto_longo"}, {"id": "exame_fisico", "rotulo": "Exame físico", "tipo": "titulo"}, {"id": "pa_mmhg", "rotulo": "PA (mmHg)", "tipo": "texto"}, {"id": "fc", "rotulo": "FC", "tipo": "numero", "unidade": "bpm"}, {"id": "fr", "rotulo": "FR", "tipo": "numero", "unidade": "irpm"}, {"id": "spo", "rotulo": "SpO₂", "tipo": "numero", "unidade": "%"}, {"id": "temperatura", "rotulo": "Temperatura", "tipo": "numero", "unidade": "°C"}, {"id": "glicemia", "rotulo": "Glicemia", "tipo": "texto"}, {"id": "peso", "rotulo": "Peso", "tipo": "numero", "unidade": "kg"}, {"id": "altura", "rotulo": "Altura", "tipo": "numero", "unidade": "m"}, {"id": "imc", "rotulo": "IMC", "tipo": "numero"}, {"id": "circunferencia_abdominal", "rotulo": "Circunferência abdominal", "tipo": "numero", "unidade": "cm"}, {"id": "inspecao_postura_deformidades_", "rotulo": "Inspeção (postura, deformidades, edema, cicatrizes, coloração da pele)", "tipo": "texto_longo"}, {"id": "palpacao_pontos_dolorosos_tonu", "rotulo": "Palpação (pontos dolorosos, tônus, temperatura, edema)", "tipo": "texto_longo"}, {"id": "amplitude_de_movimento_adm_gon", "rotulo": "Amplitude de movimento (ADM) — goniometria", "tipo": "tabela", "colunas": [{"nome": "Direito (°)"}, {"nome": "Esquerdo (°)"}, {"nome": "Referência (°)"}, {"nome": "Observação"}], "linhas_livres": 6, "rotulo_linha": "Articulação / movimento"}, {"id": "forca_muscular_escala_de_oxfor", "rotulo": "Força muscular — escala de Oxford (0 a 5)", "tipo": "tabela", "colunas": [{"nome": "Direito"}, {"nome": "Esquerdo"}, {"nome": "Observação"}], "linhas_livres": 6, "rotulo_linha": "Grupo muscular"}, {"id": "testes_especiais_nome_e_result", "rotulo": "Testes especiais (nome e resultado)", "tipo": "texto_longo"}, {"id": "sensibilidade_reflexos_e_coord", "rotulo": "Sensibilidade, reflexos e coordenação", "tipo": "texto_longo"}, {"id": "marcha_equilibrio_e_transferen", "rotulo": "Marcha, equilíbrio e transferências", "tipo": "texto_longo"}, {"id": "nivel_de_dependencia_funcional", "rotulo": "Nível de dependência funcional", "tipo": "escolha", "opcoes": ["Independente", "Dependência parcial", "Dependência total"]}, {"id": "dispositivos_de_auxilio_bengal", "rotulo": "Dispositivos de auxílio (bengala, andador, cadeira de rodas, órteses)", "tipo": "texto_longo"}, {"id": "exames_complementares", "rotulo": "Exames complementares", "tipo": "titulo"}, {"id": "apresentados_pelo_paciente", "rotulo": "Apresentados pelo paciente", "tipo": "texto_longo"}, {"id": "solicitados_pela_fisioterapeut", "rotulo": "Solicitados pela fisioterapeuta", "tipo": "texto_longo"}, {"id": "diagnostico_e_prognostico_fisi", "rotulo": "Diagnóstico e prognóstico fisioterapêuticos", "tipo": "titulo"}, {"id": "diagnostico_cinesiologico_func", "rotulo": "Diagnóstico cinesiológico-funcional", "tipo": "texto_longo"}, {"id": "prognostico_fisioterapeutico", "rotulo": "Prognóstico fisioterapêutico", "tipo": "texto_longo"}, {"id": "objetivos_e_metas", "rotulo": "Objetivos e metas", "tipo": "titulo"}, {"id": "objetivos_e_metas_2", "rotulo": "Objetivos e metas", "tipo": "tabela", "colunas": [{"nome": "Valor inicial"}, {"nome": "Meta"}, {"nome": "Prazo"}], "linhas_livres": 5, "rotulo_linha": "Desfecho (o que será medido)"}, {"id": "plano_terapeutico", "rotulo": "Plano terapêutico", "tipo": "titulo"}, {"id": "procedimentos_recursos_metodos", "rotulo": "Procedimentos, recursos, métodos e técnicas", "tipo": "texto_longo"}, {"id": "frequencia_sessoes_por_semana", "rotulo": "Frequência (sessões por semana)", "tipo": "texto"}, {"id": "duracao_de_cada_sessao", "rotulo": "Duração de cada sessão", "tipo": "texto"}, {"id": "numero_provavel_de_sessoes", "rotulo": "Número provável de sessões", "tipo": "numero"}, {"id": "orientacoes_ao_paciente_e_ao_c", "rotulo": "Orientações ao paciente e ao cuidador (exercícios e cuidados em casa)", "tipo": "texto_longo"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}, {"id": "alta_fisioterapeutica_preenche", "rotulo": "Alta fisioterapêutica (preencher no fim do tratamento)", "tipo": "titulo"}, {"id": "data_da_alta", "rotulo": "Data da alta", "tipo": "data"}, {"id": "total_de_sessoes_realizadas", "rotulo": "Total de sessões realizadas", "tipo": "numero"}, {"id": "motivo_da_alta", "rotulo": "Motivo da alta", "tipo": "multipla", "opcoes": ["Objetivos alcançados", "A pedido", "Abandono", "Encaminhamento"]}, {"id": "condicao_na_alta_e_orientacoes", "rotulo": "Condição na alta e orientações finais", "tipo": "texto_longo"}, {"id": "encaminhamentos", "rotulo": "Encaminhamentos", "tipo": "texto_longo"}, {"id": "assinatura_do_a_paciente_ou_re_2", "rotulo": "Assinatura do(a) paciente ou responsável legal (alta)", "tipo": "assinatura"}]$j$::jsonb);
  end if;


  if exists (select 1 from modelos_ficha where clinica_id = c and nome = 'Ficha de Avaliação Facial') then
    update modelos_ficha set tipo = 'avaliacao', ordem = 2, ativo = true, campos = $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "instagram", "rotulo": "Instagram", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "queixa_e_expectativa", "rotulo": "Queixa e expectativa", "tipo": "titulo"}, {"id": "o_que_mais_incomoda_na_sua_pel", "rotulo": "O que mais incomoda na sua pele hoje?", "tipo": "texto_longo"}, {"id": "qual_resultado_espera_do_trata", "rotulo": "Qual resultado espera do tratamento?", "tipo": "texto_longo"}, {"id": "ja_fez_limpeza_de_pele_ou_outr", "rotulo": "Já fez limpeza de pele ou outros procedimentos faciais? Quais e quando?", "tipo": "texto_longo"}, {"id": "habitos_e_cuidados", "rotulo": "Hábitos e cuidados", "tipo": "titulo"}, {"id": "exposicao_ao_sol", "rotulo": "Exposição ao sol", "tipo": "escolha", "opcoes": ["Diária", "Às vezes", "Rara"]}, {"id": "usa_protetor_solar", "rotulo": "Usa protetor solar?", "tipo": "escolha", "opcoes": ["Diariamente", "Às vezes", "Não usa"]}, {"id": "ingestao_de_agua_por_dia", "rotulo": "Ingestão de água por dia", "tipo": "escolha", "opcoes": ["Menos de 1 L", "1 a 2 L", "Mais de 2 L"]}, {"id": "outros_habitos", "rotulo": "Outros hábitos", "tipo": "multipla", "opcoes": ["Tabagismo", "Etilismo", "Dorme mal", "Estresse frequente", "Alimentação rica em açúcar/gordura"]}, {"id": "produtos_que_usa_no_rosto_manh", "rotulo": "Produtos que usa no rosto (manhã)", "tipo": "texto_longo"}, {"id": "produtos_que_usa_no_rosto_noit", "rotulo": "Produtos que usa no rosto (noite)", "tipo": "texto_longo"}, {"id": "saude_e_contraindicacoes", "rotulo": "Saúde e contraindicações", "tipo": "titulo"}, {"id": "gestante_ou_amamentando", "rotulo": "Gestante ou amamentando?", "tipo": "sim_nao"}, {"id": "usa_ou_usou_isotretinoina_roac", "rotulo": "Usa ou usou isotretinoína (Roacutan) nos últimos 6 meses?", "tipo": "sim_nao"}, {"id": "se_sim_quando_parou", "rotulo": "Se sim, quando parou", "tipo": "texto"}, {"id": "usa_acidos_ou_retinoides_no_ro", "rotulo": "Usa ácidos ou retinoides no rosto?", "tipo": "sim_nao"}, {"id": "se_sim_quais", "rotulo": "Se sim, quais", "tipo": "texto"}, {"id": "fez_peeling_laser_ou_microagul", "rotulo": "Fez peeling, laser ou microagulhamento nos últimos 15 dias?", "tipo": "sim_nao"}, {"id": "fez_toxina_botulinica_ou_preen", "rotulo": "Fez toxina botulínica ou preenchimento recentemente?", "tipo": "sim_nao"}, {"id": "se_sim_quando", "rotulo": "Se sim, quando", "tipo": "texto"}, {"id": "tem_herpes_labial_com_frequenc", "rotulo": "Tem herpes labial com frequência? Está com lesão ativa agora?", "tipo": "sim_nao"}, {"id": "alergia_a_cosmeticos_acidos_la", "rotulo": "Alergia a cosméticos, ácidos, látex ou medicamentos?", "tipo": "sim_nao"}, {"id": "se_sim_quais_2", "rotulo": "Se sim, quais", "tipo": "texto"}, {"id": "tem_dermatite_rosacea_psoriase", "rotulo": "Tem dermatite, rosácea, psoríase ou vitiligo?", "tipo": "sim_nao"}, {"id": "tende_a_formar_queloide_ou_man", "rotulo": "Tende a formar queloide ou manchas após machucados?", "tipo": "sim_nao"}, {"id": "usa", "rotulo": "Usa", "tipo": "multipla", "opcoes": ["Anticoagulante/AAS", "Corticoide", "Anticoncepcional/hormônios", "Antibiótico", "Nenhum"]}, {"id": "condicoes", "rotulo": "Condições", "tipo": "multipla", "opcoes": ["Diabetes", "Hipertensão", "Problemas de tireoide", "Ovário policístico", "Nenhuma"]}, {"id": "medicamentos_em_uso", "rotulo": "Medicamentos em uso", "tipo": "texto_longo"}, {"id": "avaliacao_da_pele_preenchiment", "rotulo": "Avaliação da pele (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "fototipo_fitzpatrick", "rotulo": "Fototipo (Fitzpatrick)", "tipo": "escolha", "opcoes": ["I – Pele muito clara; sempre queima, nunca bronzeia", "II – Pele clara; sempre queima, bronzeia muito pouco", "III – Pele morena clara; queima moderadamente, bronzeia aos poucos", "IV – Pele morena moderada; queima pouco, bronzeia com facilidade", "V – Pele morena escura; raramente queima, bronzeia muito", "VI – Pele negra; nunca queima, totalmente pigmentada"]}, {"id": "grau_de_envelhecimento_glogau", "rotulo": "Grau de envelhecimento (Glogau)", "tipo": "escolha", "opcoes": ["I – Sem rugas; fotoenvelhecimento leve (cerca de 20–30 anos)", "II – Rugas apenas em movimento; início de manchas (cerca de 30–40 anos)", "III – Rugas em repouso; manchas e telangiectasias visíveis (cerca de 50 anos)", "IV – Rugas em toda a face; pele amarelada e flácida (60 anos ou mais)"]}, {"id": "biotipo_cutaneo", "rotulo": "Biótipo cutâneo", "tipo": "escolha", "opcoes": ["Normal (eudérmica)", "Seca (alípica)", "Oleosa (lipídica)", "Mista"]}, {"id": "estado_da_pele", "rotulo": "Estado da pele", "tipo": "multipla", "opcoes": ["Desidratada", "Sensível/reativa", "Acneica", "Envelhecida", "Com manchas"]}, {"id": "espessura", "rotulo": "Espessura", "tipo": "escolha", "opcoes": ["Fina", "Média", "Espessa"]}, {"id": "ostios", "rotulo": "Óstios", "tipo": "escolha", "opcoes": ["Normais", "Dilatados na zona T", "Dilatados em toda a face"]}, {"id": "lesoes", "rotulo": "Lesões", "tipo": "multipla", "opcoes": ["Comedões abertos", "Comedões fechados", "Pápulas", "Pústulas", "Nódulos/cistos", "Milium"]}, {"id": "grau_da_acne", "rotulo": "Grau da acne", "tipo": "escolha", "opcoes": ["I (comedões)", "II (pápulas/pústulas)", "III (nódulos)", "IV (cistos/conglobata)", "Sem acne"]}, {"id": "pigmentacao", "rotulo": "Pigmentação", "tipo": "multipla", "opcoes": ["Melasma", "Hipercromia pós-inflamatória", "Efélides (sardas)", "Melanoses solares"]}, {"id": "vascular", "rotulo": "Vascular", "tipo": "multipla", "opcoes": ["Telangiectasias", "Eritema/rosácea", "Nenhuma alteração"]}, {"id": "cicatrizes", "rotulo": "Cicatrizes", "tipo": "multipla", "opcoes": ["De acne", "Hipertróficas", "Atróficas", "Nenhuma"]}, {"id": "mapa_facial_achados_por_regiao", "rotulo": "Mapa facial — achados por região", "tipo": "tabela", "colunas": [{"nome": "Achados"}], "linhas": ["Fronte", "Glabela", "Nariz", "Malar direito", "Malar esquerdo", "Região perioral e mento", "Mandíbula", "Pescoço e colo"], "rotulo_linha": "Região"}, {"id": "conduta", "rotulo": "Conduta", "tipo": "titulo"}, {"id": "atencao_nao_realizar_extracao_", "rotulo": "Atenção: não realizar extração em acne grau III/IV inflamada, herpes ativo, lesões abertas ou infecção local, nem em uso de isotretinoína sem liberação médica.", "tipo": "aviso"}, {"id": "protocolo_indicado_etapas_prod", "rotulo": "Protocolo indicado (etapas, produtos e aparelhos)", "tipo": "texto_longo"}, {"id": "n_de_sessoes", "rotulo": "Nº de sessões", "tipo": "numero"}, {"id": "intervalo_entre_sessoes", "rotulo": "Intervalo entre sessões", "tipo": "texto"}, {"id": "retorno", "rotulo": "Retorno", "tipo": "texto"}, {"id": "cuidados_em_casa_home_care_man", "rotulo": "Cuidados em casa (home care) — manhã", "tipo": "texto_longo"}, {"id": "cuidados_em_casa_home_care_noi", "rotulo": "Cuidados em casa (home care) — noite", "tipo": "texto_longo"}, {"id": "registro_fotografico", "rotulo": "Registro fotográfico", "tipo": "multipla", "opcoes": ["Fotos para o prontuário", "Termo de uso de imagem assinado"]}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb
     where clinica_id = c and nome = 'Ficha de Avaliação Facial';
  else
    insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos)
    values (c, 'avaliacao', 'Ficha de Avaliação Facial', 2, $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "instagram", "rotulo": "Instagram", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "queixa_e_expectativa", "rotulo": "Queixa e expectativa", "tipo": "titulo"}, {"id": "o_que_mais_incomoda_na_sua_pel", "rotulo": "O que mais incomoda na sua pele hoje?", "tipo": "texto_longo"}, {"id": "qual_resultado_espera_do_trata", "rotulo": "Qual resultado espera do tratamento?", "tipo": "texto_longo"}, {"id": "ja_fez_limpeza_de_pele_ou_outr", "rotulo": "Já fez limpeza de pele ou outros procedimentos faciais? Quais e quando?", "tipo": "texto_longo"}, {"id": "habitos_e_cuidados", "rotulo": "Hábitos e cuidados", "tipo": "titulo"}, {"id": "exposicao_ao_sol", "rotulo": "Exposição ao sol", "tipo": "escolha", "opcoes": ["Diária", "Às vezes", "Rara"]}, {"id": "usa_protetor_solar", "rotulo": "Usa protetor solar?", "tipo": "escolha", "opcoes": ["Diariamente", "Às vezes", "Não usa"]}, {"id": "ingestao_de_agua_por_dia", "rotulo": "Ingestão de água por dia", "tipo": "escolha", "opcoes": ["Menos de 1 L", "1 a 2 L", "Mais de 2 L"]}, {"id": "outros_habitos", "rotulo": "Outros hábitos", "tipo": "multipla", "opcoes": ["Tabagismo", "Etilismo", "Dorme mal", "Estresse frequente", "Alimentação rica em açúcar/gordura"]}, {"id": "produtos_que_usa_no_rosto_manh", "rotulo": "Produtos que usa no rosto (manhã)", "tipo": "texto_longo"}, {"id": "produtos_que_usa_no_rosto_noit", "rotulo": "Produtos que usa no rosto (noite)", "tipo": "texto_longo"}, {"id": "saude_e_contraindicacoes", "rotulo": "Saúde e contraindicações", "tipo": "titulo"}, {"id": "gestante_ou_amamentando", "rotulo": "Gestante ou amamentando?", "tipo": "sim_nao"}, {"id": "usa_ou_usou_isotretinoina_roac", "rotulo": "Usa ou usou isotretinoína (Roacutan) nos últimos 6 meses?", "tipo": "sim_nao"}, {"id": "se_sim_quando_parou", "rotulo": "Se sim, quando parou", "tipo": "texto"}, {"id": "usa_acidos_ou_retinoides_no_ro", "rotulo": "Usa ácidos ou retinoides no rosto?", "tipo": "sim_nao"}, {"id": "se_sim_quais", "rotulo": "Se sim, quais", "tipo": "texto"}, {"id": "fez_peeling_laser_ou_microagul", "rotulo": "Fez peeling, laser ou microagulhamento nos últimos 15 dias?", "tipo": "sim_nao"}, {"id": "fez_toxina_botulinica_ou_preen", "rotulo": "Fez toxina botulínica ou preenchimento recentemente?", "tipo": "sim_nao"}, {"id": "se_sim_quando", "rotulo": "Se sim, quando", "tipo": "texto"}, {"id": "tem_herpes_labial_com_frequenc", "rotulo": "Tem herpes labial com frequência? Está com lesão ativa agora?", "tipo": "sim_nao"}, {"id": "alergia_a_cosmeticos_acidos_la", "rotulo": "Alergia a cosméticos, ácidos, látex ou medicamentos?", "tipo": "sim_nao"}, {"id": "se_sim_quais_2", "rotulo": "Se sim, quais", "tipo": "texto"}, {"id": "tem_dermatite_rosacea_psoriase", "rotulo": "Tem dermatite, rosácea, psoríase ou vitiligo?", "tipo": "sim_nao"}, {"id": "tende_a_formar_queloide_ou_man", "rotulo": "Tende a formar queloide ou manchas após machucados?", "tipo": "sim_nao"}, {"id": "usa", "rotulo": "Usa", "tipo": "multipla", "opcoes": ["Anticoagulante/AAS", "Corticoide", "Anticoncepcional/hormônios", "Antibiótico", "Nenhum"]}, {"id": "condicoes", "rotulo": "Condições", "tipo": "multipla", "opcoes": ["Diabetes", "Hipertensão", "Problemas de tireoide", "Ovário policístico", "Nenhuma"]}, {"id": "medicamentos_em_uso", "rotulo": "Medicamentos em uso", "tipo": "texto_longo"}, {"id": "avaliacao_da_pele_preenchiment", "rotulo": "Avaliação da pele (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "fototipo_fitzpatrick", "rotulo": "Fototipo (Fitzpatrick)", "tipo": "escolha", "opcoes": ["I – Pele muito clara; sempre queima, nunca bronzeia", "II – Pele clara; sempre queima, bronzeia muito pouco", "III – Pele morena clara; queima moderadamente, bronzeia aos poucos", "IV – Pele morena moderada; queima pouco, bronzeia com facilidade", "V – Pele morena escura; raramente queima, bronzeia muito", "VI – Pele negra; nunca queima, totalmente pigmentada"]}, {"id": "grau_de_envelhecimento_glogau", "rotulo": "Grau de envelhecimento (Glogau)", "tipo": "escolha", "opcoes": ["I – Sem rugas; fotoenvelhecimento leve (cerca de 20–30 anos)", "II – Rugas apenas em movimento; início de manchas (cerca de 30–40 anos)", "III – Rugas em repouso; manchas e telangiectasias visíveis (cerca de 50 anos)", "IV – Rugas em toda a face; pele amarelada e flácida (60 anos ou mais)"]}, {"id": "biotipo_cutaneo", "rotulo": "Biótipo cutâneo", "tipo": "escolha", "opcoes": ["Normal (eudérmica)", "Seca (alípica)", "Oleosa (lipídica)", "Mista"]}, {"id": "estado_da_pele", "rotulo": "Estado da pele", "tipo": "multipla", "opcoes": ["Desidratada", "Sensível/reativa", "Acneica", "Envelhecida", "Com manchas"]}, {"id": "espessura", "rotulo": "Espessura", "tipo": "escolha", "opcoes": ["Fina", "Média", "Espessa"]}, {"id": "ostios", "rotulo": "Óstios", "tipo": "escolha", "opcoes": ["Normais", "Dilatados na zona T", "Dilatados em toda a face"]}, {"id": "lesoes", "rotulo": "Lesões", "tipo": "multipla", "opcoes": ["Comedões abertos", "Comedões fechados", "Pápulas", "Pústulas", "Nódulos/cistos", "Milium"]}, {"id": "grau_da_acne", "rotulo": "Grau da acne", "tipo": "escolha", "opcoes": ["I (comedões)", "II (pápulas/pústulas)", "III (nódulos)", "IV (cistos/conglobata)", "Sem acne"]}, {"id": "pigmentacao", "rotulo": "Pigmentação", "tipo": "multipla", "opcoes": ["Melasma", "Hipercromia pós-inflamatória", "Efélides (sardas)", "Melanoses solares"]}, {"id": "vascular", "rotulo": "Vascular", "tipo": "multipla", "opcoes": ["Telangiectasias", "Eritema/rosácea", "Nenhuma alteração"]}, {"id": "cicatrizes", "rotulo": "Cicatrizes", "tipo": "multipla", "opcoes": ["De acne", "Hipertróficas", "Atróficas", "Nenhuma"]}, {"id": "mapa_facial_achados_por_regiao", "rotulo": "Mapa facial — achados por região", "tipo": "tabela", "colunas": [{"nome": "Achados"}], "linhas": ["Fronte", "Glabela", "Nariz", "Malar direito", "Malar esquerdo", "Região perioral e mento", "Mandíbula", "Pescoço e colo"], "rotulo_linha": "Região"}, {"id": "conduta", "rotulo": "Conduta", "tipo": "titulo"}, {"id": "atencao_nao_realizar_extracao_", "rotulo": "Atenção: não realizar extração em acne grau III/IV inflamada, herpes ativo, lesões abertas ou infecção local, nem em uso de isotretinoína sem liberação médica.", "tipo": "aviso"}, {"id": "protocolo_indicado_etapas_prod", "rotulo": "Protocolo indicado (etapas, produtos e aparelhos)", "tipo": "texto_longo"}, {"id": "n_de_sessoes", "rotulo": "Nº de sessões", "tipo": "numero"}, {"id": "intervalo_entre_sessoes", "rotulo": "Intervalo entre sessões", "tipo": "texto"}, {"id": "retorno", "rotulo": "Retorno", "tipo": "texto"}, {"id": "cuidados_em_casa_home_care_man", "rotulo": "Cuidados em casa (home care) — manhã", "tipo": "texto_longo"}, {"id": "cuidados_em_casa_home_care_noi", "rotulo": "Cuidados em casa (home care) — noite", "tipo": "texto_longo"}, {"id": "registro_fotografico", "rotulo": "Registro fotográfico", "tipo": "multipla", "opcoes": ["Fotos para o prontuário", "Termo de uso de imagem assinado"]}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb);
  end if;


  if exists (select 1 from modelos_ficha where clinica_id = c and nome = 'Ficha de Avaliação – Drenagem Linfática') then
    update modelos_ficha set tipo = 'avaliacao', ordem = 3, ativo = true, campos = $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "indicacao", "rotulo": "Indicação", "tipo": "titulo"}, {"id": "regiao", "rotulo": "Região", "tipo": "multipla", "opcoes": ["Facial", "Corporal", "Membros inferiores", "Membros superiores"]}, {"id": "motivo", "rotulo": "Motivo", "tipo": "multipla", "opcoes": ["Retenção de líquido", "Edema", "Pós-operatório", "Gestação", "Fibro edema geloide", "Linfedema", "Relaxamento"]}, {"id": "se_pos_operatorio", "rotulo": "Se pós-operatório", "tipo": "titulo"}, {"id": "cirurgia_realizada", "rotulo": "Cirurgia realizada", "tipo": "texto"}, {"id": "data_da_cirurgia", "rotulo": "Data da cirurgia", "tipo": "data"}, {"id": "dias_de_pos_operatorio", "rotulo": "Dias de pós-operatório", "tipo": "numero"}, {"id": "medico_a_responsavel_crm", "rotulo": "Médico(a) responsável / CRM", "tipo": "texto"}, {"id": "liberacao_medica_para_drenagem", "rotulo": "Liberação médica para drenagem?", "tipo": "sim_nao"}, {"id": "usa_cinta_malha_compressiva", "rotulo": "Usa cinta/malha compressiva?", "tipo": "sim_nao"}, {"id": "drenos", "rotulo": "Drenos", "tipo": "escolha", "opcoes": ["Não", "Sim"]}, {"id": "se_sim_retirado_em", "rotulo": "Se sim, retirado em", "tipo": "texto"}, {"id": "saude_e_contraindicacoes", "rotulo": "Saúde e contraindicações", "tipo": "titulo"}, {"id": "marque_se_tem_ou_teve", "rotulo": "Marque se tem ou teve", "tipo": "multipla", "opcoes": ["Trombose venosa (TVP)", "Infecção ou febre atual", "Erisipela/celulite infecciosa", "Insuficiência cardíaca", "Problemas renais", "Câncer (em tratamento ou tratado)", "Pressão alta sem controle", "Pressão baixa", "Hipotireoidismo sem tratamento", "Asma ou bronquite", "Varizes", "Diabetes", "Alergia a cremes/óleos", "Gestante", "Menstruada no momento", "Nenhuma das condições"]}, {"id": "se_gestante_quantas_semanas", "rotulo": "Se gestante: quantas semanas", "tipo": "texto"}, {"id": "medicamentos_em_uso_diureticos", "rotulo": "Medicamentos em uso (diuréticos, anticoagulantes, hormônios, outros)", "tipo": "texto_longo"}, {"id": "outras_informacoes_de_saude", "rotulo": "Outras informações de saúde", "tipo": "texto_longo"}, {"id": "intestino", "rotulo": "Intestino", "tipo": "escolha", "opcoes": ["Regular", "Preso", "Solto"]}, {"id": "ingestao_de_agua_por_dia", "rotulo": "Ingestão de água por dia", "tipo": "escolha", "opcoes": ["Menos de 1 L", "1 a 2 L", "Mais de 2 L"]}, {"id": "atencao_trombose_infeccao_agud", "rotulo": "Atenção: trombose, infecção aguda, insuficiência cardíaca descompensada, insuficiência renal e câncer em tratamento exigem liberação médica por escrito antes da drenagem.", "tipo": "aviso"}, {"id": "avaliacao_fisica_preenchimento", "rotulo": "Avaliação física (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "edema", "rotulo": "Edema", "tipo": "multipla", "opcoes": ["Ausente", "Facial", "Abdominal", "Membros inferiores", "Membros superiores"]}, {"id": "sinal_de_cacifo_godet", "rotulo": "Sinal de cacifo (Godet)", "tipo": "escolha", "opcoes": ["Negativo", "1+", "2+", "3+", "4+"]}, {"id": "pele", "rotulo": "Pele", "tipo": "multipla", "opcoes": ["Normal", "Fibrose", "Seroma", "Equimose/hematoma", "Endurecida", "Sensível ao toque"]}, {"id": "temperatura_local", "rotulo": "Temperatura local", "tipo": "escolha", "opcoes": ["Normal", "Aumentada", "Diminuída"]}, {"id": "sensibilidade", "rotulo": "Sensibilidade", "tipo": "escolha", "opcoes": ["Preservada", "Diminuída", "Aumentada"]}, {"id": "cicatrizes_e_observacoes", "rotulo": "Cicatrizes e observações", "tipo": "texto_longo"}, {"id": "perimetria_cm", "rotulo": "Perimetria (cm)", "tipo": "tabela", "colunas": [{"nome": "1ª medida"}, {"nome": "2ª medida"}, {"nome": "3ª medida"}, {"nome": "4ª medida"}], "linhas": ["Data da medida", "Braço D", "Braço E", "Abdome (cicatriz umbilical)", "Abdome (5 cm abaixo)", "Quadril", "Coxa D", "Coxa E", "Panturrilha D", "Panturrilha E", "Tornozelo D / E"], "rotulo_linha": "Ponto de medida"}, {"id": "plano_de_tratamento", "rotulo": "Plano de tratamento", "tipo": "titulo"}, {"id": "tecnica", "rotulo": "Técnica", "tipo": "escolha", "opcoes": ["Vodder", "Leduc", "Godoy", "Associação de técnicas"]}, {"id": "recursos_associados", "rotulo": "Recursos associados", "tipo": "multipla", "opcoes": ["Bandagem", "Pressoterapia", "Ultrassom", "Nenhum"]}, {"id": "n_de_sessoes", "rotulo": "Nº de sessões", "tipo": "numero"}, {"id": "frequencia_por_semana", "rotulo": "Frequência por semana", "tipo": "texto"}, {"id": "duracao_da_sessao", "rotulo": "Duração da sessão", "tipo": "texto"}, {"id": "orientacoes_em_casa", "rotulo": "Orientações em casa", "tipo": "texto_longo"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb
     where clinica_id = c and nome = 'Ficha de Avaliação – Drenagem Linfática';
  else
    insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos)
    values (c, 'avaliacao', 'Ficha de Avaliação – Drenagem Linfática', 3, $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "indicacao", "rotulo": "Indicação", "tipo": "titulo"}, {"id": "regiao", "rotulo": "Região", "tipo": "multipla", "opcoes": ["Facial", "Corporal", "Membros inferiores", "Membros superiores"]}, {"id": "motivo", "rotulo": "Motivo", "tipo": "multipla", "opcoes": ["Retenção de líquido", "Edema", "Pós-operatório", "Gestação", "Fibro edema geloide", "Linfedema", "Relaxamento"]}, {"id": "se_pos_operatorio", "rotulo": "Se pós-operatório", "tipo": "titulo"}, {"id": "cirurgia_realizada", "rotulo": "Cirurgia realizada", "tipo": "texto"}, {"id": "data_da_cirurgia", "rotulo": "Data da cirurgia", "tipo": "data"}, {"id": "dias_de_pos_operatorio", "rotulo": "Dias de pós-operatório", "tipo": "numero"}, {"id": "medico_a_responsavel_crm", "rotulo": "Médico(a) responsável / CRM", "tipo": "texto"}, {"id": "liberacao_medica_para_drenagem", "rotulo": "Liberação médica para drenagem?", "tipo": "sim_nao"}, {"id": "usa_cinta_malha_compressiva", "rotulo": "Usa cinta/malha compressiva?", "tipo": "sim_nao"}, {"id": "drenos", "rotulo": "Drenos", "tipo": "escolha", "opcoes": ["Não", "Sim"]}, {"id": "se_sim_retirado_em", "rotulo": "Se sim, retirado em", "tipo": "texto"}, {"id": "saude_e_contraindicacoes", "rotulo": "Saúde e contraindicações", "tipo": "titulo"}, {"id": "marque_se_tem_ou_teve", "rotulo": "Marque se tem ou teve", "tipo": "multipla", "opcoes": ["Trombose venosa (TVP)", "Infecção ou febre atual", "Erisipela/celulite infecciosa", "Insuficiência cardíaca", "Problemas renais", "Câncer (em tratamento ou tratado)", "Pressão alta sem controle", "Pressão baixa", "Hipotireoidismo sem tratamento", "Asma ou bronquite", "Varizes", "Diabetes", "Alergia a cremes/óleos", "Gestante", "Menstruada no momento", "Nenhuma das condições"]}, {"id": "se_gestante_quantas_semanas", "rotulo": "Se gestante: quantas semanas", "tipo": "texto"}, {"id": "medicamentos_em_uso_diureticos", "rotulo": "Medicamentos em uso (diuréticos, anticoagulantes, hormônios, outros)", "tipo": "texto_longo"}, {"id": "outras_informacoes_de_saude", "rotulo": "Outras informações de saúde", "tipo": "texto_longo"}, {"id": "intestino", "rotulo": "Intestino", "tipo": "escolha", "opcoes": ["Regular", "Preso", "Solto"]}, {"id": "ingestao_de_agua_por_dia", "rotulo": "Ingestão de água por dia", "tipo": "escolha", "opcoes": ["Menos de 1 L", "1 a 2 L", "Mais de 2 L"]}, {"id": "atencao_trombose_infeccao_agud", "rotulo": "Atenção: trombose, infecção aguda, insuficiência cardíaca descompensada, insuficiência renal e câncer em tratamento exigem liberação médica por escrito antes da drenagem.", "tipo": "aviso"}, {"id": "avaliacao_fisica_preenchimento", "rotulo": "Avaliação física (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "edema", "rotulo": "Edema", "tipo": "multipla", "opcoes": ["Ausente", "Facial", "Abdominal", "Membros inferiores", "Membros superiores"]}, {"id": "sinal_de_cacifo_godet", "rotulo": "Sinal de cacifo (Godet)", "tipo": "escolha", "opcoes": ["Negativo", "1+", "2+", "3+", "4+"]}, {"id": "pele", "rotulo": "Pele", "tipo": "multipla", "opcoes": ["Normal", "Fibrose", "Seroma", "Equimose/hematoma", "Endurecida", "Sensível ao toque"]}, {"id": "temperatura_local", "rotulo": "Temperatura local", "tipo": "escolha", "opcoes": ["Normal", "Aumentada", "Diminuída"]}, {"id": "sensibilidade", "rotulo": "Sensibilidade", "tipo": "escolha", "opcoes": ["Preservada", "Diminuída", "Aumentada"]}, {"id": "cicatrizes_e_observacoes", "rotulo": "Cicatrizes e observações", "tipo": "texto_longo"}, {"id": "perimetria_cm", "rotulo": "Perimetria (cm)", "tipo": "tabela", "colunas": [{"nome": "1ª medida"}, {"nome": "2ª medida"}, {"nome": "3ª medida"}, {"nome": "4ª medida"}], "linhas": ["Data da medida", "Braço D", "Braço E", "Abdome (cicatriz umbilical)", "Abdome (5 cm abaixo)", "Quadril", "Coxa D", "Coxa E", "Panturrilha D", "Panturrilha E", "Tornozelo D / E"], "rotulo_linha": "Ponto de medida"}, {"id": "plano_de_tratamento", "rotulo": "Plano de tratamento", "tipo": "titulo"}, {"id": "tecnica", "rotulo": "Técnica", "tipo": "escolha", "opcoes": ["Vodder", "Leduc", "Godoy", "Associação de técnicas"]}, {"id": "recursos_associados", "rotulo": "Recursos associados", "tipo": "multipla", "opcoes": ["Bandagem", "Pressoterapia", "Ultrassom", "Nenhum"]}, {"id": "n_de_sessoes", "rotulo": "Nº de sessões", "tipo": "numero"}, {"id": "frequencia_por_semana", "rotulo": "Frequência por semana", "tipo": "texto"}, {"id": "duracao_da_sessao", "rotulo": "Duração da sessão", "tipo": "texto"}, {"id": "orientacoes_em_casa", "rotulo": "Orientações em casa", "tipo": "texto_longo"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb);
  end if;


  if exists (select 1 from modelos_ficha where clinica_id = c and nome = 'Ficha de Avaliação – Toxina Botulínica') then
    update modelos_ficha set tipo = 'avaliacao', ordem = 4, ativo = true, campos = $j$[{"id": "uso_dermatofuncional_acordao_c", "rotulo": "Uso dermatofuncional · Acórdão COFFITO nº 609/2023. Só aplicar após o apostilamento deferido pelo CREFITO-6, com produto registrado na ANVISA.", "tipo": "aviso"}, {"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "queixa_e_expectativa", "rotulo": "Queixa e expectativa", "tipo": "titulo"}, {"id": "quais_areas_deseja_tratar_e_po", "rotulo": "Quais áreas deseja tratar e por quê?", "tipo": "texto_longo"}, {"id": "qual_resultado_espera", "rotulo": "Qual resultado espera?", "tipo": "texto_longo"}, {"id": "ja_aplicou_toxina_antes", "rotulo": "Já aplicou toxina antes?", "tipo": "escolha", "opcoes": ["Não", "Sim"]}, {"id": "ultima_aplicacao_data", "rotulo": "Última aplicação (data)", "tipo": "texto"}, {"id": "produto_usado_antes", "rotulo": "Produto usado antes", "tipo": "texto"}, {"id": "unidades_areas_da_aplicacao_an", "rotulo": "Unidades/áreas da aplicação anterior", "tipo": "texto"}, {"id": "teve_alguma_reacao", "rotulo": "Teve alguma reação?", "tipo": "texto"}, {"id": "saude_contraindicacoes_e_preca", "rotulo": "Saúde, contraindicações e precauções", "tipo": "titulo"}, {"id": "esta_gravida_amamentando_ou_te", "rotulo": "Está grávida, amamentando ou tentando engravidar?", "tipo": "sim_nao"}, {"id": "tem_miastenia_gravis_sindrome_", "rotulo": "Tem miastenia gravis, síndrome de Lambert-Eaton, ELA ou outra doença neuromuscular?", "tipo": "sim_nao"}, {"id": "tem_alergia_a_toxina_botulinic", "rotulo": "Tem alergia a toxina botulínica, albumina humana ou outro componente da fórmula?", "tipo": "sim_nao"}, {"id": "usa_antibiotico_aminoglicoside", "rotulo": "Usa antibiótico aminoglicosídeo (ex.: gentamicina, amicacina) ou relaxante muscular?", "tipo": "sim_nao"}, {"id": "usa_anticoagulante_aas_anti_in", "rotulo": "Usa anticoagulante, AAS, anti-inflamatório, vitamina E ou ômega 3?", "tipo": "sim_nao"}, {"id": "tem_problema_de_coagulacao_ou_", "rotulo": "Tem problema de coagulação ou forma hematomas com facilidade?", "tipo": "sim_nao"}, {"id": "tem_infeccao_herpes_ativo_ou_i", "rotulo": "Tem infecção, herpes ativo ou inflamação na área a tratar?", "tipo": "sim_nao"}, {"id": "tem_doenca_autoimune_ou_neurol", "rotulo": "Tem doença autoimune ou neurológica?", "tipo": "sim_nao"}, {"id": "se_sim_qual_doenca_autoimune_o", "rotulo": "Se sim, qual doença autoimune ou neurológica", "tipo": "texto"}, {"id": "tem_palpebra_caida_ptose_ou_as", "rotulo": "Tem pálpebra caída (ptose) ou assimetria facial já existente?", "tipo": "sim_nao"}, {"id": "fez_preenchimento_fios_laser_o", "rotulo": "Fez preenchimento, fios, laser ou cirurgia facial recentemente?", "tipo": "sim_nao"}, {"id": "se_sim_quando", "rotulo": "Se sim, quando", "tipo": "texto"}, {"id": "tem_evento_importante_casament", "rotulo": "Tem evento importante (casamento, viagem, fotos) nos próximos 15 dias?", "tipo": "sim_nao"}, {"id": "medicamentos_em_uso", "rotulo": "Medicamentos em uso", "tipo": "texto_longo"}, {"id": "doencas_e_cirurgias_anteriores", "rotulo": "Doenças e cirurgias anteriores", "tipo": "texto_longo"}, {"id": "avaliacao_facial_preenchimento", "rotulo": "Avaliação facial (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "rugas_por_area_0_ausente_1_lev", "rotulo": "Rugas por área — 0 = ausente · 1 = leve · 2 = moderada · 3 = acentuada", "tipo": "tabela", "colunas": [{"nome": "Em repouso (0–3)"}, {"nome": "Em contração (0–3)"}, {"nome": "Observações"}], "linhas": ["Fronte (frontal)", "Glabela (prócero e corrugadores)", "Periorbital D (pés de galinha)", "Periorbital E (pés de galinha)", "Nariz (bunny lines)", "Perioral (código de barras)", "Mento (casca de laranja)", "Sorriso gengival", "Depressor do ângulo da boca", "Platisma / pescoço"], "rotulo_linha": "Área (músculo)"}, {"id": "posicao_das_sobrancelhas", "rotulo": "Posição das sobrancelhas", "tipo": "multipla", "opcoes": ["Simétricas", "Assimétricas", "Baixas", "Arqueadas"]}, {"id": "forca_muscular_facial", "rotulo": "Força muscular facial", "tipo": "escolha", "opcoes": ["Fraca", "Moderada", "Forte"]}, {"id": "assimetrias", "rotulo": "Assimetrias", "tipo": "escolha", "opcoes": ["Não", "Sim"]}, {"id": "se_sim_quais_assimetrias", "rotulo": "Se sim, quais assimetrias", "tipo": "texto"}, {"id": "fototipo_fitzpatrick", "rotulo": "Fototipo (Fitzpatrick)", "tipo": "escolha", "opcoes": ["I", "II", "III", "IV", "V", "VI"]}, {"id": "registro_fotografico", "rotulo": "Registro fotográfico", "tipo": "multipla", "opcoes": ["Antes", "Retorno (15 dias)"]}, {"id": "dados_do_produto_obrigatorio_n", "rotulo": "Dados do produto (obrigatório no prontuário)", "tipo": "titulo"}, {"id": "nome_comercial", "rotulo": "Nome comercial", "tipo": "texto"}, {"id": "laboratorio_fabricante", "rotulo": "Laboratório / fabricante", "tipo": "texto"}, {"id": "registro_anvisa", "rotulo": "Registro ANVISA", "tipo": "texto"}, {"id": "lote", "rotulo": "Lote", "tipo": "texto"}, {"id": "validade", "rotulo": "Validade", "tipo": "texto"}, {"id": "diluicao_u_ml_de_soro", "rotulo": "Diluição (U / mL de soro)", "tipo": "texto"}, {"id": "data_e_hora_da_diluicao", "rotulo": "Data e hora da diluição", "tipo": "texto"}, {"id": "fotografe_a_etiqueta_do_lote_e", "rotulo": "Fotografe a etiqueta do lote e anexe em “Fotos”, no fim desta ficha.", "tipo": "aviso"}, {"id": "mapa_de_aplicacao", "rotulo": "Mapa de aplicação", "tipo": "titulo"}, {"id": "mapa_de_aplicacao_2", "rotulo": "Mapa de aplicação", "tipo": "tabela", "colunas": [{"nome": "Nº de pontos"}, {"nome": "Unidades por ponto"}, {"nome": "Total de unidades"}], "linhas_livres": 10, "rotulo_linha": "Área / músculo"}, {"id": "total_geral_de_unidades_aplica", "rotulo": "Total geral de unidades aplicadas", "tipo": "numero"}, {"id": "data_da_aplicacao", "rotulo": "Data da aplicação", "tipo": "data"}, {"id": "data_do_retorno_marcada", "rotulo": "Data do retorno marcada", "tipo": "data"}, {"id": "intercorrencias_durante_a_apli", "rotulo": "Intercorrências durante a aplicação", "tipo": "texto_longo"}, {"id": "retorno_entre_14_e_21_dias", "rotulo": "Retorno (entre 14 e 21 dias)", "tipo": "titulo"}, {"id": "data_do_retorno_realizado", "rotulo": "Data do retorno realizado", "tipo": "data"}, {"id": "resultado", "rotulo": "Resultado", "tipo": "escolha", "opcoes": ["Satisfatório", "Parcial", "Insatisfatório"]}, {"id": "retoque_area_unidades_lote", "rotulo": "Retoque (área, unidades, lote)", "tipo": "texto_longo"}, {"id": "efeitos_adversos_relatados", "rotulo": "Efeitos adversos relatados", "tipo": "texto_longo"}, {"id": "orientacoes_pos_aplicacao_entr", "rotulo": "Orientações pós-aplicação entregues por escrito?", "tipo": "sim_nao"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb
     where clinica_id = c and nome = 'Ficha de Avaliação – Toxina Botulínica';
  else
    insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos)
    values (c, 'avaliacao', 'Ficha de Avaliação – Toxina Botulínica', 4, $j$[{"id": "uso_dermatofuncional_acordao_c", "rotulo": "Uso dermatofuncional · Acórdão COFFITO nº 609/2023. Só aplicar após o apostilamento deferido pelo CREFITO-6, com produto registrado na ANVISA.", "tipo": "aviso"}, {"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "queixa_e_expectativa", "rotulo": "Queixa e expectativa", "tipo": "titulo"}, {"id": "quais_areas_deseja_tratar_e_po", "rotulo": "Quais áreas deseja tratar e por quê?", "tipo": "texto_longo"}, {"id": "qual_resultado_espera", "rotulo": "Qual resultado espera?", "tipo": "texto_longo"}, {"id": "ja_aplicou_toxina_antes", "rotulo": "Já aplicou toxina antes?", "tipo": "escolha", "opcoes": ["Não", "Sim"]}, {"id": "ultima_aplicacao_data", "rotulo": "Última aplicação (data)", "tipo": "texto"}, {"id": "produto_usado_antes", "rotulo": "Produto usado antes", "tipo": "texto"}, {"id": "unidades_areas_da_aplicacao_an", "rotulo": "Unidades/áreas da aplicação anterior", "tipo": "texto"}, {"id": "teve_alguma_reacao", "rotulo": "Teve alguma reação?", "tipo": "texto"}, {"id": "saude_contraindicacoes_e_preca", "rotulo": "Saúde, contraindicações e precauções", "tipo": "titulo"}, {"id": "esta_gravida_amamentando_ou_te", "rotulo": "Está grávida, amamentando ou tentando engravidar?", "tipo": "sim_nao"}, {"id": "tem_miastenia_gravis_sindrome_", "rotulo": "Tem miastenia gravis, síndrome de Lambert-Eaton, ELA ou outra doença neuromuscular?", "tipo": "sim_nao"}, {"id": "tem_alergia_a_toxina_botulinic", "rotulo": "Tem alergia a toxina botulínica, albumina humana ou outro componente da fórmula?", "tipo": "sim_nao"}, {"id": "usa_antibiotico_aminoglicoside", "rotulo": "Usa antibiótico aminoglicosídeo (ex.: gentamicina, amicacina) ou relaxante muscular?", "tipo": "sim_nao"}, {"id": "usa_anticoagulante_aas_anti_in", "rotulo": "Usa anticoagulante, AAS, anti-inflamatório, vitamina E ou ômega 3?", "tipo": "sim_nao"}, {"id": "tem_problema_de_coagulacao_ou_", "rotulo": "Tem problema de coagulação ou forma hematomas com facilidade?", "tipo": "sim_nao"}, {"id": "tem_infeccao_herpes_ativo_ou_i", "rotulo": "Tem infecção, herpes ativo ou inflamação na área a tratar?", "tipo": "sim_nao"}, {"id": "tem_doenca_autoimune_ou_neurol", "rotulo": "Tem doença autoimune ou neurológica?", "tipo": "sim_nao"}, {"id": "se_sim_qual_doenca_autoimune_o", "rotulo": "Se sim, qual doença autoimune ou neurológica", "tipo": "texto"}, {"id": "tem_palpebra_caida_ptose_ou_as", "rotulo": "Tem pálpebra caída (ptose) ou assimetria facial já existente?", "tipo": "sim_nao"}, {"id": "fez_preenchimento_fios_laser_o", "rotulo": "Fez preenchimento, fios, laser ou cirurgia facial recentemente?", "tipo": "sim_nao"}, {"id": "se_sim_quando", "rotulo": "Se sim, quando", "tipo": "texto"}, {"id": "tem_evento_importante_casament", "rotulo": "Tem evento importante (casamento, viagem, fotos) nos próximos 15 dias?", "tipo": "sim_nao"}, {"id": "medicamentos_em_uso", "rotulo": "Medicamentos em uso", "tipo": "texto_longo"}, {"id": "doencas_e_cirurgias_anteriores", "rotulo": "Doenças e cirurgias anteriores", "tipo": "texto_longo"}, {"id": "avaliacao_facial_preenchimento", "rotulo": "Avaliação facial (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "rugas_por_area_0_ausente_1_lev", "rotulo": "Rugas por área — 0 = ausente · 1 = leve · 2 = moderada · 3 = acentuada", "tipo": "tabela", "colunas": [{"nome": "Em repouso (0–3)"}, {"nome": "Em contração (0–3)"}, {"nome": "Observações"}], "linhas": ["Fronte (frontal)", "Glabela (prócero e corrugadores)", "Periorbital D (pés de galinha)", "Periorbital E (pés de galinha)", "Nariz (bunny lines)", "Perioral (código de barras)", "Mento (casca de laranja)", "Sorriso gengival", "Depressor do ângulo da boca", "Platisma / pescoço"], "rotulo_linha": "Área (músculo)"}, {"id": "posicao_das_sobrancelhas", "rotulo": "Posição das sobrancelhas", "tipo": "multipla", "opcoes": ["Simétricas", "Assimétricas", "Baixas", "Arqueadas"]}, {"id": "forca_muscular_facial", "rotulo": "Força muscular facial", "tipo": "escolha", "opcoes": ["Fraca", "Moderada", "Forte"]}, {"id": "assimetrias", "rotulo": "Assimetrias", "tipo": "escolha", "opcoes": ["Não", "Sim"]}, {"id": "se_sim_quais_assimetrias", "rotulo": "Se sim, quais assimetrias", "tipo": "texto"}, {"id": "fototipo_fitzpatrick", "rotulo": "Fototipo (Fitzpatrick)", "tipo": "escolha", "opcoes": ["I", "II", "III", "IV", "V", "VI"]}, {"id": "registro_fotografico", "rotulo": "Registro fotográfico", "tipo": "multipla", "opcoes": ["Antes", "Retorno (15 dias)"]}, {"id": "dados_do_produto_obrigatorio_n", "rotulo": "Dados do produto (obrigatório no prontuário)", "tipo": "titulo"}, {"id": "nome_comercial", "rotulo": "Nome comercial", "tipo": "texto"}, {"id": "laboratorio_fabricante", "rotulo": "Laboratório / fabricante", "tipo": "texto"}, {"id": "registro_anvisa", "rotulo": "Registro ANVISA", "tipo": "texto"}, {"id": "lote", "rotulo": "Lote", "tipo": "texto"}, {"id": "validade", "rotulo": "Validade", "tipo": "texto"}, {"id": "diluicao_u_ml_de_soro", "rotulo": "Diluição (U / mL de soro)", "tipo": "texto"}, {"id": "data_e_hora_da_diluicao", "rotulo": "Data e hora da diluição", "tipo": "texto"}, {"id": "fotografe_a_etiqueta_do_lote_e", "rotulo": "Fotografe a etiqueta do lote e anexe em “Fotos”, no fim desta ficha.", "tipo": "aviso"}, {"id": "mapa_de_aplicacao", "rotulo": "Mapa de aplicação", "tipo": "titulo"}, {"id": "mapa_de_aplicacao_2", "rotulo": "Mapa de aplicação", "tipo": "tabela", "colunas": [{"nome": "Nº de pontos"}, {"nome": "Unidades por ponto"}, {"nome": "Total de unidades"}], "linhas_livres": 10, "rotulo_linha": "Área / músculo"}, {"id": "total_geral_de_unidades_aplica", "rotulo": "Total geral de unidades aplicadas", "tipo": "numero"}, {"id": "data_da_aplicacao", "rotulo": "Data da aplicação", "tipo": "data"}, {"id": "data_do_retorno_marcada", "rotulo": "Data do retorno marcada", "tipo": "data"}, {"id": "intercorrencias_durante_a_apli", "rotulo": "Intercorrências durante a aplicação", "tipo": "texto_longo"}, {"id": "retorno_entre_14_e_21_dias", "rotulo": "Retorno (entre 14 e 21 dias)", "tipo": "titulo"}, {"id": "data_do_retorno_realizado", "rotulo": "Data do retorno realizado", "tipo": "data"}, {"id": "resultado", "rotulo": "Resultado", "tipo": "escolha", "opcoes": ["Satisfatório", "Parcial", "Insatisfatório"]}, {"id": "retoque_area_unidades_lote", "rotulo": "Retoque (área, unidades, lote)", "tipo": "texto_longo"}, {"id": "efeitos_adversos_relatados", "rotulo": "Efeitos adversos relatados", "tipo": "texto_longo"}, {"id": "orientacoes_pos_aplicacao_entr", "rotulo": "Orientações pós-aplicação entregues por escrito?", "tipo": "sim_nao"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras e que não omiti nenhum dado sobre minha saúde. Comprometo-me a informar qualquer mudança no meu estado de saúde ou no uso de medicamentos durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb);
  end if;


  if exists (select 1 from modelos_ficha where clinica_id = c and nome = 'Ficha de Avaliação Corporal') then
    update modelos_ficha set tipo = 'avaliacao', ordem = 5, ativo = true, campos = $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "como_nos_conheceu_indicacao", "rotulo": "Como nos conheceu / indicação", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "queixa_principal", "rotulo": "Queixa principal", "tipo": "titulo"}, {"id": "o_que_deseja_melhorar_e_em_qua", "rotulo": "O que deseja melhorar e em quais regiões?", "tipo": "texto_longo"}, {"id": "procedimentos_corporais_ja_rea", "rotulo": "Procedimentos corporais já realizados (quais e quando)", "tipo": "texto_longo"}, {"id": "historia_social", "rotulo": "História social", "tipo": "titulo"}, {"id": "atividade_fisica", "rotulo": "Atividade física", "tipo": "escolha", "opcoes": ["Não pratica", "Pratica"]}, {"id": "se_pratica_qual_e_quantas_veze", "rotulo": "Se pratica: qual e quantas vezes por semana", "tipo": "texto"}, {"id": "alimentacao", "rotulo": "Alimentação", "tipo": "escolha", "opcoes": ["Equilibrada", "Irregular", "Em dieta", "Vegetariana"]}, {"id": "ingestao_de_agua_por_dia", "rotulo": "Ingestão de água por dia", "tipo": "escolha", "opcoes": ["Menos de 1 L", "1 a 2 L", "2 a 3 L", "Mais de 3 L"]}, {"id": "intestino_regular", "rotulo": "Intestino regular?", "tipo": "sim_nao"}, {"id": "outros_habitos", "rotulo": "Outros hábitos", "tipo": "multipla", "opcoes": ["Tabagismo", "Etilismo", "Exposição frequente ao sol", "Dorme mal"]}, {"id": "historia_de_saude", "rotulo": "História de saúde", "tipo": "titulo"}, {"id": "marque_se_tem_ou_teve", "rotulo": "Marque se tem ou teve", "tipo": "multipla", "opcoes": ["Problema cardíaco", "Marca-passo", "Hipertensão", "Hipotensão", "Varizes/trombose", "Diabetes", "Problema renal", "Problema de tireoide", "Doença reumática", "Câncer", "Epilepsia", "Alteração hormonal", "Prisão de ventre", "Bronquite/asma", "Herpes", "Prótese metálica/pino", "DIU", "Implante de silicone", "Gestante", "Amamentando"]}, {"id": "usa_anticoncepcional_ou_reposi", "rotulo": "Usa anticoncepcional ou reposição hormonal?", "tipo": "sim_nao"}, {"id": "se_sim_qual", "rotulo": "Se sim, qual", "tipo": "texto"}, {"id": "esta_em_tratamento_medico", "rotulo": "Está em tratamento médico?", "tipo": "sim_nao"}, {"id": "se_sim_qual_2", "rotulo": "Se sim, qual", "tipo": "texto"}, {"id": "medicamentos_em_uso_atuais_e_d", "rotulo": "Medicamentos em uso (atuais e de uso prolongado)", "tipo": "texto_longo"}, {"id": "alergias_medicamentos_cosmetic", "rotulo": "Alergias (medicamentos, cosméticos, látex, alimentos)", "tipo": "texto_longo"}, {"id": "cirurgias_inclusive_plasticas_", "rotulo": "Cirurgias (inclusive plásticas) e datas", "tipo": "texto_longo"}, {"id": "gestacoes", "rotulo": "Gestações", "tipo": "escolha", "opcoes": ["Nenhuma", "1", "2", "3 ou mais"]}, {"id": "ciclo_menstrual", "rotulo": "Ciclo menstrual", "tipo": "escolha", "opcoes": ["Regular", "Irregular", "Menopausa"]}, {"id": "atencao_marca_passo_protese_me", "rotulo": "Atenção: marca-passo, prótese metálica, gestação, câncer e trombose contraindicam ou limitam correntes elétricas, radiofrequência e ultrassom — avaliar cada recurso.", "tipo": "aviso"}, {"id": "avaliacao_fisica_preenchimento", "rotulo": "Avaliação física (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "peso", "rotulo": "Peso", "tipo": "numero", "unidade": "kg"}, {"id": "altura", "rotulo": "Altura", "tipo": "numero", "unidade": "m"}, {"id": "imc", "rotulo": "IMC", "tipo": "numero"}, {"id": "cintura", "rotulo": "Cintura", "tipo": "numero", "unidade": "cm"}, {"id": "quadril", "rotulo": "Quadril", "tipo": "numero", "unidade": "cm"}, {"id": "rcq_relacao_cintura_quadril", "rotulo": "RCQ (relação cintura-quadril)", "tipo": "numero"}, {"id": "biotipo", "rotulo": "Biótipo", "tipo": "escolha", "opcoes": ["Androide (maçã)", "Ginoide (pera)", "Misto"]}, {"id": "fibro_edema_geloide_celulite_g", "rotulo": "Fibro edema geloide (celulite) — grau por região", "tipo": "tabela", "colunas": [{"nome": "Grau I", "marca": true}, {"nome": "Grau II", "marca": true}, {"nome": "Grau III", "marca": true}, {"nome": "Grau IV", "marca": true}, {"nome": "Observações"}], "linhas": ["Glúteos", "Coxa posterior", "Coxa lateral", "Abdome", "Braços"], "rotulo_linha": "Região"}, {"id": "grau_i_so_aparece_ao_apertar_a", "rotulo": "Grau I: só aparece ao apertar a pele · II: visível ao contrair o músculo · III: visível em repouso · IV: visível em repouso, com nódulos e dor ao toque.", "tipo": "aviso"}, {"id": "gordura_localizada", "rotulo": "Gordura localizada", "tipo": "multipla", "opcoes": ["Abdome", "Flancos", "Culote", "Costas", "Braços", "Papada"]}, {"id": "flacidez", "rotulo": "Flacidez", "tipo": "multipla", "opcoes": ["Tissular (pele)", "Muscular"]}, {"id": "regiao_da_flacidez", "rotulo": "Região da flacidez", "tipo": "texto"}, {"id": "estrias", "rotulo": "Estrias", "tipo": "multipla", "opcoes": ["Rubras (recentes)", "Albas (antigas)"]}, {"id": "regiao_das_estrias", "rotulo": "Região das estrias", "tipo": "texto"}, {"id": "outros_achados", "rotulo": "Outros achados", "tipo": "multipla", "opcoes": ["Varizes/telangiectasias", "Manchas", "Edema", "Cicatrizes", "Fibrose"]}, {"id": "perimetria_cm", "rotulo": "Perimetria (cm)", "tipo": "tabela", "colunas": [{"nome": "1ª medida"}, {"nome": "2ª medida"}, {"nome": "3ª medida"}, {"nome": "4ª medida"}], "linhas": ["Data da medida", "Braço D", "Braço E", "Abdome superior (5 cm acima do umbigo)", "Abdome (na cicatriz umbilical)", "Abdome inferior (5 cm abaixo)", "Cintura", "Quadril", "Coxa D", "Coxa E", "Panturrilha D", "Panturrilha E"], "rotulo_linha": "Ponto de medida"}, {"id": "adipometria_dobras_cutaneas_mm", "rotulo": "Adipometria — dobras cutâneas (mm)", "tipo": "tabela", "colunas": [{"nome": "1ª medida"}, {"nome": "2ª medida"}, {"nome": "3ª medida"}, {"nome": "4ª medida"}], "linhas": ["Data da medida", "Tricipital", "Subescapular", "Suprailíaca", "Abdominal", "Coxa", "Panturrilha"], "rotulo_linha": "Dobra"}, {"id": "plano_de_tratamento", "rotulo": "Plano de tratamento", "tipo": "titulo"}, {"id": "indicacao", "rotulo": "Indicação", "tipo": "multipla", "opcoes": ["Fibro edema geloide", "Gordura localizada", "Estrias", "Flacidez", "Pós-operatório"]}, {"id": "recurso_usado_em_cada_sessao_t", "rotulo": "Recurso usado em cada sessão (toque para marcar)", "tipo": "tabela", "colunas": [{"nome": "1ª", "marca": true}, {"nome": "2ª", "marca": true}, {"nome": "3ª", "marca": true}, {"nome": "4ª", "marca": true}, {"nome": "5ª", "marca": true}, {"nome": "6ª", "marca": true}, {"nome": "7ª", "marca": true}, {"nome": "8ª", "marca": true}, {"nome": "9ª", "marca": true}, {"nome": "10ª", "marca": true}], "linhas": ["Drenagem linfática", "Massagem modeladora", "Ultrassom", "Radiofrequência", "Eletrolipólise", "Corrente russa", "Carboxiterapia", "Peeling / esfoliação"], "linhas_livres": 1, "rotulo_linha": "Recurso"}, {"id": "orientacoes_para_casa", "rotulo": "Orientações para casa", "tipo": "titulo"}, {"id": "manha", "rotulo": "Manhã", "tipo": "texto_longo"}, {"id": "noite", "rotulo": "Noite", "tipo": "texto_longo"}, {"id": "cuidados_especificos", "rotulo": "Cuidados específicos", "tipo": "texto_longo"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras, não cabendo à profissional a responsabilidade por fatos omitidos ou falsos. Comprometo-me a informar qualquer mudança no meu estado de saúde durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb
     where clinica_id = c and nome = 'Ficha de Avaliação Corporal';
  else
    insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos)
    values (c, 'avaliacao', 'Ficha de Avaliação Corporal', 5, $j$[{"id": "dados_complementares", "rotulo": "Dados complementares", "tipo": "titulo"}, {"id": "local_do_atendimento", "rotulo": "Local do atendimento", "tipo": "escolha", "opcoes": ["Domicílio", "Consultório", "Outro"]}, {"id": "profissao", "rotulo": "Profissão", "tipo": "texto"}, {"id": "como_nos_conheceu_indicacao", "rotulo": "Como nos conheceu / indicação", "tipo": "texto"}, {"id": "responsavel_legal_se_houver", "rotulo": "Responsável legal (se houver)", "tipo": "texto"}, {"id": "contato_de_emergencia_nome_e_t", "rotulo": "Contato de emergência (nome e telefone)", "tipo": "texto"}, {"id": "queixa_principal", "rotulo": "Queixa principal", "tipo": "titulo"}, {"id": "o_que_deseja_melhorar_e_em_qua", "rotulo": "O que deseja melhorar e em quais regiões?", "tipo": "texto_longo"}, {"id": "procedimentos_corporais_ja_rea", "rotulo": "Procedimentos corporais já realizados (quais e quando)", "tipo": "texto_longo"}, {"id": "historia_social", "rotulo": "História social", "tipo": "titulo"}, {"id": "atividade_fisica", "rotulo": "Atividade física", "tipo": "escolha", "opcoes": ["Não pratica", "Pratica"]}, {"id": "se_pratica_qual_e_quantas_veze", "rotulo": "Se pratica: qual e quantas vezes por semana", "tipo": "texto"}, {"id": "alimentacao", "rotulo": "Alimentação", "tipo": "escolha", "opcoes": ["Equilibrada", "Irregular", "Em dieta", "Vegetariana"]}, {"id": "ingestao_de_agua_por_dia", "rotulo": "Ingestão de água por dia", "tipo": "escolha", "opcoes": ["Menos de 1 L", "1 a 2 L", "2 a 3 L", "Mais de 3 L"]}, {"id": "intestino_regular", "rotulo": "Intestino regular?", "tipo": "sim_nao"}, {"id": "outros_habitos", "rotulo": "Outros hábitos", "tipo": "multipla", "opcoes": ["Tabagismo", "Etilismo", "Exposição frequente ao sol", "Dorme mal"]}, {"id": "historia_de_saude", "rotulo": "História de saúde", "tipo": "titulo"}, {"id": "marque_se_tem_ou_teve", "rotulo": "Marque se tem ou teve", "tipo": "multipla", "opcoes": ["Problema cardíaco", "Marca-passo", "Hipertensão", "Hipotensão", "Varizes/trombose", "Diabetes", "Problema renal", "Problema de tireoide", "Doença reumática", "Câncer", "Epilepsia", "Alteração hormonal", "Prisão de ventre", "Bronquite/asma", "Herpes", "Prótese metálica/pino", "DIU", "Implante de silicone", "Gestante", "Amamentando"]}, {"id": "usa_anticoncepcional_ou_reposi", "rotulo": "Usa anticoncepcional ou reposição hormonal?", "tipo": "sim_nao"}, {"id": "se_sim_qual", "rotulo": "Se sim, qual", "tipo": "texto"}, {"id": "esta_em_tratamento_medico", "rotulo": "Está em tratamento médico?", "tipo": "sim_nao"}, {"id": "se_sim_qual_2", "rotulo": "Se sim, qual", "tipo": "texto"}, {"id": "medicamentos_em_uso_atuais_e_d", "rotulo": "Medicamentos em uso (atuais e de uso prolongado)", "tipo": "texto_longo"}, {"id": "alergias_medicamentos_cosmetic", "rotulo": "Alergias (medicamentos, cosméticos, látex, alimentos)", "tipo": "texto_longo"}, {"id": "cirurgias_inclusive_plasticas_", "rotulo": "Cirurgias (inclusive plásticas) e datas", "tipo": "texto_longo"}, {"id": "gestacoes", "rotulo": "Gestações", "tipo": "escolha", "opcoes": ["Nenhuma", "1", "2", "3 ou mais"]}, {"id": "ciclo_menstrual", "rotulo": "Ciclo menstrual", "tipo": "escolha", "opcoes": ["Regular", "Irregular", "Menopausa"]}, {"id": "atencao_marca_passo_protese_me", "rotulo": "Atenção: marca-passo, prótese metálica, gestação, câncer e trombose contraindicam ou limitam correntes elétricas, radiofrequência e ultrassom — avaliar cada recurso.", "tipo": "aviso"}, {"id": "avaliacao_fisica_preenchimento", "rotulo": "Avaliação física (preenchimento da fisioterapeuta)", "tipo": "titulo"}, {"id": "peso", "rotulo": "Peso", "tipo": "numero", "unidade": "kg"}, {"id": "altura", "rotulo": "Altura", "tipo": "numero", "unidade": "m"}, {"id": "imc", "rotulo": "IMC", "tipo": "numero"}, {"id": "cintura", "rotulo": "Cintura", "tipo": "numero", "unidade": "cm"}, {"id": "quadril", "rotulo": "Quadril", "tipo": "numero", "unidade": "cm"}, {"id": "rcq_relacao_cintura_quadril", "rotulo": "RCQ (relação cintura-quadril)", "tipo": "numero"}, {"id": "biotipo", "rotulo": "Biótipo", "tipo": "escolha", "opcoes": ["Androide (maçã)", "Ginoide (pera)", "Misto"]}, {"id": "fibro_edema_geloide_celulite_g", "rotulo": "Fibro edema geloide (celulite) — grau por região", "tipo": "tabela", "colunas": [{"nome": "Grau I", "marca": true}, {"nome": "Grau II", "marca": true}, {"nome": "Grau III", "marca": true}, {"nome": "Grau IV", "marca": true}, {"nome": "Observações"}], "linhas": ["Glúteos", "Coxa posterior", "Coxa lateral", "Abdome", "Braços"], "rotulo_linha": "Região"}, {"id": "grau_i_so_aparece_ao_apertar_a", "rotulo": "Grau I: só aparece ao apertar a pele · II: visível ao contrair o músculo · III: visível em repouso · IV: visível em repouso, com nódulos e dor ao toque.", "tipo": "aviso"}, {"id": "gordura_localizada", "rotulo": "Gordura localizada", "tipo": "multipla", "opcoes": ["Abdome", "Flancos", "Culote", "Costas", "Braços", "Papada"]}, {"id": "flacidez", "rotulo": "Flacidez", "tipo": "multipla", "opcoes": ["Tissular (pele)", "Muscular"]}, {"id": "regiao_da_flacidez", "rotulo": "Região da flacidez", "tipo": "texto"}, {"id": "estrias", "rotulo": "Estrias", "tipo": "multipla", "opcoes": ["Rubras (recentes)", "Albas (antigas)"]}, {"id": "regiao_das_estrias", "rotulo": "Região das estrias", "tipo": "texto"}, {"id": "outros_achados", "rotulo": "Outros achados", "tipo": "multipla", "opcoes": ["Varizes/telangiectasias", "Manchas", "Edema", "Cicatrizes", "Fibrose"]}, {"id": "perimetria_cm", "rotulo": "Perimetria (cm)", "tipo": "tabela", "colunas": [{"nome": "1ª medida"}, {"nome": "2ª medida"}, {"nome": "3ª medida"}, {"nome": "4ª medida"}], "linhas": ["Data da medida", "Braço D", "Braço E", "Abdome superior (5 cm acima do umbigo)", "Abdome (na cicatriz umbilical)", "Abdome inferior (5 cm abaixo)", "Cintura", "Quadril", "Coxa D", "Coxa E", "Panturrilha D", "Panturrilha E"], "rotulo_linha": "Ponto de medida"}, {"id": "adipometria_dobras_cutaneas_mm", "rotulo": "Adipometria — dobras cutâneas (mm)", "tipo": "tabela", "colunas": [{"nome": "1ª medida"}, {"nome": "2ª medida"}, {"nome": "3ª medida"}, {"nome": "4ª medida"}], "linhas": ["Data da medida", "Tricipital", "Subescapular", "Suprailíaca", "Abdominal", "Coxa", "Panturrilha"], "rotulo_linha": "Dobra"}, {"id": "plano_de_tratamento", "rotulo": "Plano de tratamento", "tipo": "titulo"}, {"id": "indicacao", "rotulo": "Indicação", "tipo": "multipla", "opcoes": ["Fibro edema geloide", "Gordura localizada", "Estrias", "Flacidez", "Pós-operatório"]}, {"id": "recurso_usado_em_cada_sessao_t", "rotulo": "Recurso usado em cada sessão (toque para marcar)", "tipo": "tabela", "colunas": [{"nome": "1ª", "marca": true}, {"nome": "2ª", "marca": true}, {"nome": "3ª", "marca": true}, {"nome": "4ª", "marca": true}, {"nome": "5ª", "marca": true}, {"nome": "6ª", "marca": true}, {"nome": "7ª", "marca": true}, {"nome": "8ª", "marca": true}, {"nome": "9ª", "marca": true}, {"nome": "10ª", "marca": true}], "linhas": ["Drenagem linfática", "Massagem modeladora", "Ultrassom", "Radiofrequência", "Eletrolipólise", "Corrente russa", "Carboxiterapia", "Peeling / esfoliação"], "linhas_livres": 1, "rotulo_linha": "Recurso"}, {"id": "orientacoes_para_casa", "rotulo": "Orientações para casa", "tipo": "titulo"}, {"id": "manha", "rotulo": "Manhã", "tipo": "texto_longo"}, {"id": "noite", "rotulo": "Noite", "tipo": "texto_longo"}, {"id": "cuidados_especificos", "rotulo": "Cuidados específicos", "tipo": "texto_longo"}, {"id": "declaracao_do_a_paciente", "rotulo": "Declaração do(a) paciente", "tipo": "titulo"}, {"id": "declaro_que_as_informacoes_aci", "rotulo": "Declaro que as informações acima são verdadeiras, não cabendo à profissional a responsabilidade por fatos omitidos ou falsos. Comprometo-me a informar qualquer mudança no meu estado de saúde durante o tratamento.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente_ou_re", "rotulo": "Assinatura do(a) paciente ou responsável legal", "tipo": "assinatura"}]$j$::jsonb);
  end if;


  if exists (select 1 from modelos_ficha where clinica_id = c and nome = 'Ficha de Evolução do Atendimento') then
    update modelos_ficha set tipo = 'evolucao', ordem = 6, ativo = true, campos = $j$[{"id": "procedimentos_e_condutas_reali", "rotulo": "Procedimentos e condutas realizados", "tipo": "texto_longo"}, {"id": "evolucao_resposta_e_intercorre", "rotulo": "Evolução, resposta e intercorrências", "tipo": "texto_longo"}, {"id": "eva_dor_de_0_a_10", "rotulo": "EVA (dor de 0 a 10)", "tipo": "escala"}, {"id": "produtos_e_parametros_dos_apar", "rotulo": "Produtos e parâmetros dos aparelhos (se usou)", "tipo": "texto_longo"}, {"id": "a_assinatura_do_a_paciente_con", "rotulo": "A assinatura do(a) paciente confirma que o atendimento foi realizado. Res. COFFITO nº 414/2012, art. 1º e 6º.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente", "rotulo": "Assinatura do(a) paciente", "tipo": "assinatura"}]$j$::jsonb
     where clinica_id = c and nome = 'Ficha de Evolução do Atendimento';
  else
    insert into modelos_ficha (clinica_id, tipo, nome, ordem, campos)
    values (c, 'evolucao', 'Ficha de Evolução do Atendimento', 6, $j$[{"id": "procedimentos_e_condutas_reali", "rotulo": "Procedimentos e condutas realizados", "tipo": "texto_longo"}, {"id": "evolucao_resposta_e_intercorre", "rotulo": "Evolução, resposta e intercorrências", "tipo": "texto_longo"}, {"id": "eva_dor_de_0_a_10", "rotulo": "EVA (dor de 0 a 10)", "tipo": "escala"}, {"id": "produtos_e_parametros_dos_apar", "rotulo": "Produtos e parâmetros dos aparelhos (se usou)", "tipo": "texto_longo"}, {"id": "a_assinatura_do_a_paciente_con", "rotulo": "A assinatura do(a) paciente confirma que o atendimento foi realizado. Res. COFFITO nº 414/2012, art. 1º e 6º.", "tipo": "aviso"}, {"id": "assinatura_do_a_paciente", "rotulo": "Assinatura do(a) paciente", "tipo": "assinatura"}]$j$::jsonb);
  end if;


  -- Termos (mesmos nomes que já existiam: o texto é trocado pelo do kit)

  if exists (select 1 from modelos_termo where clinica_id = c and nome = 'Termo de Consentimento Livre e Esclarecido (TCLE)') then
    update modelos_termo set texto = $t$Eu, {paciente}, CPF {cpf}, residente em {endereco}, fui avaliado(a) pela fisioterapeuta {profissional}, {registro}, que me explicou, em linguagem clara, o meu diagnóstico fisioterapêutico, o tratamento proposto, seus objetivos, a duração provável e as alternativas existentes, inclusive a de não realizar o tratamento.

TRATAMENTO PROPOSTO (diagnóstico/indicação, procedimentos e técnicas, frequência, nº provável de sessões e riscos específicos do meu caso):
{caso|Conforme avaliação e plano terapêutico registrados em prontuário.}

DECLARAÇÕES
1. Fui informado(a) dos benefícios esperados e dos possíveis riscos e desconfortos, como dor muscular passageira, vermelhidão, sensibilidade local, hematomas leves, cansaço ou piora temporária dos sintomas, além dos riscos específicos do meu caso, anotados acima.
2. Entendo que os resultados dependem de fatores individuais (organismo, idade, hábitos, doenças associadas e adesão às orientações) e que não há garantia de resultado, pois a fisioterapia é uma obrigação de meio, e não de resultado.
3. Comprometo-me a informar com sinceridade meu histórico de saúde, os medicamentos que uso e qualquer mudança durante o tratamento, a seguir as orientações recebidas e a avisar se sentir qualquer reação incomum. Declaro que as informações que prestei na ficha de avaliação são verdadeiras.
4. Estou ciente de que todos os atendimentos serão registrados em prontuário, que me pertence e ficará sob a minha guarda (ou da minha família) no domicílio, com o dever de manter o sigilo das informações, podendo a fisioterapeuta manter uma cópia (Res. COFFITO nº 414/2012 e nº 565/2022).
5. Autorizo o tratamento dos meus dados pessoais e de saúde exclusivamente para a realização do atendimento, registro em prontuário e cumprimento de obrigações legais, conforme a Lei Geral de Proteção de Dados (Lei nº 13.709/2018). A divulgação de imagens depende de termo próprio.
6. Sei que posso fazer perguntas a qualquer momento e que posso retirar este consentimento e interromper o tratamento quando quiser, sem nenhum prejuízo ao meu atendimento já realizado.
7. Li este termo (ou ele foi lido para mim), entendi todo o seu conteúdo e tive minhas dúvidas esclarecidas. Por isso, autorizo de forma livre e voluntária a realização do tratamento descrito.

{cidade}, {data}.$t$, ordem = 1, ativo = true where clinica_id = c and nome = 'Termo de Consentimento Livre e Esclarecido (TCLE)';
  else
    insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values (c, 'Termo de Consentimento Livre e Esclarecido (TCLE)', 'consentimento', 1, $t$Eu, {paciente}, CPF {cpf}, residente em {endereco}, fui avaliado(a) pela fisioterapeuta {profissional}, {registro}, que me explicou, em linguagem clara, o meu diagnóstico fisioterapêutico, o tratamento proposto, seus objetivos, a duração provável e as alternativas existentes, inclusive a de não realizar o tratamento.

TRATAMENTO PROPOSTO (diagnóstico/indicação, procedimentos e técnicas, frequência, nº provável de sessões e riscos específicos do meu caso):
{caso|Conforme avaliação e plano terapêutico registrados em prontuário.}

DECLARAÇÕES
1. Fui informado(a) dos benefícios esperados e dos possíveis riscos e desconfortos, como dor muscular passageira, vermelhidão, sensibilidade local, hematomas leves, cansaço ou piora temporária dos sintomas, além dos riscos específicos do meu caso, anotados acima.
2. Entendo que os resultados dependem de fatores individuais (organismo, idade, hábitos, doenças associadas e adesão às orientações) e que não há garantia de resultado, pois a fisioterapia é uma obrigação de meio, e não de resultado.
3. Comprometo-me a informar com sinceridade meu histórico de saúde, os medicamentos que uso e qualquer mudança durante o tratamento, a seguir as orientações recebidas e a avisar se sentir qualquer reação incomum. Declaro que as informações que prestei na ficha de avaliação são verdadeiras.
4. Estou ciente de que todos os atendimentos serão registrados em prontuário, que me pertence e ficará sob a minha guarda (ou da minha família) no domicílio, com o dever de manter o sigilo das informações, podendo a fisioterapeuta manter uma cópia (Res. COFFITO nº 414/2012 e nº 565/2022).
5. Autorizo o tratamento dos meus dados pessoais e de saúde exclusivamente para a realização do atendimento, registro em prontuário e cumprimento de obrigações legais, conforme a Lei Geral de Proteção de Dados (Lei nº 13.709/2018). A divulgação de imagens depende de termo próprio.
6. Sei que posso fazer perguntas a qualquer momento e que posso retirar este consentimento e interromper o tratamento quando quiser, sem nenhum prejuízo ao meu atendimento já realizado.
7. Li este termo (ou ele foi lido para mim), entendi todo o seu conteúdo e tive minhas dúvidas esclarecidas. Por isso, autorizo de forma livre e voluntária a realização do tratamento descrito.

{cidade}, {data}.$t$);
  end if;


  if exists (select 1 from modelos_termo where clinica_id = c and nome = 'TCLE – Toxina botulínica') then
    update modelos_termo set texto = $t$Eu, {paciente}, CPF {cpf}, residente em {endereco}, autorizo a fisioterapeuta {profissional}, {registro}, a realizar a aplicação de toxina botulínica, conforme o Acórdão COFFITO nº 609/2023 e a Res. COFFITO nº 565/2022.

PROCEDIMENTO (áreas a tratar, produto, lote, validade e nº do apostilamento CREFITO-6):
{caso|Conforme registrado na ficha de avaliação.}

INFORMAÇÕES SOBRE O PROCEDIMENTO
1. A toxina botulínica tipo A é aplicada com agulha fina em músculos da face para diminuir a força de contração e suavizar rugas de expressão. O efeito começa em cerca de 2 a 7 dias, atinge o máximo em torno de 15 dias e é temporário, durando em média de 3 a 6 meses, variando de pessoa para pessoa.
2. Fui informado(a) de que podem ocorrer: dor ou ardor no momento da aplicação; vermelhidão, inchaço, pequenos caroços ou hematomas no local; dor de cabeça; assimetria; queda temporária da pálpebra ou da sobrancelha; alteração temporária do sorriso ou da expressão; sensação de peso na testa; reação alérgica; e resultado diferente do esperado. A maioria desses efeitos é leve e passageira.
3. Declaro que não estou grávida nem amamentando e que não tenho doença neuromuscular (como miastenia gravis), alergia aos componentes do produto ou outra contraindicação. Informei todos os medicamentos que uso.
4. Entendo que o resultado depende da minha musculatura e do meu organismo, que não há garantia de resultado e que pode ser necessário retoque no retorno, entre 14 e 21 dias, conforme avaliação da fisioterapeuta.
5. Recebi as orientações pós-aplicação e me comprometo a segui-las: não deitar nem abaixar a cabeça por 4 horas; não massagear nem pressionar a área no dia da aplicação; evitar atividade física intensa, sauna, calor excessivo e bebida alcoólica por 24 horas; e entrar em contato com a profissional se surgir qualquer reação.
6. Autorizo o registro fotográfico antes e depois do procedimento apenas para o meu prontuário. Qualquer divulgação depende de termo de autorização de uso de imagem próprio.
7. Sei que posso retirar este consentimento antes da aplicação. Li este termo, tive minhas dúvidas esclarecidas e autorizo de forma livre e voluntária a realização do procedimento.

{cidade}, {data}.$t$, ordem = 2, ativo = true where clinica_id = c and nome = 'TCLE – Toxina botulínica';
  else
    insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values (c, 'TCLE – Toxina botulínica', 'consentimento', 2, $t$Eu, {paciente}, CPF {cpf}, residente em {endereco}, autorizo a fisioterapeuta {profissional}, {registro}, a realizar a aplicação de toxina botulínica, conforme o Acórdão COFFITO nº 609/2023 e a Res. COFFITO nº 565/2022.

PROCEDIMENTO (áreas a tratar, produto, lote, validade e nº do apostilamento CREFITO-6):
{caso|Conforme registrado na ficha de avaliação.}

INFORMAÇÕES SOBRE O PROCEDIMENTO
1. A toxina botulínica tipo A é aplicada com agulha fina em músculos da face para diminuir a força de contração e suavizar rugas de expressão. O efeito começa em cerca de 2 a 7 dias, atinge o máximo em torno de 15 dias e é temporário, durando em média de 3 a 6 meses, variando de pessoa para pessoa.
2. Fui informado(a) de que podem ocorrer: dor ou ardor no momento da aplicação; vermelhidão, inchaço, pequenos caroços ou hematomas no local; dor de cabeça; assimetria; queda temporária da pálpebra ou da sobrancelha; alteração temporária do sorriso ou da expressão; sensação de peso na testa; reação alérgica; e resultado diferente do esperado. A maioria desses efeitos é leve e passageira.
3. Declaro que não estou grávida nem amamentando e que não tenho doença neuromuscular (como miastenia gravis), alergia aos componentes do produto ou outra contraindicação. Informei todos os medicamentos que uso.
4. Entendo que o resultado depende da minha musculatura e do meu organismo, que não há garantia de resultado e que pode ser necessário retoque no retorno, entre 14 e 21 dias, conforme avaliação da fisioterapeuta.
5. Recebi as orientações pós-aplicação e me comprometo a segui-las: não deitar nem abaixar a cabeça por 4 horas; não massagear nem pressionar a área no dia da aplicação; evitar atividade física intensa, sauna, calor excessivo e bebida alcoólica por 24 horas; e entrar em contato com a profissional se surgir qualquer reação.
6. Autorizo o registro fotográfico antes e depois do procedimento apenas para o meu prontuário. Qualquer divulgação depende de termo de autorização de uso de imagem próprio.
7. Sei que posso retirar este consentimento antes da aplicação. Li este termo, tive minhas dúvidas esclarecidas e autorizo de forma livre e voluntária a realização do procedimento.

{cidade}, {data}.$t$);
  end if;


  if exists (select 1 from modelos_termo where clinica_id = c and nome = 'Autorização de uso de imagem') then
    update modelos_termo set texto = $t$Eu, {paciente}, CPF {cpf}, autorizo, de forma gratuita, livre e esclarecida, a fisioterapeuta {profissional}, {registro}, a captar e usar fotografias, vídeos, áudios e depoimentos relacionados aos meus atendimentos, nas condições que marquei neste termo (Res. COFFITO nº 532/2021, Constituição Federal art. 5º, X, Código Civil art. 20 e Lei nº 13.709/2018 – LGPD).

CONDIÇÕES
1. As imagens serão autênticas, sem edições que alterem o resultado do tratamento, e serão usadas com respeito à minha dignidade, sem conteúdo constrangedor ou sensual.
2. Não receberei nenhum pagamento pelo uso das imagens, e esta autorização não muda em nada o meu atendimento. Posso recusar ou desmarcar qualquer opção.
3. Posso revogar esta autorização a qualquer momento, por escrito (inclusive por WhatsApp). Após a revogação, as publicações sob controle da profissional serão retiradas em até 7 dias. Materiais impressos já distribuídos e conteúdo compartilhado por terceiros podem não ser recolhidos.
4. Minhas imagens são dados pessoais e serão guardadas com segurança, conforme a LGPD. Posso pedir acesso, correção ou exclusão quando quiser.

{cidade}, {data}.$t$, ordem = 3, ativo = true where clinica_id = c and nome = 'Autorização de uso de imagem';
  else
    insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values (c, 'Autorização de uso de imagem', 'imagem', 3, $t$Eu, {paciente}, CPF {cpf}, autorizo, de forma gratuita, livre e esclarecida, a fisioterapeuta {profissional}, {registro}, a captar e usar fotografias, vídeos, áudios e depoimentos relacionados aos meus atendimentos, nas condições que marquei neste termo (Res. COFFITO nº 532/2021, Constituição Federal art. 5º, X, Código Civil art. 20 e Lei nº 13.709/2018 – LGPD).

CONDIÇÕES
1. As imagens serão autênticas, sem edições que alterem o resultado do tratamento, e serão usadas com respeito à minha dignidade, sem conteúdo constrangedor ou sensual.
2. Não receberei nenhum pagamento pelo uso das imagens, e esta autorização não muda em nada o meu atendimento. Posso recusar ou desmarcar qualquer opção.
3. Posso revogar esta autorização a qualquer momento, por escrito (inclusive por WhatsApp). Após a revogação, as publicações sob controle da profissional serão retiradas em até 7 dias. Materiais impressos já distribuídos e conteúdo compartilhado por terceiros podem não ser recolhidos.
4. Minhas imagens são dados pessoais e serão guardadas com segurança, conforme a LGPD. Posso pedir acesso, correção ou exclusão quando quiser.

{cidade}, {data}.$t$);
  end if;


  if exists (select 1 from modelos_termo where clinica_id = c and tipo = 'contrato') then
    update modelos_termo set texto = $t$CONTRATANTE: {paciente}, CPF {cpf}, residente em {endereco}.
CONTRATADA: {profissional}, {registro}, CPF/CNPJ {documento}.

CLÁUSULAS

1. OBJETO. A CONTRATADA prestará serviços de fisioterapia ao(à) paciente, conforme avaliação e plano terapêutico registrados em prontuário, no pacote "{pacote}", com {sessoes} sessão(ões) de {servico}, realizadas {local}, em dias e horários combinados entre as partes.

2. VALOR E PAGAMENTO. Pelos serviços, o(a) CONTRATANTE pagará o valor total de {valor} ({valor_extenso}), por {forma_pagamento}.

3. VALIDADE DO PACOTE. As sessões do pacote devem ser usadas até {validade}. Após esse prazo, as sessões não usadas por motivo do(a) CONTRATANTE perdem a validade, salvo acordo por escrito.

4. FALTAS E REMARCAÇÕES. O cancelamento ou a remarcação devem ser avisados com pelo menos {aviso_horas} horas de antecedência. {regra_falta} Atrasos do(a) CONTRATANTE não prorrogam o horário da sessão.

5. DESLOCAMENTO E CONDIÇÕES COMBINADAS. No atendimento domiciliar, o deslocamento está incluído no valor, salvo o que ficar combinado aqui: {caso|sem taxa de deslocamento.}

6. CONDIÇÕES DO DOMICÍLIO. O(A) CONTRATANTE garantirá espaço adequado, limpo e seguro para o atendimento e, no caso de menor de idade ou pessoa incapaz, a presença de um responsável durante toda a sessão.

7. OBRIGAÇÕES DA CONTRATADA. Atender com pontualidade, ética e técnica adequada; registrar todos os atendimentos em prontuário; orientar o paciente e a família; manter sigilo das informações (Res. COFFITO nº 424/2013).

8. OBRIGAÇÕES DO(A) CONTRATANTE. Informar com sinceridade o histórico de saúde, seguir as orientações, guardar o prontuário no domicílio com sigilo e efetuar os pagamentos nas datas combinadas.

9. RESULTADO. A fisioterapia é obrigação de meio. A CONTRATADA se compromete a empregar os melhores recursos técnicos, mas não garante resultado específico, que depende de fatores individuais.

10. RESCISÃO. Qualquer das partes pode encerrar este contrato com aviso prévio. Em caso de desistência, serão devolvidos os valores das sessões pagas e não realizadas, descontadas as sessões já realizadas pelo valor avulso do atendimento.

11. DADOS PESSOAIS. Os dados do paciente serão usados apenas para a prestação do serviço e obrigações legais, conforme a LGPD (Lei nº 13.709/2018).

12. FORO. Fica eleito o foro da comarca de {cidade} para resolver qualquer questão deste contrato. E, por estarem de acordo, as partes assinam este contrato eletronicamente.

{cidade}, {data}.$t$, ativo = true where clinica_id = c and tipo = 'contrato';
  else
    insert into modelos_termo (clinica_id, nome, tipo, ordem, texto) values (c, 'Contrato de prestação de serviços – Pacote', 'contrato', 4, $t$CONTRATANTE: {paciente}, CPF {cpf}, residente em {endereco}.
CONTRATADA: {profissional}, {registro}, CPF/CNPJ {documento}.

CLÁUSULAS

1. OBJETO. A CONTRATADA prestará serviços de fisioterapia ao(à) paciente, conforme avaliação e plano terapêutico registrados em prontuário, no pacote "{pacote}", com {sessoes} sessão(ões) de {servico}, realizadas {local}, em dias e horários combinados entre as partes.

2. VALOR E PAGAMENTO. Pelos serviços, o(a) CONTRATANTE pagará o valor total de {valor} ({valor_extenso}), por {forma_pagamento}.

3. VALIDADE DO PACOTE. As sessões do pacote devem ser usadas até {validade}. Após esse prazo, as sessões não usadas por motivo do(a) CONTRATANTE perdem a validade, salvo acordo por escrito.

4. FALTAS E REMARCAÇÕES. O cancelamento ou a remarcação devem ser avisados com pelo menos {aviso_horas} horas de antecedência. {regra_falta} Atrasos do(a) CONTRATANTE não prorrogam o horário da sessão.

5. DESLOCAMENTO E CONDIÇÕES COMBINADAS. No atendimento domiciliar, o deslocamento está incluído no valor, salvo o que ficar combinado aqui: {caso|sem taxa de deslocamento.}

6. CONDIÇÕES DO DOMICÍLIO. O(A) CONTRATANTE garantirá espaço adequado, limpo e seguro para o atendimento e, no caso de menor de idade ou pessoa incapaz, a presença de um responsável durante toda a sessão.

7. OBRIGAÇÕES DA CONTRATADA. Atender com pontualidade, ética e técnica adequada; registrar todos os atendimentos em prontuário; orientar o paciente e a família; manter sigilo das informações (Res. COFFITO nº 424/2013).

8. OBRIGAÇÕES DO(A) CONTRATANTE. Informar com sinceridade o histórico de saúde, seguir as orientações, guardar o prontuário no domicílio com sigilo e efetuar os pagamentos nas datas combinadas.

9. RESULTADO. A fisioterapia é obrigação de meio. A CONTRATADA se compromete a empregar os melhores recursos técnicos, mas não garante resultado específico, que depende de fatores individuais.

10. RESCISÃO. Qualquer das partes pode encerrar este contrato com aviso prévio. Em caso de desistência, serão devolvidos os valores das sessões pagas e não realizadas, descontadas as sessões já realizadas pelo valor avulso do atendimento.

11. DADOS PESSOAIS. Os dados do paciente serão usados apenas para a prestação do serviço e obrigações legais, conforme a LGPD (Lei nº 13.709/2018).

12. FORO. Fica eleito o foro da comarca de {cidade} para resolver qualquer questão deste contrato. E, por estarem de acordo, as partes assinam este contrato eletronicamente.

{cidade}, {data}.$t$);
  end if;
end $kit$;

select tipo, nome, ordem, ativo, jsonb_array_length(campos) as campos from modelos_ficha order by ativo desc, ordem;

-- ===== negocios.sql =====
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

-- ===== kit_inicial.sql =====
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

-- ===== excluir_empresa.sql =====
-- =====================================================================
-- JP Sistemas · Excluir empresa cliente (só o administrador do sistema)
-- Apaga a empresa e TUDO dela (pacientes, agenda, financeiro, produtos...).
-- Não dá para desfazer. A empresa "patricia-castro" é protegida.
-- =====================================================================
create or replace function excluir_empresa(p_clinica uuid, p_apelido text) returns text
language plpgsql security definer set search_path = public as $$
declare ap text; casa uuid; ids uuid[];
begin
  if meu_perfil() is distinct from 'admin_sistema' then return 'Sem permissão.'; end if;
  select apelido into ap from clinicas where id = p_clinica;
  if ap is null then return 'Empresa não encontrada.'; end if;
  if ap = 'patricia-castro' then return 'Esta empresa é protegida e não pode ser excluída.'; end if;
  if lower(trim(coalesce(p_apelido, ''))) <> lower(ap) then return 'Confirmação incorreta: digite o apelido da empresa.'; end if;
  select id into casa from clinicas where apelido = 'patricia-castro';
  if casa is null then return 'Não achei a empresa da Patrícia para onde levar o administrador.'; end if;

  -- administradores que estavam dentro dela voltam para a empresa da Patrícia
  update usuarios set clinica_id = casa where clinica_id = p_clinica and perfil = 'admin_sistema';
  -- demais usuários da empresa saem do sistema
  select array_agg(id) into ids from usuarios where clinica_id = p_clinica;
  delete from usuarios where clinica_id = p_clinica;
  if ids is not null then delete from auth.users where id = any(ids); end if;

  delete from clinicas where id = p_clinica;
  return 'ok';
end $$;
revoke all on function excluir_empresa(uuid, text) from public, anon;
grant execute on function excluir_empresa(uuid, text) to authenticated;

-- ===== painel_admin.sql =====
-- =====================================================================
-- JP Sistemas · Painel do administrador: mostra também o tipo de cada empresa
-- =====================================================================
drop function if exists resumo_clinicas();
create or replace function resumo_clinicas() returns table (
  id uuid, nome text, apelido text, ativo boolean, online_ativo boolean, modulos jsonb, criado_em timestamptz,
  usuarios bigint, pacientes bigint, agendamentos_30d bigint, ultimo_acesso timestamptz, tipo text)
language plpgsql stable security definer set search_path = public as $$
begin
  if meu_perfil() is distinct from 'admin_sistema' then return; end if;
  return query
  select c.id, c.nome, c.apelido, c.ativo, c.online_ativo, c.modulos, c.criado_em,
    (select count(*) from usuarios u where u.clinica_id = c.id and u.perfil <> 'admin_sistema'),
    (select count(*) from pacientes p where p.clinica_id = c.id),
    (select count(*) from agendamentos a where a.clinica_id = c.id and a.data >= current_date - 30),
    (select max(au.last_sign_in_at) from usuarios u join auth.users au on au.id = u.id
      where u.clinica_id = c.id and u.perfil <> 'admin_sistema'),
    c.tipo
  from clinicas c order by c.criado_em;
end $$;
revoke all on function resumo_clinicas() from public, anon;
grant execute on function resumo_clinicas() to authenticated;

-- ===== replicar_empresa.sql =====
-- =====================================================================
-- JP Sistemas · Replicar empresa (só o administrador do sistema)
-- Cria uma empresa nova a partir de outra: mesmo tipo, cores, fontes, horários, módulos,
-- serviços, categorias, produtos (com variações), pacotes, fichas e termos.
-- NÃO copia: clientes, agenda, pagamentos, pedidos, equipe, logo, contatos, chave Pix.
-- O estoque dos produtos começa zerado (cadastre as entradas em Estoque).
-- =====================================================================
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

-- =====================================================================
-- JP Sistemas · Cobrança dos clientes (só o administrador vê e mexe)
--  - jp_config: sua chave Pix, nome, cidade e link de cartão
--  - jp_assinaturas: mensalidade, dia do vencimento e "pago até" de cada empresa
--  - jp_pagamentos: histórico de pagamentos recebidos
-- Pode rodar mais de uma vez.
-- =====================================================================
create table if not exists jp_config (chave text primary key, valor text);
create table if not exists jp_assinaturas (
  clinica_id uuid primary key references clinicas(id) on delete cascade,
  mensalidade numeric(10,2), dia_venc int check (dia_venc between 1 and 31),
  pago_ate date, obs text, atualizado_em timestamptz default now());
create table if not exists jp_pagamentos (
  id uuid primary key default gen_random_uuid(),
  clinica_id uuid not null references clinicas(id) on delete cascade,
  valor numeric(10,2) not null, pago_em date not null default current_date,
  meses int not null default 1, forma text, obs text, criado_em timestamptz default now());
create index if not exists jp_pagamentos_clinica on jp_pagamentos (clinica_id, pago_em desc);

alter table jp_config enable row level security;
alter table jp_assinaturas enable row level security;
alter table jp_pagamentos enable row level security;
drop policy if exists jp_config_admin on jp_config;
create policy jp_config_admin on jp_config for all to authenticated
  using (meu_perfil() = 'admin_sistema') with check (meu_perfil() = 'admin_sistema');
drop policy if exists jp_assinaturas_admin on jp_assinaturas;
create policy jp_assinaturas_admin on jp_assinaturas for all to authenticated
  using (meu_perfil() = 'admin_sistema') with check (meu_perfil() = 'admin_sistema');
drop policy if exists jp_pagamentos_admin on jp_pagamentos;
create policy jp_pagamentos_admin on jp_pagamentos for all to authenticated
  using (meu_perfil() = 'admin_sistema') with check (meu_perfil() = 'admin_sistema');
revoke all on jp_config, jp_assinaturas, jp_pagamentos from anon;
grant select, insert, update, delete on jp_config, jp_assinaturas, jp_pagamentos to authenticated;

-- Novidades: implantação, gratuito e tipo do pagamento (roda sem problema se já existir)
alter table jp_assinaturas add column if not exists implantacao numeric(10,2);
alter table jp_assinaturas add column if not exists implantacao_paga_em date;
alter table jp_assinaturas add column if not exists gratuito boolean not null default false;
alter table jp_pagamentos add column if not exists tipo text not null default 'mensalidade';
drop function if exists registrar_pagamento_jp(uuid, numeric, int, text, date, text);

-- Registra um pagamento e empurra o "pago até" pelos meses pagos.
-- Pagou em dia: soma a partir do vencimento. Pagou atrasado: soma a partir do dia do pagamento.
create or replace function registrar_pagamento_jp(p_clinica uuid, p_valor numeric, p_meses int,
  p_forma text default null, p_pago_em date default current_date, p_obs text default null, p_tipo text default 'mensalidade') returns text
language plpgsql security definer set search_path = public as $$
declare base date; novo date;
begin
  if meu_perfil() is distinct from 'admin_sistema' then return 'Só o administrador pode registrar pagamentos.'; end if;
  if p_valor is null or p_valor <= 0 then return 'Informe o valor pago.'; end if;
  if p_tipo not in ('mensalidade', 'implantacao') then return 'Tipo de pagamento inválido.'; end if;
  if not exists (select 1 from clinicas where id = p_clinica) then return 'Empresa não encontrada.'; end if;
  insert into jp_assinaturas (clinica_id) values (p_clinica) on conflict do nothing;
  if p_tipo = 'implantacao' then
    -- Implantação paga: a primeira mensalidade só vence no mês seguinte
    insert into jp_pagamentos (clinica_id, valor, pago_em, meses, forma, obs, tipo) values (p_clinica, p_valor, p_pago_em, 0, p_forma, p_obs, 'implantacao');
    update jp_assinaturas set implantacao_paga_em = p_pago_em, implantacao = coalesce(implantacao, p_valor),
      pago_ate = greatest(coalesce(pago_ate, p_pago_em), (p_pago_em + interval '1 month')::date), atualizado_em = now() where clinica_id = p_clinica;
    return 'ok';
  end if;
  if coalesce(p_meses, 0) < 1 or p_meses > 36 then return 'Informe de 1 a 36 meses.'; end if;
  select greatest(coalesce(pago_ate, p_pago_em), p_pago_em) into base from jp_assinaturas where clinica_id = p_clinica;
  novo := (base + (p_meses || ' months')::interval)::date;
  insert into jp_pagamentos (clinica_id, valor, pago_em, meses, forma, obs, tipo) values (p_clinica, p_valor, p_pago_em, p_meses, p_forma, p_obs, 'mensalidade');
  update jp_assinaturas set pago_ate = novo, atualizado_em = now() where clinica_id = p_clinica;
  return 'ok';
end $$;
revoke all on function registrar_pagamento_jp(uuid, numeric, int, text, date, text, text) from public, anon;
grant execute on function registrar_pagamento_jp(uuid, numeric, int, text, date, text, text) to authenticated;

-- ################ fotos_servicos.sql ################
-- =====================================================================
-- JP Sistemas · Foto do serviço (clínica, estética, salão, barbearia...)
-- Usa a mesma pasta de fotos dos produtos. Pode rodar mais de uma vez.
-- =====================================================================
alter table servicos add column if not exists foto text;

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
        'preco_clinica',   case when c.online_mostrar_preco then s.preco_clinica end,
        'preco_domicilio', case when c.online_mostrar_preco then s.preco_domicilio end,
        'preco_online',    case when c.online_mostrar_preco then s.preco_online end
      ) order by cat.ordem nulls last, s.nome), '[]'::jsonb)
      from servicos s left join categorias cat on cat.id = s.categoria_id
      where s.clinica_id = c.id and s.ativo));
end $$;
grant execute on function agenda_publica(text) to anon, authenticated;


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

-- ################ assinatura_recibo ################
alter table clinicas add column if not exists assinatura_url text;

-- ################ comprovante_sessao.sql ################
-- =====================================================================
-- COMPROVANTE DA SESSÃO: depois do atendimento, a clínica envia pelo WhatsApp
-- um comprovante com a data, o serviço, "sessão 3 de 10" do pacote e a
-- assinatura. O link usa o código do atendimento (impossível de adivinhar)
-- e não mostra nada clínico, só o texto que a própria clínica escreve.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
alter table agendamentos add column if not exists resumo_sessao text;
alter table clinicas add column if not exists assinatura_url text;

create or replace function sessao_publica(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a agendamentos; c clinicas; pac pacientes; s servicos; pk pacotes_paciente; prof text;
        numero int; restantes int;
begin
  select * into a from agendamentos where id = p_id;
  if not found or a.status <> 'atendido' then return null; end if;
  select * into c from clinicas where id = a.clinica_id and ativo;
  if not found then return null; end if;
  select * into pac from pacientes where id = a.paciente_id;
  select * into s from servicos where id = a.servico_id;
  select nome into prof from profissionais where id = a.profissional_id;
  if a.pacote_paciente_id is not null then
    select * into pk from pacotes_paciente where id = a.pacote_paciente_id;
    select coalesce(pk.sessoes_anteriores, 0) + count(*) into numero
      from agendamentos x
     where x.pacote_paciente_id = pk.id
       and (x.status = 'atendido' or (coalesce(c.falta_desconta, false) and x.status = 'faltou'))
       and (x.data, x.hora, x.id) <= (a.data, a.hora, a.id);
    select greatest(pk.sessoes_total - coalesce(pk.sessoes_anteriores, 0) - count(*), 0) into restantes
      from agendamentos x
     where x.pacote_paciente_id = pk.id
       and (x.status = 'atendido' or (coalesce(c.falta_desconta, false) and x.status = 'faltou'));
  end if;
  return jsonb_build_object(
    'paciente', pac.nome, 'servico', s.nome, 'descricao', s.descricao,
    'data', a.data, 'hora', to_char(a.hora, 'HH24:MI'), 'duracao_min', a.duracao_min,
    'modalidade', a.modalidade, 'profissional', prof, 'resumo', a.resumo_sessao,
    'pacote', case when pk.id is null then null else jsonb_build_object(
      'nome', pk.nome, 'total', pk.sessoes_total, 'numero', numero, 'restantes', restantes) end,
    'clinica', jsonb_build_object('nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp,
      'instagram', c.instagram, 'apelido', c.apelido, 'tipo', c.tipo, 'vocabulario', c.vocabulario,
      'responsavel', c.responsavel, 'registro', c.registro, 'endereco', c.endereco, 'cidade', c.cidade,
      'assinatura_url', c.assinatura_url,
      'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara, 'cor_fundo', c.cor_fundo,
      'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
      'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto));
end $$;
grant execute on function sessao_publica(uuid) to anon, authenticated;

-- PDF do comprovante: fica guardado e o link abre direto no celular do paciente
insert into storage.buckets (id, name, public) values ('comprovantes', 'comprovantes', true) on conflict (id) do nothing;
drop policy if exists "comprovantes: equipe envia" on storage.objects;
create policy "comprovantes: equipe envia" on storage.objects for insert to authenticated
  with check (bucket_id = 'comprovantes' and (storage.foldername(name))[1] = minha_clinica()::text);

-- ################ travar_pacote_servico.sql ################
-- =====================================================================
-- PACOTE TRAVADO NO SERVIÇO: pacotes antigos sem serviço ganham o serviço
-- cujo nome aparece no nome do pacote (só quando existe um único igual).
-- Na agenda, escolhendo o pacote o serviço fica travado nele.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
update pacotes_paciente pk set servico_id = s.id
  from servicos s
 where pk.servico_id is null and s.clinica_id = pk.clinica_id
   and pk.nome ilike '%' || s.nome || '%'
   and (select count(*) from servicos s2 where s2.clinica_id = pk.clinica_id and pk.nome ilike '%' || s2.nome || '%') = 1;


-- ################ cadastro_automatico.sql ################
-- =====================================================================
-- CADASTRO RECONHECIDO NO AGENDAMENTO ONLINE: quem já é paciente (pelo WhatsApp
-- ou CPF) não precisa digitar CEP/endereço de novo. O endereço fica guardado
-- no cadastro e o pedido já usa ele. Pode rodar quantas vezes quiser.
-- =====================================================================
create or replace function cliente_publico(p_apelido text, p_telefone text default null,
  p_cpf text default null, p_nome text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c clinicas; pt pacientes; tel text; cpfn text; nm text; n int;
  de text := 'áàâãäéèêëíìîïóòôõöúùûüç'; para text := 'aaaaaeeeeiiiiooooouuuuc';
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return jsonb_build_object('existe', false); end if;
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  cpfn := regexp_replace(coalesce(p_cpf, ''), '\D', '', 'g');
  if length(tel) in (10, 11) or length(cpfn) = 11 then
    select * into pt from pacientes
     where clinica_id = c.id and coalesce(ativo, true)
       and ((length(tel) in (10, 11) and regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel)
         or (length(cpfn) = 11 and regexp_replace(coalesce(cpf, ''), '\D', '', 'g') = cpfn))
     order by criado_em limit 1;
    if found then
      return jsonb_build_object('existe', true, 'primeiro_nome', split_part(pt.nome, ' ', 1), 'bairro', nullif(pt.bairro, ''),
        'tem_endereco', (nullif(pt.rua, '') is not null and nullif(pt.numero, '') is not null));
    end if;
    return jsonb_build_object('existe', false);
  end if;
  -- Só o nome: não entrega nada, apenas avisa que há um cadastro igual (para a pessoa confirmar com WhatsApp ou CPF)
  nm := translate(lower(trim(coalesce(p_nome, ''))), de, para);
  if length(nm) >= 8 and position(' ' in nm) > 0 then
    select count(*) into n from pacientes where clinica_id = c.id and translate(lower(trim(nome)), de, para) = nm;
    if n >= 1 then return jsonb_build_object('existe', false, 'nome_igual', true); end if;
  end if;
  return jsonb_build_object('existe', false);
end $$;
grant execute on function cliente_publico(text, text, text, text) to anon, authenticated;

drop function if exists solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int, text, text, text, text, text, text, text);
create or replace function solicitar_agendamento(
  p_apelido text, p_servico uuid, p_data date, p_hora text,
  p_nome text, p_telefone text, p_modalidade text, p_endereco text, p_obs text, p_pacote_sessoes int default null,
  p_cep text default null, p_rua text default null, p_numero text default null, p_bairro text default null,
  p_complemento text default null, p_referencia text default null, p_cidade text default null,
  p_cpf text default null) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare
  c clinicas; s servicos; tel text; cpfn text; pac uuid; pendentes int; mod text; obs text; endereco text; pt pacientes;
begin
  select * into c from clinicas where apelido = p_apelido and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível.'); end if;
  select * into s from servicos where id = p_servico and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Dados mínimos e limites contra abuso
  tel := regexp_replace(coalesce(p_telefone, ''), '\D', '', 'g');
  if length(tel) not between 10 and 11 then return jsonb_build_object('ok', false, 'erro', 'WhatsApp inválido.'); end if;
  if length(trim(coalesce(p_nome, ''))) < 3 then return jsonb_build_object('ok', false, 'erro', 'Informe seu nome completo.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 or length(p_nome) > 100 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  -- O horário ainda precisa estar livre
  if p_hora not in (select horarios_livres(p_apelido, p_data, p_servico)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.');
  end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;

  -- Paciente: usa o cadastro existente pelo telefone (ou CPF), ou cria um novo
  cpfn := regexp_replace(coalesce(p_cpf, ''), '\D', '', 'g');
  select id into pac from pacientes
   where clinica_id = c.id and (regexp_replace(coalesce(telefone, ''), '\D', '', 'g') = tel
        or (length(cpfn) = 11 and regexp_replace(coalesce(cpf, ''), '\D', '', 'g') = cpfn))
   order by ativo desc, criado_em limit 1;
  if pac is null then
    insert into pacientes (clinica_id, nome, telefone, origem, criado_por, cpf)
    values (c.id, trim(p_nome),
            '(' || substr(tel, 1, 2) || ') ' || case when length(tel) = 11
              then substr(tel, 3, 5) || '-' || substr(tel, 8) else substr(tel, 3, 4) || '-' || substr(tel, 7) end,
            'Agendamento online', null, case when length(cpfn) = 11 then cpfn end)
    returning id into pac;
  end if;

  -- Endereço informado pelo CEP: completa o cadastro do paciente (só o que estiver vazio)
  if coalesce(p_rua, '') <> '' then
    update pacientes set
      cep = coalesce(nullif(cep, ''), left(regexp_replace(p_cep, '[^0-9-]', '', 'g'), 9)),
      rua = coalesce(nullif(rua, ''), left(regexp_replace(p_rua, '[<>]', '', 'g'), 120)),
      numero = coalesce(nullif(numero, ''), left(regexp_replace(p_numero, '[<>]', '', 'g'), 20)),
      bairro = coalesce(nullif(bairro, ''), left(regexp_replace(p_bairro, '[<>]', '', 'g'), 80)),
      complemento = coalesce(nullif(complemento, ''), left(regexp_replace(p_complemento, '[<>]', '', 'g'), 80)),
      referencia = coalesce(nullif(referencia, ''), left(regexp_replace(p_referencia, '[<>]', '', 'g'), 150)),
      cidade = coalesce(nullif(cidade, ''), left(regexp_replace(p_cidade, '[<>]', '', 'g'), 60))
    where id = pac;
  end if;

  -- Sem endereço novo informado: usa o que já está no cadastro
  endereco := nullif(trim(coalesce(p_endereco, '')), '');
  if endereco is null and mod = 'domicilio' then
    select * into pt from pacientes where id = pac;
    endereco := nullif(concat_ws(' – ', nullif(concat_ws(', ', nullif(pt.rua, ''), nullif(pt.numero, '')), ''), nullif(pt.complemento, ''),
      nullif(pt.bairro, ''), nullif(pt.cidade, ''), case when nullif(pt.cep, '') is not null then 'CEP ' || pt.cep end,
      case when nullif(pt.referencia, '') is not null then 'Ref.: ' || pt.referencia end), '');
  end if;

  -- No máximo 3 pedidos pendentes por pessoa
  select count(*) into pendentes from agendamentos
   where clinica_id = c.id and paciente_id = pac and status = 'solicitado' and data >= current_date;
  if pendentes >= 3 then
    return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação. Fale com a clínica pelo WhatsApp.');
  end if;

  obs := concat_ws(E'\n',
    'Pedido online de ' || trim(p_nome) || '.',
    case when endereco is not null then 'Endereço: ' || endereco end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || trim(p_obs) end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por, pacote_sessoes)
  values (c.id, pac, s.id, p_data, p_hora::time, s.duracao_min, mod,
          case mod when 'clinica' then s.preco_clinica when 'online' then s.preco_online else s.preco_domicilio end,
          'solicitado', 'online', obs, null,
          case when p_pacote_sessoes between 2 and 50 then p_pacote_sessoes end);

  return jsonb_build_object('ok', true);
end $$;
grant execute on function solicitar_agendamento(text, uuid, date, text, text, text, text, text, text, int, text, text, text, text, text, text, text, text) to anon, authenticated;

create or replace function agendar_sessao_pacote(p_pacote uuid, p_servico uuid, p_data date, p_hora text,
  p_modalidade text, p_endereco text, p_obs text) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; s servicos; usadas int; agendadas int; pendentes int; mod text; obs text; endereco text; pt pacientes;
begin
  select * into v from pacotes_paciente where id = p_pacote for update;
  if not found or v.cancelado then return jsonb_build_object('ok', false, 'erro', 'Pacote não encontrado.'); end if;
  select * into c from clinicas where id = v.clinica_id and ativo and online_ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Agendamento online indisponível. Fale pelo WhatsApp.'); end if;
  if v.validade is not null and v.validade < current_date then
    return jsonb_build_object('ok', false, 'erro', 'Este pacote venceu. Fale pelo WhatsApp para renovar.'); end if;
  if p_data is null or (v.validade is not null and p_data > v.validade) then
    return jsonb_build_object('ok', false, 'erro', 'Escolha uma data dentro da validade do pacote.'); end if;

  -- Serviço: o do pacote; se o pacote vale para qualquer serviço, o escolhido
  select * into s from servicos where id = coalesce(v.servico_id, p_servico) and clinica_id = c.id and ativo;
  if not found then return jsonb_build_object('ok', false, 'erro', 'Serviço indisponível.'); end if;

  -- Sessões sobrando (feitas + agendadas + pedidos pendentes)
  select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou')),
         count(*) filter (where a.status in ('agendado', 'confirmado', 'solicitado'))
    into usadas, agendadas from agendamentos a where a.pacote_paciente_id = v.id;
  usadas := usadas + coalesce(v.sessoes_anteriores, 0);
  if usadas + agendadas >= v.sessoes_total then
    return jsonb_build_object('ok', false, 'erro', 'Todas as sessões deste pacote já estão feitas ou agendadas.'); end if;
  select count(*) into pendentes from agendamentos where pacote_paciente_id = v.id and status = 'solicitado';
  if pendentes >= 2 then return jsonb_build_object('ok', false, 'erro', 'Você já tem pedidos aguardando confirmação.'); end if;
  if length(coalesce(p_endereco, '')) > 300 or length(coalesce(p_obs, '')) > 300 then
    return jsonb_build_object('ok', false, 'erro', 'Texto muito longo.'); end if;

  if p_hora not in (select horarios_livres(c.apelido, p_data, s.id)) then
    return jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser ocupado. Escolha outro.'); end if;

  mod := case when p_modalidade = any(coalesce(s.modalidades, c.modalidades)) then p_modalidade
              else (coalesce(s.modalidades, c.modalidades))[1] end;
  endereco := nullif(trim(coalesce(p_endereco, '')), '');
  if endereco is null and mod = 'domicilio' then
    select * into pt from pacientes where id = v.paciente_id;
    endereco := nullif(concat_ws(' – ', nullif(concat_ws(', ', nullif(pt.rua, ''), nullif(pt.numero, '')), ''), nullif(pt.complemento, ''),
      nullif(pt.bairro, ''), nullif(pt.cidade, ''), case when nullif(pt.cep, '') is not null then 'CEP ' || pt.cep end,
      case when nullif(pt.referencia, '') is not null then 'Ref.: ' || pt.referencia end), '');
  end if;
  obs := concat_ws(E'\n', 'Sessão do pacote "' || v.nome || '" pedida pelo link do pacote.',
    case when endereco is not null then 'Endereço: ' || regexp_replace(endereco, '[<>]', '', 'g') end,
    case when nullif(trim(p_obs), '') is not null then 'Recado: ' || regexp_replace(trim(p_obs), '[<>]', '', 'g') end);

  insert into agendamentos (clinica_id, paciente_id, servico_id, pacote_paciente_id, data, hora, duracao_min, modalidade, preco,
                            status, origem, observacoes, criado_por)
  values (c.id, v.paciente_id, s.id, v.id, p_data, p_hora::time, s.duracao_min, mod, null, 'solicitado', 'online', obs, null);
  return jsonb_build_object('ok', true);
end $$;
grant execute on function agendar_sessao_pacote(uuid, uuid, date, text, text, text, text) to anon, authenticated;

create or replace function pacote_publico(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v pacotes_paciente; c clinicas; pac pacientes; usadas int; agendadas int;
begin
  select * into v from pacotes_paciente where id = p_id;
  if not found then return null; end if;
  select * into c from clinicas where id = v.clinica_id and ativo;
  if not found then return null; end if;
  select * into pac from pacientes where id = v.paciente_id;
  select count(*) filter (where a.status = 'atendido' or (coalesce(c.falta_desconta, false) and a.status = 'faltou')),
         count(*) filter (where a.status in ('agendado', 'confirmado', 'solicitado'))
    into usadas, agendadas from agendamentos a where a.pacote_paciente_id = v.id;
  usadas := usadas + coalesce(v.sessoes_anteriores, 0);
  return jsonb_build_object('servico_id', v.servico_id,
    'nome', v.nome, 'sessoes_total', v.sessoes_total, 'usadas', usadas, 'agendadas', agendadas,
    'restantes', greatest(v.sessoes_total - usadas, 0), 'validade', v.validade, 'data_compra', v.data_compra,
    'cancelado', v.cancelado, 'tem_endereco', (nullif(pac.rua, '') is not null and nullif(pac.numero, '') is not null), 'paciente', split_part(coalesce(pac.nome, ''), ' ', 1),
    'sessoes', (select coalesce(jsonb_agg(jsonb_build_object('data', a.data, 'hora', to_char(a.hora, 'HH24:MI'), 'status', a.status)
                  order by a.data, a.hora), '[]'::jsonb)
                from agendamentos a where a.pacote_paciente_id = v.id and a.status <> 'cancelado'),
    'clinica', jsonb_build_object('nome', c.nome, 'slogan', c.slogan, 'logo_url', c.logo_url, 'whatsapp', c.whatsapp,
      'instagram', c.instagram, 'apelido', c.apelido, 'online_ativo', c.online_ativo, 'tipo', c.tipo, 'vocabulario', c.vocabulario,
      'cor_primaria', c.cor_primaria, 'cor_secundaria', c.cor_secundaria, 'cor_clara', c.cor_clara, 'cor_fundo', c.cor_fundo,
      'cor_texto', c.cor_texto, 'cor_destaque', c.cor_destaque, 'cor_destaque2', c.cor_destaque2,
      'fonte_titulo', c.fonte_titulo, 'fonte_texto', c.fonte_texto));
end $$;
grant execute on function pacote_publico(uuid) to anon, authenticated;


-- ===== tema_spa.sql =====
-- Tema "Spa" da página pública de agendamento (relaxante, tons de areia/terra/sálvia)
alter table clinicas add column if not exists tema_publico text;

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
    'tipo', c.tipo, 'vocabulario', c.vocabulario, 'tema_publico', c.tema_publico,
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

update clinicas set tema_publico = 'spa' where apelido = 'patricia-castro';
