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
