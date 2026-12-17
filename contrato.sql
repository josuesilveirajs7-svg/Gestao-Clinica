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
