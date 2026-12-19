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
