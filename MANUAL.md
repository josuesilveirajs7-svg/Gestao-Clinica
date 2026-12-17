# Manual técnico — JP Sistemas (agenda e gestão)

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
| `admin.html` | Painel do administrador: empresas clientes, tipo de negócio, módulos, pausar, entrar para suporte |
| `loja.html` | Vitrine pública da loja: produtos, carrinho, Pix com QR, acompanhar pedido (`loja.html?c=apelido`) |
| `produtos.html` | Produtos, fotos, variações, preços, estoque e categorias |
| `pedidos.html` | Pedidos da loja: confirmar, Pix recebido, saiu/pronto, entregue, cancelar (estoque volta), imprimir |
| `loja.sql` | Tabelas e funções da loja online |
| `seguranca.sql` | Bloqueia funções internas para visitantes, limpa textos da página pública e limita pedidos por hora |
| `vercel.json` | Cabeçalhos de segurança do site (HTTPS obrigatório, proteção contra clickjacking e scripts de fora) |
| `conheca.html` | Página de vendas: recursos, prints, preços (no topo do script) e botões da demonstração |
| `nova-senha.html` | Criar nova senha pelo link do e-mail "Esqueci minha senha" |
| `termos-uso.html` | Termos de uso e política de privacidade (página pública). Mudou o texto? Troque `TERMOS_VERSAO` no comum.js e a dona aceita de novo |
| `aceite.sql` | Guarda a versão, a data e quem aceitou os termos |
| `negocio.sql` | Tipo de negócio, palavras das telas e modelos prontos para salão |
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
2. Nos arquivos `.html`, aumentar o número em `?v=` (ex.: `?v=24`) e, em `sw.js`, aumentar a `VERSAO` (ex.: `clinica-v2`) para os celulares baixarem a versão nova.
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

## Cliente novo (passo a passo, sem programar)
Serve para clínica, estética, salão, barbearia, esmalteria ou outro negócio de atendimento com hora marcada.

**Uma vez só:** rode `negocio.sql` no SQL Editor do Supabase (ou `tudo.sql`, que já inclui).

1. **Painel do administrador → + Nova empresa**
   - Nome, apelido do link (ex.: `salao-bella`), WhatsApp, cor principal.
   - **Tipo de negócio**: Clínica/saúde, Estética, Salão/barbearia/esmalteria ou Outro.
   - Salão: deixe marcado **Instalar modelos prontos** (6 fichas: cliente, diagnóstico capilar, cronograma, cabelo, unhas, barbearia; termo de química; autorização de imagem; 10 serviços sem preço).
   - Clínica ou estética: em **Copiar modelos de** escolha a Patrícia Castro (fichas e termos de fisio e estética).
2. Na empresa criada → **Entrar nesta empresa**.
3. **Configurações**:
   - Identidade (nome, frase, logo), cores, fontes, horários, contatos, dados do recibo.
   - **Tipo de negócio e palavras**: confira as palavras. Ex.: salão usa "cliente", "salão", "ficha", "histórico". Pode trocar qualquer uma (ex.: "barbearia", feminina). Ao salvar, as telas recarregam com as palavras novas.
   - Agendamento online: ligue e copie o link.
4. **Serviços**: ajuste nomes, tempos e preços.
5. **Modelos de ficha** e **Termos**: revise com a dona; dá para editar tudo na tela.
6. **Equipe** → convidar a dona (perfil Dona). Mande o link pelo WhatsApp; ela cria a própria senha.
7. **Painel do administrador** → marque só os módulos contratados (ex.: salão sem Nota fiscal).
8. Para voltar à sua: Painel → Patrícia Castro → Entrar nesta empresa.

**O que muda com o tipo:** só as palavras das telas, recibos e documentos impressos, e os modelos instalados. Agenda, pacotes, financeiro, relatórios e lembretes funcionam igual para todos. O painel do administrador continua com as palavras originais.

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

## Demonstração para interessados
- Clínica: `https://jpsistemas.vercel.app/?demo=clinica` · Salão: `https://jpsistemas.vercel.app/?demo=salao`
- Dados fictícios, ficam só no aparelho de quem abriu. "Sair da demonstração" apaga tudo e volta ao login normal.
- O agendamento online também funciona na demonstração (abra pelo menu ou por agendar.html depois de entrar na demo).

## Página de vendas
- `https://jpsistemas.vercel.app/conheca.html`
- Preços: edite a lista `PRECOS` no fim do conheca.html. WhatsApp: preencha `WHATSAPP_JP` no comum.js.

## Vender a JP Loja (lojas de suplementos, cosméticos...)
1. Uma vez só: rode `loja.sql` no Supabase (ou `tudo.sql`).
2. Painel do administrador → + Nova empresa → Tipo de negócio **Loja (venda de produtos)**.
3. Entre na empresa → Configurações: logo, cores e a parte **Loja online** (Pix, entrega, bairros e frete, retirada, cartão/dinheiro, pedido mínimo, cupons). Marque "Loja aberta" e salve.
4. Produtos → cadastre com fotos, preço, promoção, variações (sabor, tamanho, cor) e estoque.
5. Equipe → convide a dona. Divulgue o link `jpsistemas.vercel.app/loja.html?c=apelido`.
- Pix: o cliente paga pelo QR ou copia e cola e manda o comprovante no WhatsApp; a loja toca em "Pix recebido".
- Cartão e dinheiro: pagos na entrega ou na retirada; ao marcar "entregue", o pedido fica pago.
- Cancelar um pedido devolve o estoque. Demonstração: `jpsistemas.vercel.app/?demo=loja`.
