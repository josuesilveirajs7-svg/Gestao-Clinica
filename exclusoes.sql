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
