# Manual técnico — Gestão Clínica

## O que cada arquivo faz
| Arquivo | Função |
|---|---|
| `index.html` | Login e tela inicial (menu) |
| `configuracoes.html` | Nome, logo, cores, fontes, tipos de atendimento e contatos, com prévia ao vivo |
| `agenda.html` | Agenda por dia e semana: status, conflitos, lembrete por WhatsApp, bloqueios |
| `ficha.html` | Ficha clínica: anamnese, avaliação, plano e evolução por modelos; fotos privadas; correção com histórico |
| `modelos.html` | Editor dos modelos de ficha (perguntas, tipos, opções, ordem), com prévia |
| `financeiro.html` | Recebimentos, a receber, atrasados, resumo por forma de pagamento |
| `recibo.html` | Recibo para imprimir ou salvar em PDF |
| `pacotes.html` | Pacotes: catálogo, venda (com recebimento), sessões usadas/agendadas/restantes, alertas |
| `agendar.html` | Página PÚBLICA de agendamento online (`agendar.html?c=apelido-da-clinica`) |
| `termos.html` | Termos do paciente: assinatura com o dedo, revogação da imagem, modelos de termo |
| `termo.html` | Termo assinado para imprimir ou salvar em PDF |
| `admin.html` | Painel do administrador: clínicas, módulos, pausar, entrar para suporte, nova clínica |
| `equipe.html` | Equipe da clínica: perfis, ativar/desativar, convites |
| `cadastro.html` | Página em que o convidado cria a própria senha |
| `relatorios.html` | Relatórios: faturamento, atendimentos, faltas, ticket médio, serviços, origem, pacientes para retorno |
| `prontuario.html` | Prontuário para imprimir/PDF (completo ou por tipo e período, com ou sem fotos) |
| `antes-depois.html` | Comparativo de fotos antes e depois |
| `lembretes.html` | Central de lembretes: confirmação de amanhã/hoje, aniversários, retorno; textos editáveis |
| `pacientes.html` | Cadastro de pacientes: busca, resumo com WhatsApp e mapa, CEP automático |
| `servicos.html` | Serviços por categoria: duração, preço por modalidade, ativar/desativar |
| `estilo.css` | Visual de todas as telas. As cores vêm da clínica, não daqui |
| `comum.js` | Funções de todas as telas: login, carregar/salvar clínica, aplicar a marca, avisos |
| `config.js` | Endereço e chave pública do Supabase |
| `tudo.sql` | **Todas as partes do banco juntas, na ordem** (mais fácil: rode só este; pode repetir) |
| `banco.sql` | Parte 1: clínicas, usuários, segurança (RLS) e a clínica piloto |
| `servicos.sql` | Parte 2: categorias e serviços (rodar depois do banco.sql) |
| `pacientes.sql` | Parte 3: pacientes |
| `agenda.sql` | Parte 4: horários, agendamentos e bloqueios |
| `ficha.sql` | Parte 5: modelos de ficha, registros, fotos privadas, auditoria |
| `financeiro.sql` | Parte 6: recebimentos e dados do recibo |
| `pacotes.sql` | Parte 7: pacotes e sessões |
| `online.sql` | Parte 8: agendamento online (funções públicas seguras) |
| `termos.sql` | Parte 9: termos assinados e modelos de termo |
| `contrato.sql` | Parte 10: contrato de pacote (tipo contrato, assinatura das duas partes) |
| `admin.sql` | Parte 11: convites, equipe e funções do administrador |
| `lembretes.sql` | Parte 12: textos das mensagens e registro de envios |
| `notafiscal.sql` | Parte 13: dados fiscais da clínica e número/link da nota no recebimento |
| `usuarios.sql` | Liga os logins à clínica piloto |
| `manifest.json`, `sw.js`, `icone-*.png` | Deixam o site instalável no celular |

