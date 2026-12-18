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