## Como a personalização funciona
1. Nome, logo, cores e fontes ficam na tabela `clinicas`.
2. Ao abrir, `aplicarMarca()` lê esses dados e troca as variáveis do CSS (`--cor-primaria` etc.).
3. A cor do texto em cima dos botões (branco ou escuro) é escolhida sozinha por `corTextoSobre()`.
4. Para um cliente novo: nova linha em `clinicas`. Nenhum código muda.

## Modo demonstração
Com o `config.js` vazio, o app funciona sem banco e guarda tudo só no navegador. Serve para testar telas.

## Ligar ao Supabase (uma vez)
1. Criar o projeto no Supabase.
2. SQL Editor → colar `banco.sql` → Run.
3. Authentication → Users → Add user: criar o seu login e o da Patrícia.
4. Rodar o bloco 7 do `banco.sql` com os e-mails certos.
5. Preencher `config.js` com a URL e a chave pública (Project Settings → API).
6. Subir os arquivos no GitHub e publicar no GitHub Pages.

## Publicar uma mudança
1. Testar no ambiente de teste.
2. Nos arquivos `.html`, aumentar o número em `?v=` (ex.: `?v=23`) e, em `sw.js`, aumentar a `VERSAO` (ex.: `clinica-v2`) para os celulares baixarem a versão nova.
3. Subir os arquivos alterados no GitHub.
4. Anotar em `MUDANCAS.md`: data, o que mudou e por quê.

## O cliente quer… então mexa em…
| Pedido | Onde |
|---|---|
| Trocar nome, logo, cores, fontes ou contatos | Tela Configurações (sem código) |
| Nova paleta pronta | `configuracoes.html`, lista `PALETAS` |
| Nova fonte na lista | `comum.js`, lista `FONTES` |
| Endereço do link de agendamento online | `comum.js`, constante `ENDERECO_PUBLICO` |
| Nome no rodapé "Desenvolvido por" | `comum.js`, constante `DESENVOLVEDOR` |
| Nome e ícone do app instalado | `manifest.json` e `icone-*.png` |

## Cliente novo (passo a passo)
1. Painel do administrador → **+ Nova clínica** (nome, apelido, cor, copiar modelos de outra clínica).
2. Na clínica criada → **Entrar nesta clínica**.
3. **Configurações**: logo, cores, horários, contatos, dados do recibo, agendamento online.
4. **Equipe** → convidar a dona (perfil Dona). Enviar o link pelo WhatsApp.
5. **Painel do administrador** → marcar os módulos contratados.
6. Para voltar à sua clínica: Painel → clínica → Entrar nesta clínica.

## Exportar dados (LGPD)
- Um paciente: Pacientes → paciente → "Exportar dados do paciente (LGPD)" (só a dona). Gera um arquivo JSON.
- Clínica inteira: Configurações → Exportar dados → planilha de pacientes (CSV) ou tudo (JSON).
- Os arquivos de foto ficam no Supabase Storage (pasta privada "fotos"); entregar à parte se pedirem.

## WhatsApp automático (futuro)
Hoje o envio é em um toque (abre o WhatsApp com a mensagem pronta). Para enviar sozinho, sem tocar:
1. Contratar um serviço de envio: API oficial do WhatsApp (Meta Cloud API, paga por conversa) ou um intermediário (Z-API, Twilio).
2. Criar uma Edge Function no Supabase que lê os atendimentos de amanhã e chama a API.
3. Agendar a função com pg_cron (ex.: todo dia às 18h) e registrar em lembretes_enviados.

## Nota fiscal (NFS-e)
- Etapa 1 (pronta): Configurações → Nota fiscal (emissor, CPBS, código, alíquota). No recebimento pago → "Emitir nota fiscal":
  copiar os dados, abrir o emissor, emitir e registrar número/link.
- Etapa 2 (depois, com a contadora): emissão automática por API (Emissor Nacional direto com certificado A1,
  ou um intermediário como Focus NFe/NFE.io), via Edge Function do Supabase.
