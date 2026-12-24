// =====================================================================
// comum.js — Funções usadas em todas as telas
// (conexão com o banco, login, marca da clínica, avisos)
// =====================================================================

// Marca de quem desenvolveu o sistema (aparece no rodapé). Mude aqui se trocar o nome.
const DESENVOLVEDOR = "JP Sistemas";

// Endereço oficial do sistema (usado no link de agendamento online).
// Vazio = usa o endereço em que o app foi aberto.
const ENDERECO_PUBLICO = "https://jpsistemas.vercel.app/";

// Modo demonstração: liga sozinho quando o config.js está vazio,
// ou pelo link de demonstração: ?demo=clinica ou ?demo=salao.
// Os dados são fictícios e ficam só no navegador de quem abriu.
(() => {
  const d = new URLSearchParams(location.search).get("demo");
  if (!d) return;
  Object.keys(localStorage).filter((k) => k.startsWith("demo_") || k.startsWith("pedidos_vistos_demo")).forEach((k) => localStorage.removeItem(k));
  localStorage.setItem("modo_demo", ["salao", "loja", "barbearia", "unhas", "dermato"].includes(d) ? d : "clinica");
  localStorage.setItem("demo_perfil", "dono");
})();
const DEMO_LINK = localStorage.getItem("modo_demo");
const MODO_DEMO = !SUPABASE_URL || !SUPABASE_CHAVE || !!DEMO_LINK;

// Conexão com o Supabase (só existe fora do modo demonstração)
const banco = MODO_DEMO || typeof supabase === "undefined" ? null : supabase.createClient(SUPABASE_URL, SUPABASE_CHAVE);

// Empresas fictícias usadas na demonstração
const CLINICA_DEMO = {
  id: "demo", tipo: "clinica",
  nome: "Clínica Bem Viver",
  apelido: "bem-viver",
  slogan: "Fisioterapia e estética no conforto da sua casa",
  logo_url: "",
  cor_primaria: "#004AAD",
  cor_secundaria: "#042C60",
  cor_clara: "#CADFFE",
  cor_fundo: "#F8F8F8",
  cor_texto: "#0F2427",
  cor_destaque: "#FF8A5B",
  cor_destaque2: "#FFC857",
  fonte_titulo: "Fraunces",
  fonte_texto: "Open Sans",
  whatsapp: "(85) 90000-0000",
  instagram: "@bemviver.exemplo",
  email: "contato@exemplo.com",
  endereco: "",
  registro: "Crefito-0 000000-F",
  modalidades: ["clinica", "domicilio"],
  horarios: { 1: ["08:00", "18:00"], 2: ["08:00", "18:00"], 3: ["08:00", "18:00"],
              4: ["08:00", "18:00"], 5: ["08:00", "18:00"], 6: ["08:00", "12:00"] },
  intervalo_min: 30,
  documento: "",
  cidade: "Fortaleza",
  assinatura_url: "",
  responsavel: "Ana Lima",
  falta_desconta: false,
  aviso_falta_h: 24,
  online_ativo: true, online_mostrar_preco: true, online_dias: 30,
  loja: { pix_chave: "pix@exemplo.com", pix_tipo: "email", pix_nome: "Bem Viver", pix_cidade: "Fortaleza" },
  endereco: "Av. Exemplo, 500 – Aldeota, Fortaleza",
  sobre: { titulo: "Quem sou eu", texto: "Sou fisioterapeuta há 8 anos e atendo com carinho e pontualidade, na clínica ou no conforto da sua casa.\nTrabalho com reabilitação, dores na coluna e pós-operatório, além de tratamentos estéticos como drenagem linfática." }
};
const SALAO_DEMO = {
  ...CLINICA_DEMO, tipo: "salao",
  nome: "Studio Bella", apelido: "studio-bella", slogan: "Cabelo, unhas e barba com hora marcada",
  cor_primaria: "#4A4E57", cor_secundaria: "#24272D", cor_clara: "#E8E6E1", cor_fundo: "#F7F6F3",
  cor_texto: "#1F2125", cor_destaque: "#B89B72", cor_destaque2: "#D8C3A0",
  fonte_titulo: "Playfair Display", fonte_texto: "Poppins",
  instagram: "@studiobella.exemplo", registro: "", responsavel: "Bella Souza", modalidades: ["clinica"],
  horarios: { 2: ["09:00", "19:00"], 3: ["09:00", "19:00"], 4: ["09:00", "19:00"], 5: ["09:00", "20:00"], 6: ["08:00", "18:00"] },
  intervalo_min: 0
};
const LOJA_DEMO = {
  ...CLINICA_DEMO, tipo: "loja",
  nome: "Forte Suplementos", apelido: "forte-suplementos", slogan: "Suplementos originais com entrega rápida em Fortaleza",
  cor_primaria: "#2E7D32", cor_secundaria: "#14231A", cor_clara: "#DCEFD8", cor_fundo: "#F5F7F4",
  cor_texto: "#14231A", cor_destaque: "#F2A93B", cor_destaque2: "#F7D38A",
  fonte_titulo: "Poppins", fonte_texto: "Inter", instagram: "@fortesuplementos.exemplo", registro: "", responsavel: "Rafa Costa",
  modalidades: ["clinica"],
  loja: { ativa: true, pix_chave: "pix@exemplo.com", pix_tipo: "email", pix_nome: "Forte Suplementos", pix_cidade: "Fortaleza",
    entrega: true, retirada: true, endereco_retirada: "Av. Exemplo, 1000 – Aldeota (seg a sáb, 9h às 19h)",
    bairros: [{ nome: "Aldeota", valor: 8 }, { nome: "Meireles", valor: 8 }, { nome: "Cocó", valor: 10 }, { nome: "Fátima", valor: 10 }, { nome: "Messejana", valor: 15 }],
    frete_padrao: 18, frete_gratis_acima: 250, pedido_minimo: 30, aceita_cartao: true, aceita_dinheiro: true,
    prazo_entrega: "no mesmo dia para pedidos até 16h", mensagem: "Cupom BEMVINDO: 10% na primeira compra" }
};
const EMPRESA_DEMO = () => (DEMOS[DEMO_LINK]?.empresa || (DEMO_LINK === "salao" ? SALAO_DEMO : DEMO_LINK === "loja" ? LOJA_DEMO : CLINICA_DEMO));

// Marca da JP Sistemas: aparece no login, antes de saber de qual empresa é a pessoa
const MARCA_JP = {
  id: "jp", nome: "JP Sistemas", slogan: "Agenda e gestão para o seu negócio", logo_url: "icone-512.png",
  cor_primaria: "#1A1D23", cor_secundaria: "#0A0B0D", cor_clara: "#DCE7FF", cor_fundo: "#F4F5F7",
  cor_texto: "#111317", cor_destaque: "#5B9BFF", cor_destaque2: "#9CC2FF",
  fonte_titulo: "Poppins", fonte_texto: "Inter"
};

// WhatsApp da JP Sistemas para vendas e suporte (só números com DDD, ex.: "85999998888").
// Vazio = a página de vendas esconde o botão de WhatsApp.
const WHATSAPP_JP = "85921980418";

// Versão dos termos de uso (termos-uso.html). Mudou o texto? Mude aqui e a dona aceita de novo.
const TERMOS_VERSAO = "1.0 de 17/12/2026";

// Fontes que podem ser escolhidas nas configurações
const FONTES = ["Fraunces", "Open Sans", "Playfair Display", "Cormorant Garamond", "Lora",
                "Montserrat", "Poppins", "Nunito", "Raleway", "Inter", "Quicksand"];

// ---------------------------------------------------------------------
// LOGIN
// ---------------------------------------------------------------------

// Devolve { nome, perfil, clinica_id } do usuário logado, ou null.
// Guarda o resultado para não consultar o banco toda hora.
let usuarioGuardado = null;
async function usuarioAtual() {
  if (usuarioGuardado) return usuarioGuardado;
  if (MODO_DEMO) return (usuarioGuardado = { nome: EMPRESA_DEMO().responsavel, perfil: localStorage.getItem("demo_perfil") || "dono", clinica_id: "demo", email: "demo@exemplo.com" });
  const { data } = await banco.auth.getUser();
  if (!data.user) return null;
  let { data: u, error } = await banco.from("usuarios").select("*").eq("id", data.user.id).maybeSingle();
  // Login novo sem cadastro: tenta usar um convite pendente para o e-mail
  if (!u) {
    const { data: aceitou } = await banco.rpc("aceitar_convite");
    if (aceitou) ({ data: u } = await banco.from("usuarios").select("*").eq("id", data.user.id).maybeSingle());
  }
  if (u && u.ativo === false) {
    mostrarAviso("Seu acesso foi desativado. Fale com a clínica.", "erro");
    await banco.auth.signOut();
    return null;
  }
  if (!u) {
    // Login válido, mas sem cadastro na tabela usuarios
    mostrarAviso("Login sem clínica ligada. Fale com o administrador.", "erro");
    console.error("usuarios:", error);
    await banco.auth.signOut();
    return null;
  }
  usuarioGuardado = u;
  return u;
}

// Usada no topo de cada tela protegida: se não estiver logado, volta ao login.
async function exigirLogin() {
  const u = await usuarioAtual();
  if (!u) { location.href = "index.html"; return null; }
  // Clínica pausada: só o administrador do sistema continua entrando
  if (!MODO_DEMO && u.perfil !== "admin_sistema") {
    const { data: c } = await banco.from("clinicas").select("ativo").eq("id", u.clinica_id).maybeSingle();
    if (c && c.ativo === false) {
      document.body.innerHTML = `<main class="conteudo"><div class="cartao"><h2>Acesso pausado</h2>
        <p>O acesso desta clínica está pausado. Fale com o suporte do sistema.</p>
        <button type="button" onclick="sair()">Sair</button></div></main>`;
      return null;
    }
  }
  return u;
}

// Módulo ligado para a clínica? (módulo que não aparece na lista conta como ligado)
function moduloAtivo(clinica, chave) {
  return (clinica?.modulos || {})[chave] !== false;
}
const MODULOS = {
  agenda: "Agenda", pacientes: "Pacientes", servicos: "Serviços", ficha: "Ficha clínica", pacotes: "Pacotes",
  financeiro: "Financeiro", termos: "Termos e contratos", online: "Agendamento online", relatorios: "Relatórios",
  lembretes: "Lembretes WhatsApp", nota_fiscal: "Nota fiscal"
};

async function entrar(email, senha) {
  const { error } = await banco.auth.signInWithPassword({ email, password: senha });
  if (error) {
    // Mostra o motivo real, em português quando conhecido
    const motivos = {
      "Invalid login credentials": "E-mail ou senha incorretos.",
      "Email not confirmed": "E-mail ainda não confirmado no Supabase."
    };
    throw new Error(motivos[error.message] || "Erro ao entrar: " + error.message);
  }
}

async function sair() {
  if (DEMO_LINK) { // sair da demonstração apaga os dados fictícios deste aparelho
    Object.keys(localStorage).filter((k) => k.startsWith("demo_") || k === "modo_demo").forEach((k) => localStorage.removeItem(k));
  } else if (!MODO_DEMO) await banco.auth.signOut();
  location.href = "index.html";
}

// ---------------------------------------------------------------------
// CLÍNICA (dados e marca)
// ---------------------------------------------------------------------

// Busca os dados da clínica do usuário logado.
async function carregarClinica() {
  if (MODO_DEMO) {
    const salvo = localStorage.getItem("demo_clinica");
    return salvo ? { ...EMPRESA_DEMO(), ...JSON.parse(salvo) } : { ...EMPRESA_DEMO() };
  }
  const u = await usuarioAtual();
  const { data, error } = await banco.from("clinicas").select("*").eq("id", u.clinica_id).single();
  if (error) throw error;
  return data;
}

// Salva as alterações da clínica (nome, cores, contatos...).
async function salvarClinica(id, dados) {
  if (MODO_DEMO) {
    localStorage.setItem("demo_clinica", JSON.stringify(dados));
    return;
  }
  const { error } = await banco.from("clinicas").update(dados).eq("id", id);
  if (error) throw error;
}

// Corta as bordas vazias (brancas ou transparentes) da logo e centraliza num
// quadrado, com uma margem pequena. Assim a marca aparece maior nos círculos e
// quadrados do sistema. SVG e imagens sem borda voltam como estão.
async function recortarLogo(arquivo) {
  if (!arquivo || /svg/.test(arquivo.type || "")) return arquivo;
  try {
    const img = await createImageBitmap(arquivo);
    const W = img.width, H = img.height;
    const c = document.createElement("canvas"); c.width = W; c.height = H;
    const ctx = c.getContext("2d", { willReadFrequently: true });
    ctx.drawImage(img, 0, 0);
    const d = ctx.getImageData(0, 0, W, H).data;
    let x0 = W, y0 = H, x1 = -1, y1 = -1;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = (y * W + x) * 4;
      const vazio = d[i + 3] < 25 || (d[i] > 238 && d[i + 1] > 238 && d[i + 2] > 238);
      if (!vazio) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    }
    if (x1 < 0) return arquivo;
    const w = x1 - x0 + 1, h = y1 - y0 + 1;
    if (w > W * 0.9 && h > H * 0.9) return arquivo;            // já ocupa quase tudo
    const lado = Math.round(Math.max(w, h) * 1.12);            // 6% de margem de cada lado
    const saida = Math.min(lado, 600), k = saida / lado;
    const o = document.createElement("canvas"); o.width = o.height = saida;
    const octx = o.getContext("2d");
    const temTransparencia = (() => { for (let i = 3; i < d.length; i += 40) if (d[i] < 250) return true; return false; })();
    if (!temTransparencia) { octx.fillStyle = "#fff"; octx.fillRect(0, 0, saida, saida); }
    octx.imageSmoothingQuality = "high";
    octx.drawImage(c, x0, y0, w, h, (saida - w * k) / 2, (saida - h * k) / 2, w * k, h * k);
    const blob = await new Promise((ok) => o.toBlob(ok, "image/png"));
    return blob ? new File([blob], "logo.png", { type: "image/png" }) : arquivo;
  } catch (e) { console.warn("Não foi possível recortar a logo:", e); return arquivo; }
}

// Logo já enviada com borda branca: o sistema mostra uma versão recortada,
// feita no próprio aparelho e guardada para as próximas vezes.
const logosRecortadas = {};
function logoMostrada(url) {
  if (logosRecortadas[url]) return logosRecortadas[url];
  try { const g = localStorage.getItem("logo_cortada:" + url); if (g) return (logosRecortadas[url] = g); } catch {}
  return url;
}
async function prepararLogo(url) {
  if (logosRecortadas[url] || /^data:|\.svg(\?|$)/i.test(url)) return;
  logosRecortadas[url] = url; // evita fazer duas vezes
  try {
    const blob = await (await fetch(url, { mode: "cors" })).blob();
    const cortada = await recortarLogo(new File([blob], "logo", { type: blob.type || "image/png" }));
    if (cortada === blob || !cortada || cortada.size === blob.size) return;
    const dados = await new Promise((ok) => { const l = new FileReader(); l.onload = () => ok(l.result); l.readAsDataURL(cortada); });
    logosRecortadas[url] = dados;
    try { localStorage.setItem("logo_cortada:" + url, dados); } catch {}
    document.querySelectorAll(`img[src="${url}"]`).forEach((img) => (img.src = dados));
  } catch (e) { /* sem acesso à imagem: fica a original */ }
}

// Envia a logo para o Storage e devolve o link dela.
async function enviarLogo(clinicaId, arquivo) {
  if (MODO_DEMO) {
    // No modo demonstração a imagem é guardada no próprio navegador
    return await new Promise((ok) => {
      const leitor = new FileReader();
      leitor.onload = () => ok(leitor.result);
      leitor.readAsDataURL(arquivo);
    });
  }
  const extensao = arquivo.name.split(".").pop().toLowerCase();
  const caminho = `${clinicaId}/logo-${Date.now()}.${extensao}`;
  const { error } = await banco.storage.from("logos").upload(caminho, arquivo, { contentType: arquivo.type || undefined });
  if (error) throw error;
  return banco.storage.from("logos").getPublicUrl(caminho).data.publicUrl;
}

// Escolhe texto branco ou escuro para ficar legível sobre uma cor.
function corTextoSobre(hex) {
  const n = parseInt(hex.replace("#", ""), 16);
  const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
  const luz = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  return luz > 0.6 ? "#14202B" : "#FFFFFF";
}

// Carrega as fontes escolhidas no Google Fonts.
function carregarFontes(titulo, texto) {
  const familias = [...new Set([titulo, texto])]
    .map((f) => "family=" + f.replace(/ /g, "+") + ":wght@400;600;700").join("&");
  let link = document.getElementById("fontes-marca");
  if (!link) {
    link = document.createElement("link");
    link.id = "fontes-marca";
    link.rel = "stylesheet";
    document.head.appendChild(link);
  }
  link.href = `https://fonts.googleapis.com/css2?${familias}&display=swap`;
}

// Iniciais para usar quando a clínica ainda não tem logo (ex.: "PC").
function iniciais(nome) {
  return (nome || "?").split(" ").filter((p) => p.length > 2).slice(0, 2)
    .map((p) => p[0]).join("").toUpperCase() || "?";
}

// Aplica a marca na tela: cores, fontes, nome e logo.
// Elementos com data-marca="nome" recebem o nome; data-marca="logo" recebem a logo.
function aplicarMarca(c, alvo = document.documentElement) {
  const s = alvo.style;
  s.setProperty("--cor-primaria", c.cor_primaria);
  s.setProperty("--cor-secundaria", c.cor_secundaria);
  s.setProperty("--cor-clara", c.cor_clara);
  s.setProperty("--cor-fundo", c.cor_fundo);
  s.setProperty("--cor-texto", c.cor_texto);
  s.setProperty("--cor-destaque", c.cor_destaque);
  s.setProperty("--cor-destaque2", c.cor_destaque2);
  s.setProperty("--sobre-primaria", corTextoSobre(c.cor_primaria));
  s.setProperty("--sobre-secundaria", corTextoSobre(c.cor_secundaria));
  s.setProperty("--fonte-titulo", `"${c.fonte_titulo}", Georgia, serif`);
  s.setProperty("--fonte-texto", `"${c.fonte_texto}", Arial, sans-serif`);
  carregarFontes(c.fonte_titulo, c.fonte_texto);

  const raiz = alvo === document.documentElement ? document : alvo;
  raiz.querySelectorAll('[data-marca="nome"]').forEach((el) => (el.textContent = c.nome));
  raiz.querySelectorAll('[data-marca="slogan"]').forEach((el) => (el.textContent = c.slogan || ""));
  raiz.querySelectorAll('[data-marca="logo"]').forEach((el) => {
    el.innerHTML = c.logo_url
      ? `<img src="${escapar(logoMostrada(c.logo_url))}" alt="Logo ${escapar(c.nome)}">`
      : `<span class="logo-iniciais">${iniciais(c.nome)}</span>`;
    if (c.logo_url) prepararLogo(c.logo_url);
  });

  if (alvo === document.documentElement) {
    document.querySelector('meta[name="theme-color"]')?.setAttribute("content", c.cor_secundaria);
    if (c.id === "jp") return; // marca da JP: não guarda nem troca palavras
    // Guarda a marca para a tela de login já abrir com a cara da clínica
    localStorage.setItem("ultima_marca", JSON.stringify(c));
    montarMoldura(c);
    vigiarPedidos(c);
    aplicarPalavras(c);
  }
}

// Marca guardada do último acesso (usada antes do login).
function ultimaMarca() {
  const salvo = localStorage.getItem("ultima_marca");
  return salvo ? JSON.parse(salvo) : CLINICA_DEMO;
}

// ---------------------------------------------------------------------
// DADOS GENÉRICOS (servem para qualquer tabela: servicos, categorias...)
// ---------------------------------------------------------------------

// Dados de exemplo usados só no modo demonstração
const HOJE_DEMO = (() => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; })();
function somarDiasDemo(n) { const d = new Date(); d.setDate(d.getDate() + n); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; }
const DEMO_DADOS = {
  agendamentos: [
    { id: "a1", paciente_id: "p1", servico_id: "s1", data: HOJE_DEMO, hora: "13:00", duracao_min: 60, modalidade: "domicilio", preco: 180, status: "confirmado" },
    { id: "a2", paciente_id: "p2", servico_id: "s3", data: HOJE_DEMO, hora: "15:00", duracao_min: 60, modalidade: "domicilio", preco: null, status: "agendado" },
    { id: "a3", paciente_id: "p2", servico_id: "s2", data: somarDiasDemo(1), hora: "10:00", duracao_min: 60, modalidade: "clinica", preco: 110, status: "solicitado", origem: "online" },
    { id: "a9", paciente_id: "p2", servico_id: "s3", data: HOJE_DEMO, hora: "08:00", duracao_min: 60, modalidade: "domicilio", preco: null, status: "atendido", pacote_paciente_id: "pp1" }
  ],
  bloqueios: [],
  registros: [],
  fotos: [],
  termos_assinados: [],
  modelos_termo: [
    { id: "t1", nome: "Termo de Consentimento Livre e Esclarecido (TCLE)", tipo: "consentimento", ordem: 1, ativo: true,
      texto: "Eu, {paciente}, CPF {cpf}, declaro que fui informado(a) por {profissional}, {registro}, sobre os procedimentos indicados, seus objetivos, riscos e alternativas, e que não há garantia de resultado.\n\nAutorizo o registro das informações no prontuário, mantido em sigilo conforme a LGPD.\n\n{cidade}, {data}." },
    { id: "t2", nome: "Autorização de uso de imagem", tipo: "imagem", ordem: 2, ativo: true,
      texto: "Eu, {paciente}, CPF {cpf}, autorizo {profissional}, {registro}, a registrar fotos e vídeos das regiões tratadas, conforme a opção escolhida abaixo. Posso revogar esta autorização a qualquer momento.\n\n{cidade}, {data}." },
    { id: "t3", nome: "Contrato de prestação de serviços – Pacote", tipo: "contrato", ordem: 3, ativo: true,
      texto: "CONTRATANTE: {paciente}, CPF {cpf}, residente em {endereco}.\nCONTRATADA: {profissional}, {registro}.\n\n1. OBJETO: pacote {pacote}, {sessoes} sessões de {servico}, {local}.\n2. VALOR: {valor} ({valor_extenso}), por {forma_pagamento}.\n3. VALIDADE: até {validade}.\n4. FALTAS: aviso com {aviso_horas} horas de antecedência. {regra_falta}\n\n{cidade}, {data}." }
  ],
  pacotes: [
    { id: "pc1", nome: "Pacote 10 sessões – Drenagem", servico_id: "s3", sessoes: 10, preco: 900, validade_dias: 120, ativo: true },
    { id: "pc2", nome: "Pacote 5 sessões – Fisioterapia", servico_id: "s1", sessoes: 5, preco: 800, validade_dias: 60, ativo: true }
  ],
  pacotes_paciente: [
    { id: "pp1", paciente_id: "p2", pacote_id: "pc1", nome: "Pacote 10 sessões – Drenagem", servico_id: "s3",
      sessoes_total: 10, sessoes_anteriores: 2, preco: 900, data_compra: HOJE_DEMO, validade: null, pagamento_id: "pg2", cancelado: false }
  ],
  pagamentos: [
    { id: "pg1", paciente_id: "p1", agendamento_id: "a1", descricao: "Fisioterapia traumato-ortopédica", valor: 180,
      forma: "Pix", parcelas: 1, status: "pago", vencimento: HOJE_DEMO, data_pagamento: HOJE_DEMO },
    { id: "pg2", paciente_id: "p2", descricao: "Pacote 10 sessões – drenagem", valor: 900, forma: "Cartão de crédito",
      parcelas: 3, status: "pendente", vencimento: HOJE_DEMO }
  ],
  modelos_ficha: [
    { id: "m1", tipo: "anamnese", nome: "Anamnese – Fisioterapia", ordem: 1, ativo: true, campos: [
      { id: "queixa", rotulo: "Queixa principal", tipo: "texto_longo" },
      { id: "eva", rotulo: "Dor agora (0 a 10)", tipo: "escala" },
      { id: "doencas", rotulo: "Doenças associadas", tipo: "multipla", opcoes: ["Hipertensão", "Diabetes", "Osteoporose", "Outra"] },
      { id: "atividade", rotulo: "Atividade física", tipo: "escolha", opcoes: ["Sedentário", "Ativo", "Atleta"] },
      { id: "medicamentos", rotulo: "Medicamentos em uso", tipo: "texto_longo" }] },
    { id: "m2", tipo: "avaliacao", nome: "Avaliação – Corporal", ordem: 2, ativo: true, campos: [
      { id: "peso", rotulo: "Peso", tipo: "numero", unidade: "kg" },
      { id: "t1", rotulo: "Perimetria", tipo: "titulo" },
      { id: "cintura", rotulo: "Cintura", tipo: "numero", unidade: "cm" },
      { id: "edema", rotulo: "Edema / retenção", tipo: "sim_nao" }] },
    { id: "m3", tipo: "plano", nome: "Plano de tratamento", ordem: 3, ativo: true, campos: [
      { id: "objetivos", rotulo: "Objetivos", tipo: "texto_longo" },
      { id: "sessoes", rotulo: "Número de sessões", tipo: "numero" },
      { id: "reavaliacao", rotulo: "Reavaliar em", tipo: "data" }] },
    { id: "m4", tipo: "evolucao", nome: "Evolução da sessão", ordem: 4, ativo: true, campos: [
      { id: "eva_antes", rotulo: "Dor antes (0 a 10)", tipo: "escala" },
      { id: "procedimento", rotulo: "Procedimento realizado", tipo: "texto_longo" },
      { id: "resposta", rotulo: "Reação / resposta do paciente", tipo: "texto_longo" },
      { id: "eva_depois", rotulo: "Dor depois (0 a 10)", tipo: "escala" }] }
  ],
  categorias: [
    { id: "cat1", nome: "Fisioterapia", ordem: 1 },
    { id: "cat2", nome: "Estética corporal e bem-estar", ordem: 2 },
    { id: "cat3", nome: "Estética facial", ordem: 3 },
    { id: "cat4", nome: "Upgrade", ordem: 99 }
  ],
  servicos: [
    { id: "s1", categoria_id: "cat1", aceita_upgrade: false, opcao_upgrade: false, nome: "Fisioterapia traumato-ortopédica", duracao_min: 50, modalidades: ["clinica", "domicilio"], preco_clinica: 120, preco_domicilio: 180, ativo: true },
    { id: "s2", aceita_upgrade: true, opcao_upgrade: true, categoria_id: "cat2", nome: "Massagem relaxante", duracao_min: 60, modalidades: ["clinica", "domicilio"], preco_clinica: 110, preco_domicilio: 150, ativo: true },
    { id: "s3", aceita_upgrade: true, opcao_upgrade: true, categoria_id: "cat2", nome: "Drenagem linfática", duracao_min: 60, modalidades: ["clinica", "domicilio"], preco_clinica: 100, preco_domicilio: 140, ativo: true },
    { id: "s4", aceita_upgrade: true, opcao_upgrade: false, categoria_id: "cat3", nome: "Limpeza de pele", duracao_min: 90, modalidades: ["clinica"], preco_clinica: 160, ativo: true },
    { id: "s5", aceita_upgrade: false, opcao_upgrade: false, categoria_id: "cat4", nome: "Upgrade", descricao: "Complemento para o seu atendimento.", duracao_min: 20, modalidades: ["clinica", "domicilio"], ativo: true }
  ],
  pacientes: [
    { id: "p1", nome: "Maria Exemplo da Silva", telefone: "(85) 90000-0001", data_nascimento: "1968-04-12",
      cep: "60000-000", rua: "Rua Exemplo", numero: "100", bairro: "Aldeota", cidade: "Fortaleza",
      referencia: "Prédio azul, apto 302", origem: "Indicação", ativo: true },
    { id: "p2", nome: "João Exemplo Souza", telefone: "(85) 90000-0002", data_nascimento: "1990-09-30",
      cep: "60840-000", rua: "Rua das Palmeiras", numero: "45", bairro: "Messejana", cidade: "Fortaleza", origem: "Instagram", ativo: true }
  ]
};

// Dados fictícios do salão (o que não estiver aqui vem de DEMO_DADOS)
const DEMO_SALAO = {
  categorias: [{ id: "cat1", nome: "Cabelo", ordem: 1 }, { id: "cat2", nome: "Unhas", ordem: 2 }, { id: "cat3", nome: "Barbearia", ordem: 3 }],
  servicos: [
    { id: "s1", categoria_id: "cat1", nome: "Corte feminino", duracao_min: 60, modalidades: ["clinica"], preco_clinica: 90, ativo: true },
    { id: "s2", categoria_id: "cat1", nome: "Escova", duracao_min: 45, modalidades: ["clinica"], preco_clinica: 60, ativo: true },
    { id: "s3", categoria_id: "cat1", nome: "Coloração", duracao_min: 120, modalidades: ["clinica"], preco_clinica: 180, ativo: true },
    { id: "s4", categoria_id: "cat2", nome: "Pé e mão", duracao_min: 80, modalidades: ["clinica"], preco_clinica: 70, ativo: true },
    { id: "s5", categoria_id: "cat3", nome: "Corte masculino", duracao_min: 30, modalidades: ["clinica"], preco_clinica: 45, ativo: true },
    { id: "s6", categoria_id: "cat3", nome: "Barba", duracao_min: 30, modalidades: ["clinica"], preco_clinica: 35, ativo: true }
  ],
  pacientes: [
    { id: "p1", nome: "Carla Mendes Exemplo", telefone: "(85) 90000-0011", data_nascimento: "1992-03-08", bairro: "Meireles", cidade: "Fortaleza", origem: "Instagram", ativo: true },
    { id: "p2", nome: "Rafael Lima Exemplo", telefone: "(85) 90000-0012", data_nascimento: "1988-11-21", bairro: "Aldeota", cidade: "Fortaleza", origem: "Indicação", ativo: true }
  ],
  agendamentos: [
    { id: "a1", paciente_id: "p1", servico_id: "s3", profissional_id: "pr1", data: HOJE_DEMO, hora: "14:00", duracao_min: 120, modalidade: "clinica", preco: 180, status: "confirmado" },
    { id: "a2", paciente_id: "p2", servico_id: "s5", profissional_id: "pr2", data: HOJE_DEMO, hora: "17:00", duracao_min: 30, modalidade: "clinica", preco: 45, status: "agendado" },
    { id: "a4", paciente_id: "p2", servico_id: "s6", profissional_id: "pr2", data: HOJE_DEMO, hora: "09:00", duracao_min: 30, modalidade: "clinica", preco: 35, status: "atendido" },
    { id: "a5", paciente_id: "p1", servico_id: "s2", profissional_id: "pr1", data: HOJE_DEMO, hora: "10:00", duracao_min: 45, modalidade: "clinica", preco: 60, status: "atendido" },
    { id: "a3", paciente_id: "p1", servico_id: "s4", data: somarDiasDemo(1), hora: "10:00", duracao_min: 80, modalidade: "clinica", preco: 70, status: "solicitado", origem: "online" }
  ],
  profissionais: [
    { id: "pr1", nome: "Camila Exemplo", comissao_pct: 40, ativo: true },
    { id: "pr2", nome: "Diego Exemplo", comissao_pct: 35, ativo: true }
  ],
  produtos: [
    { id: "x1", nome: "Shampoo hidratante 300 ml", marca: "Marca Exemplo", codigo: "SH01", preco: 59.9, custo: 28, fotos: [], controla_estoque: true, estoque: 8, estoque_minimo: 3, ativo: true },
    { id: "x2", nome: "Máscara capilar 250 g", marca: "Marca Exemplo", codigo: "MC01", preco: 79.9, custo: 36, fotos: [], controla_estoque: true, estoque: 2, estoque_minimo: 3, ativo: true },
    { id: "x3", nome: "Esmalte cremoso", marca: "Marca Exemplo", codigo: "ES01", preco: 12, custo: 5, fotos: [], controla_estoque: true, estoque: 20, estoque_minimo: 6, ativo: true }
  ],
  pacotes: [
    { id: "pc1", nome: "Pacote 4 escovas", servico_id: "s2", sessoes: 4, preco: 200, validade_dias: 60, ativo: true },
    { id: "pc2", nome: "Barba do mês – 4 barbas", servico_id: "s6", sessoes: 4, preco: 120, validade_dias: 35, ativo: true }
  ],
  pacotes_paciente: [
    { id: "pp1", paciente_id: "p1", pacote_id: "pc1", nome: "Pacote 4 escovas", servico_id: "s2", sessoes_total: 4, preco: 200, data_compra: HOJE_DEMO, validade: null, pagamento_id: "pg2", cancelado: false }
  ],
  pagamentos: [
    { id: "pg1", paciente_id: "p1", agendamento_id: "a1", descricao: "Coloração", valor: 180, forma: "Pix", parcelas: 1, status: "pago", vencimento: HOJE_DEMO, data_pagamento: HOJE_DEMO },
    { id: "pg2", paciente_id: "p1", descricao: "Pacote 4 escovas", valor: 200, forma: "Cartão de crédito", parcelas: 2, status: "pendente", vencimento: HOJE_DEMO }
  ],
  modelos_ficha: [
    { id: "m1", tipo: "anamnese", nome: "Ficha da cliente", ordem: 1, ativo: true, campos: [
      { id: "conheceu", rotulo: "Como conheceu o salão?", tipo: "escolha", opcoes: ["Instagram", "Indicação", "Google", "Passou na frente"] },
      { id: "alergia", rotulo: "Tem alergia a algum produto?", tipo: "sim_nao" },
      { id: "obs", rotulo: "Observações", tipo: "texto_longo" }] },
    { id: "m2", tipo: "avaliacao", nome: "Diagnóstico capilar", ordem: 2, ativo: true, campos: [
      { id: "fio", rotulo: "Tipo de fio", tipo: "escolha", opcoes: ["Liso", "Ondulado", "Cacheado", "Crespo"] },
      { id: "quimica", rotulo: "Química anterior", tipo: "multipla", opcoes: ["Nenhuma", "Coloração", "Descoloração", "Progressiva"] },
      { id: "objetivo", rotulo: "O que a cliente quer", tipo: "texto_longo" }] },
    { id: "m4", tipo: "evolucao", nome: "Atendimento – Cabelo", ordem: 4, ativo: true, campos: [
      { id: "servico", rotulo: "Serviço feito", tipo: "texto" },
      { id: "formula", rotulo: "Fórmula (marca, número, oxidante)", tipo: "texto_longo" },
      { id: "satisfacao", rotulo: "Satisfação (0 a 10)", tipo: "escala" }] }
  ],
  modelos_termo: [
    { id: "t1", nome: "Termo de responsabilidade – química", tipo: "consentimento", ordem: 1, ativo: true,
      texto: "Eu, {paciente}, CPF {cpf}, declaro que fui informada por {profissional} sobre o procedimento químico, seus cuidados e riscos, e que foi oferecido o teste de mecha.\n\n{cidade}, {data}." },
    { id: "t2", nome: "Autorização de uso de imagem", tipo: "imagem", ordem: 2, ativo: true,
      texto: "Eu, {paciente}, CPF {cpf}, autorizo {clinica} a registrar fotos do meu atendimento, conforme a opção escolhida abaixo. Posso revogar a qualquer momento.\n\n{cidade}, {data}." }
  ]
};

// Foto ilustrativa para os produtos da demonstração (desenho simples, sem marca real)
function fotoDemo(rotulo, cor, forma = "pote") {
  const corpo = forma === "frasco"
    ? `<rect x="150" y="70" width="100" height="40" rx="10" fill="#2b2b2b"/><rect x="120" y="105" width="160" height="230" rx="34" fill="${cor}"/>`
    : forma === "barra"
    ? `<rect x="70" y="150" width="260" height="110" rx="22" fill="${cor}"/>`
    : forma === "garrafa"
    ? `<rect x="165" y="60" width="70" height="40" rx="10" fill="#2b2b2b"/><path d="M140 110h120l10 220a10 10 0 0 1-10 10H140a10 10 0 0 1-10-10z" fill="${cor}"/>`
    : `<rect x="110" y="70" width="180" height="46" rx="12" fill="#2b2b2b"/><rect x="95" y="110" width="210" height="230" rx="30" fill="${cor}"/>`;
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400"><rect width="400" height="400" fill="#f1f3f0"/>${corpo}
    <rect x="125" y="${forma === "barra" ? 182 : 185}" width="150" height="${forma === "barra" ? 46 : 70}" rx="8" fill="#fff" opacity=".92"/>
    <text x="200" y="${forma === "barra" ? 212 : 228}" font-family="Arial" font-weight="700" font-size="${rotulo.length > 9 ? 20 : 26}" text-anchor="middle" fill="#222">${rotulo}</text></svg>`;
  return "data:image/svg+xml;charset=utf-8," + encodeURIComponent(svg);
}
// Dados fictícios da loja (calculados na hora para as fotos)
// Na demonstração, dá custo (55% do preço) e código aos produtos da loja
function comCustoDemo(o) {
  const produtos = (o.produtos || []).map((p, i) => ({ custo: +(p.preco * 0.55).toFixed(2), codigo: "P" + String(i + 1).padStart(3, "0"), ...p }));
  const custoDe = (id) => produtos.find((p) => p.id === id)?.custo ?? null;
  return { ...o, produtos, pedido_itens: (o.pedido_itens || []).map((i) => ({ custo_unit: custoDe(i.produto_id), ...i })) };
}
function DEMO_LOJA() {
  return {
    categorias_produto: [{ id: "k1", nome: "Proteínas", ordem: 1 }, { id: "k2", nome: "Creatina", ordem: 2 }, { id: "k3", nome: "Pré-treino", ordem: 3 },
      { id: "k4", nome: "Vitaminas", ordem: 4 }, { id: "k5", nome: "Acessórios", ordem: 5 }, { id: "k6", nome: "Aminoácidos", ordem: 6 }, { id: "k7", nome: "Snacks", ordem: 7 }],
    produtos: [
      { id: "x1", categoria_id: "k1", nome: "Whey Protein 900 g", marca: "Marca Exemplo", preco: 149.9, preco_promocional: 129.9, fotos: [fotoDemo("WHEY", "#2E7D32")],
        descricao: "Proteína concentrada do soro do leite. 24 g de proteína por dose.\nModo de uso: 1 dosador em 200 ml de água ou leite.", controla_estoque: true, estoque: 0, estoque_minimo: 3, destaque: true, ativo: true },
      { id: "x2", categoria_id: "k2", nome: "Creatina 300 g", marca: "Marca Exemplo", preco: 99.9, preco_promocional: null, fotos: [fotoDemo("CREATINA", "#1f4e79")],
        descricao: "Creatina monohidratada pura. 3 g por dia.", controla_estoque: true, estoque: 12, estoque_minimo: 3, destaque: true, ativo: true },
      { id: "x3", categoria_id: "k3", nome: "Pré-treino 300 g", marca: "Marca Exemplo", preco: 119.9, preco_promocional: null, fotos: [fotoDemo("PRÉ", "#b23a48")],
        descricao: "Energia e foco para o treino.", controla_estoque: true, estoque: 0, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x4", categoria_id: "k1", nome: "Barra de proteína – caixa 12 un", marca: "Marca Exemplo", preco: 89.9, preco_promocional: 79.9, fotos: [fotoDemo("BARRA", "#8d5a2b", "barra")],
        descricao: "12 barras de 45 g. Sabor chocolate.", controla_estoque: true, estoque: 2, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x5", categoria_id: "k4", nome: "Multivitamínico 60 cápsulas", marca: "Marca Exemplo", preco: 49.9, preco_promocional: null, fotos: [fotoDemo("MULTI", "#e08e0b", "frasco")],
        descricao: "Vitaminas e minerais. 1 cápsula por dia.", controla_estoque: true, estoque: 20, estoque_minimo: 5, destaque: false, ativo: true },
      { id: "x6", categoria_id: "k4", nome: "Ômega 3 – 120 cápsulas", marca: "Marca Exemplo", preco: 69.9, preco_promocional: null, fotos: [fotoDemo("ÔMEGA 3", "#c9a227", "frasco")],
        descricao: "1 g por cápsula.", controla_estoque: true, estoque: 0, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x7", categoria_id: "k5", nome: "Coqueteleira 600 ml", marca: "", preco: 29.9, preco_promocional: null, fotos: [fotoDemo("SHAKE", "#455a64", "garrafa")],
        descricao: "Com mola misturadora.", controla_estoque: true, estoque: 15, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x8", categoria_id: "k6", nome: "Glutamina 300 g", marca: "Marca Exemplo", preco: 89.9, preco_promocional: null, fotos: [fotoDemo("GLUTAMINA", "#5e35b1")],
        descricao: "L-glutamina pura. 5 g por dia.", controla_estoque: true, estoque: 9, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x9", categoria_id: "k6", nome: "BCAA 2:1:1 – 120 cápsulas", marca: "Marca Exemplo", preco: 64.9, preco_promocional: 54.9, fotos: [fotoDemo("BCAA", "#00838f", "frasco")],
        descricao: "Aminoácidos de cadeia ramificada.", controla_estoque: true, estoque: 14, estoque_minimo: 3, destaque: true, ativo: true },
      { id: "x10", categoria_id: "k4", nome: "Colágeno hidrolisado 300 g", marca: "Marca Exemplo", preco: 79.9, preco_promocional: null, fotos: [fotoDemo("COLÁGENO", "#ad1457")],
        descricao: "Colágeno tipo I e III com vitamina C.", controla_estoque: true, estoque: 7, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x11", categoria_id: "k3", nome: "Cafeína 200 mg – 60 cápsulas", marca: "Marca Exemplo", preco: 39.9, preco_promocional: null, fotos: [fotoDemo("CAFEÍNA", "#4e342e", "frasco")],
        descricao: "Energia extra antes do treino.", controla_estoque: true, estoque: 18, estoque_minimo: 4, destaque: false, ativo: true },
      { id: "x12", categoria_id: "k7", nome: "Pasta de amendoim 1 kg", marca: "Marca Exemplo", preco: 42.9, preco_promocional: null, fotos: [fotoDemo("AMENDOIM", "#a1662f")],
        descricao: "100% amendoim, sem açúcar.", controla_estoque: true, estoque: 10, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x13", categoria_id: "k5", nome: "Camiseta dry fit", marca: "Forte", preco: 59.9, preco_promocional: null, fotos: [fotoDemo("DRY FIT", "#263238", "barra")],
        descricao: "Tecido leve que seca rápido.", controla_estoque: true, estoque: 0, estoque_minimo: 3, destaque: false, ativo: true },
      { id: "x14", categoria_id: "k5", nome: "Luva de treino", marca: "Forte", preco: 34.9, preco_promocional: null, fotos: [fotoDemo("LUVA", "#37474f", "barra")],
        descricao: "Palma acolchoada e fecho em velcro.", controla_estoque: true, estoque: 11, estoque_minimo: 3, destaque: false, ativo: true }
    ],
    produto_variantes: [
      { id: "v1", produto_id: "x1", nome: "Chocolate", preco: null, estoque: 8, ativo: true, ordem: 1 },
      { id: "v2", produto_id: "x1", nome: "Baunilha", preco: null, estoque: 3, ativo: true, ordem: 2 },
      { id: "v3", produto_id: "x1", nome: "Morango", preco: null, estoque: 0, ativo: true, ordem: 3 },
      { id: "v4", produto_id: "x3", nome: "Frutas vermelhas", preco: null, estoque: 5, ativo: true, ordem: 1 },
      { id: "v5", produto_id: "x3", nome: "Limão", preco: null, estoque: 4, ativo: true, ordem: 2 },
      { id: "v6", produto_id: "x13", nome: "P", preco: null, estoque: 4, ativo: true, ordem: 1 },
      { id: "v7", produto_id: "x13", nome: "M", preco: null, estoque: 6, ativo: true, ordem: 2 },
      { id: "v8", produto_id: "x13", nome: "G", preco: null, estoque: 3, ativo: true, ordem: 3 },
      { id: "v9", produto_id: "x12", nome: "Cremosa", preco: null, estoque: 6, ativo: true, ordem: 1 },
      { id: "v10", produto_id: "x12", nome: "Crocante", preco: null, estoque: 4, ativo: true, ordem: 2 }
    ],
    cupons: [{ id: "cp1", codigo: "BEMVINDO", tipo: "percentual", valor: 10, minimo: 0, validade: null, usos_max: null, usos: 0, ativo: true }],
    pacientes: [
      { id: "p1", nome: "Lucas Andrade Exemplo", telefone: "(85) 90000-0021", bairro: "Aldeota", cidade: "Fortaleza", origem: "Loja online", ativo: true },
      { id: "p2", nome: "Marina Souza Exemplo", telefone: "(85) 90000-0022", bairro: "Meireles", cidade: "Fortaleza", origem: "Instagram", ativo: true }
    ],
    pedidos: [
      { id: "pd1", numero: 1, paciente_id: "p1", cliente_nome: "Lucas Andrade Exemplo", cliente_telefone: "(85) 90000-0021", entrega: "entrega",
        endereco: "Rua Exemplo, 200, apto 101", bairro: "Aldeota", frete: 8, subtotal: 229.8, desconto: 0, total: 237.8, pagamento: "pix",
        pago: true, status: "separando", origem: "site", criado_em: new Date(Date.now() - 3 * 3600e3).toISOString() },
      { id: "pd2", numero: 2, paciente_id: "p2", cliente_nome: "Marina Souza Exemplo", cliente_telefone: "(85) 90000-0022", entrega: "retirada",
        frete: 0, subtotal: 99.9, desconto: 0, total: 99.9, pagamento: "cartao", pago: false, status: "novo", origem: "site",
        criado_em: new Date(Date.now() - 40 * 60e3).toISOString() }
    ],
    pedido_itens: [
      { id: "i1", pedido_id: "pd1", produto_id: "x1", variante_id: "v1", nome: "Whey Protein 900 g", variante: "Chocolate", quantidade: 1, preco_unit: 129.9, total: 129.9 },
      { id: "i2", pedido_id: "pd1", produto_id: "x2", variante_id: null, nome: "Creatina 300 g", variante: null, quantidade: 1, preco_unit: 99.9, total: 99.9 },
      { id: "i3", pedido_id: "pd2", produto_id: "x2", variante_id: null, nome: "Creatina 300 g", variante: null, quantidade: 1, preco_unit: 99.9, total: 99.9 }
    ],
    agendamentos: [], pacotes: [], pacotes_paciente: [], pagamentos: []
  };
}


// ---------------------------------------------------------------------
// NEGÓCIOS DE DEMONSTRAÇÃO PRONTOS (links ?demo=barbearia | unhas | dermato | loja)
// Tudo fictício. Serve para o cliente ver o sistema funcionando antes de contratar.
// ---------------------------------------------------------------------
function logoDemo(iniciais, fundo, letra = "#fff") {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200"><circle cx="100" cy="100" r="96" fill="${fundo}"/><circle cx="100" cy="100" r="84" fill="none" stroke="${letra}" stroke-opacity=".45" stroke-width="3"/><text x="100" y="124" font-family="Georgia,serif" font-weight="700" font-size="${iniciais.length > 2 ? 60 : 78}" text-anchor="middle" fill="${letra}">${iniciais}</text></svg>`;
  return "data:image/svg+xml;charset=utf-8," + encodeURIComponent(svg);
}
// Monta agendamentos a partir de [id, cliente, serviço, profissional, dia (0 = hoje), hora, status, extras]
function agendaDemo(servicos, linhas) {
  return linhas.map(([id, pac, sv, prof, dia, hora, status, extra]) => {
    const s = servicos.find((x) => x.id === sv);
    return { id, paciente_id: pac, servico_id: sv, profissional_id: prof || null, data: somarDiasDemo(dia), hora, duracao_min: s.duracao_min,
      modalidade: "clinica", preco: s.preco_clinica, status, ...(extra || {}) };
  });
}
function fotoServicoDemo(nome) {
  const cores = ["#3A5A8C", "#8C3A5A", "#3A8C6B", "#8C6B3A", "#5A3A8C", "#3A7A8C"];
  const cor = cores[[...nome].reduce((s, ch) => s + ch.charCodeAt(0), 0) % cores.length];
  const txt = nome.replace(/[<>&]/g, "").slice(0, 22);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="400" height="400"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${cor}"/><stop offset="1" stop-color="#111"/></linearGradient></defs><rect width="400" height="400" fill="url(#g)"/><text x="200" y="215" font-family="Arial" font-weight="700" font-size="34" fill="#fff" text-anchor="middle">${txt}</text></svg>`;
  return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
}
const dSv = (id, categoria_id, nome, duracao_min, preco_clinica) => ({ id, categoria_id, nome, duracao_min, modalidades: ["clinica"], preco_clinica, foto: fotoServicoDemo(nome), ativo: true });
const dCli = (id, nome, tel, bairro, origem, nasc) => ({ id, nome: nome + " Exemplo", telefone: tel, data_nascimento: nasc || null, bairro, cidade: "Fortaleza", origem, ativo: true });
const dProd = (id, categoria_id, nome, marca, preco, estoque, cor, forma, descricao, extra) => ({ id, categoria_id, nome, marca, preco, preco_promocional: null,
  fotos: [fotoDemo(nome.split(" ").slice(0, 2).join(" ").toUpperCase().slice(0, 14), cor, forma)], descricao, controla_estoque: true, estoque, estoque_minimo: 3, destaque: false, ativo: true, ...(extra || {}) });
const pgDemo = (id, paciente_id, descricao, valor, forma, status, dia, agendamento_id) => ({ id, paciente_id, agendamento_id: agendamento_id || null, descricao, valor, forma, parcelas: 1,
  status, vencimento: somarDiasDemo(dia), data_pagamento: status === "pago" ? somarDiasDemo(dia) : null });
const dTermoImagem = { id: "t2", nome: "Autorização de uso de imagem", tipo: "imagem", ordem: 1, ativo: true,
  texto: "Eu, {paciente}, CPF {cpf}, autorizo {clinica} a registrar fotos do meu atendimento, conforme a opção escolhida abaixo. Posso revogar a qualquer momento.\n\n{cidade}, {data}." };

// ---------- Barbearia ----------
const BARBEARIA_DEMO = {
  ...CLINICA_DEMO, tipo: "salao", id: "demo", nome: "Barbearia Dom Navalha", apelido: "dom-navalha",
  slogan: "Corte, barba e estilo com hora marcada", logo_url: logoDemo("DN", "#1C1A18", "#D9A55B"),
  cor_primaria: "#8A5A2B", cor_secundaria: "#1C1A18", cor_clara: "#EADFD3", cor_fundo: "#F6F3EF", cor_texto: "#1C1A18", cor_destaque: "#C8892B", cor_destaque2: "#E0B567",
  fonte_titulo: "Montserrat", fonte_texto: "Inter", instagram: "@domnavalha.exemplo", registro: "", responsavel: "Marcos Dom", modalidades: ["clinica"],
  endereco: "Rua Exemplo, 1200 – Aldeota, Fortaleza", whatsapp: "(85) 90000-1111",
  horarios: { 2: ["09:00", "20:00"], 3: ["09:00", "20:00"], 4: ["09:00", "20:00"], 5: ["09:00", "21:00"], 6: ["08:00", "18:00"] }, intervalo_min: 0,
  sobre: { titulo: "A barbearia clássica do bairro", texto: "Ambiente com cerveja gelada, café e música boa. Cortes clássicos e modernos, barba na toalha quente e produtos que você leva para casa.\nAtendimento só com hora marcada, para você não esperar." },
  loja: { pix_chave: "pix@exemplo.com", pix_tipo: "email", pix_nome: "Dom Navalha", pix_cidade: "Fortaleza" }
};
function DEMO_BARBEARIA() {
  const servicos = [
    dSv("s1", "c1", "Corte social", 30, 45), dSv("s2", "c1", "Corte degradê", 40, 55), dSv("s3", "c2", "Barba na toalha quente", 30, 40),
    dSv("s4", "c3", "Combo corte + barba", 60, 85), dSv("s5", "c2", "Sobrancelha", 15, 15), dSv("s6", "c2", "Pigmentação de barba", 40, 50),
    dSv("s7", "c1", "Hidratação capilar", 30, 35), dSv("s8", "c1", "Pezinho e acabamento", 15, 15)];
  const pacientes = [dCli("p1", "Rafael Lima", "(85) 90000-0101", "Aldeota", "Instagram", "1990-05-14"), dCli("p2", "Bruno Costa", "(85) 90000-0102", "Meireles", "Indicação", "1985-09-02"),
    dCli("p3", "Felipe Araújo", "(85) 90000-0103", "Cocó", "Google", "1998-12-21"), dCli("p4", "Gustavo Nunes", "(85) 90000-0104", "Fátima", "Passou na frente"),
    dCli("p5", "André Ribeiro", "(85) 90000-0105", "Papicu", "Instagram"), dCli("p6", "Caio Mendes", "(85) 90000-0106", "Aldeota", "Indicação")];
  const agendamentos = agendaDemo(servicos, [
    ["a1", "p1", "s4", "pr1", 0, "09:00", "atendido"], ["a2", "p2", "s2", "pr2", 0, "10:00", "atendido"], ["a3", "p3", "s1", "pr3", 0, "11:00", "atendido"],
    ["a4", "p4", "s2", "pr1", 0, "14:00", "confirmado"], ["a5", "p5", "s3", "pr3", 0, "15:00", "agendado"], ["a6", "p6", "s4", "pr2", 0, "16:30", "agendado"],
    ["a7", "p1", "s6", "pr1", 1, "09:30", "agendado"], ["a8", "p2", "s4", "pr3", 1, "10:00", "solicitado", { origem: "online" }], ["a9", "p3", "s2", "pr2", 1, "15:00", "agendado"],
    ["a10", "p4", "s4", "pr1", -1, "10:00", "atendido"], ["a11", "p5", "s2", "pr2", -1, "11:00", "atendido"], ["a12", "p6", "s1", "pr3", -2, "16:00", "atendido"],
    ["a13", "p1", "s2", "pr2", -3, "09:00", "atendido"], ["a14", "p2", "s3", "pr1", -3, "10:30", "atendido"]]);
  return {
    categorias: [{ id: "c1", nome: "Cabelo", ordem: 1 }, { id: "c2", nome: "Barba e sobrancelha", ordem: 2 }, { id: "c3", nome: "Combos", ordem: 3 }],
    servicos, pacientes, agendamentos,
    profissionais: [{ id: "pr1", nome: "Marcos Dom", cor: "#8A5A2B", comissao_pct: 50, ativo: true }, { id: "pr2", nome: "Thiago Exemplo", cor: "#3B6E8F", comissao_pct: 45, ativo: true },
      { id: "pr3", nome: "Rodrigo Exemplo", cor: "#7A8F3B", comissao_pct: 40, ativo: true }],
    categorias_produto: [{ id: "k1", nome: "Cabelo", ordem: 1 }, { id: "k2", nome: "Barba", ordem: 2 }, { id: "k3", nome: "Acessórios", ordem: 3 }],
    produtos: [
      dProd("x1", "k1", "Pomada modeladora matte 120 g", "Dom Navalha", 49.9, 14, "#3b3b3b", "pote", "Fixação forte, efeito seco, não pesa.", { destaque: true }),
      dProd("x2", "k1", "Cera capilar brilho 80 g", "Dom Navalha", 39.9, 9, "#8A5A2B", "pote", "Brilho natural e fixação média."),
      dProd("x3", "k1", "Shampoo anti-caspa 250 ml", "Marca Exemplo", 34.9, 11, "#2c6e8f", "frasco", "Uso diário. Controla a oleosidade."),
      dProd("x4", "k2", "Óleo para barba 30 ml", "Dom Navalha", 39.9, 18, "#a8741a", "frasco", "Amacia e dá brilho. Aroma amadeirado.", { destaque: true }),
      dProd("x5", "k2", "Balm hidratante para barba 60 g", "Dom Navalha", 44.9, 2, "#5d4037", "pote", "Hidrata e disciplina os fios."),
      dProd("x6", "k2", "Shampoo para barba 140 ml", "Marca Exemplo", 36.9, 7, "#2e7d32", "frasco", "Limpa sem ressecar."),
      dProd("x7", "k3", "Pente de madeira", "", 24.9, 12, "#8d6e63", "barra", "Pente antiestático para barba e cabelo."),
      dProd("x8", "k3", "Navalha descartável (cartela 5 un)", "", 19.9, 20, "#455a64", "barra", "Lâmina nova a cada barba.")],
    pacotes: [{ id: "pc1", nome: "Plano mensal – 4 cortes", servico_id: "s1", sessoes: 4, preco: 150, validade_dias: 35, ativo: true },
      { id: "pc2", nome: "Plano barba – 4 sessões", servico_id: "s3", sessoes: 4, preco: 130, validade_dias: 35, ativo: true }],
    pacotes_paciente: [{ id: "pp1", paciente_id: "p1", pacote_id: "pc1", nome: "Plano mensal – 4 cortes", servico_id: "s1", sessoes_total: 4, preco: 150, data_compra: somarDiasDemo(-10), validade: null, pagamento_id: "pg3", cancelado: false }],
    pagamentos: [pgDemo("pg1", "p1", "Combo corte + barba", 85, "Pix", "pago", 0, "a1"), pgDemo("pg2", "p2", "Corte degradê", 55, "Cartão de débito", "pago", 0, "a2"),
      pgDemo("pg3", "p1", "Plano mensal – 4 cortes", 150, "Pix", "pago", -10), pgDemo("pg4", "p3", "Corte social", 45, "Dinheiro", "pendente", 0, "a3")],
    modelos_ficha: [
      { id: "m1", tipo: "anamnese", nome: "Ficha do cliente", ordem: 1, ativo: true, campos: [
        { id: "cabelo", rotulo: "Tipo de cabelo", tipo: "escolha", opcoes: ["Liso", "Ondulado", "Cacheado", "Crespo"] },
        { id: "alergia", rotulo: "Alergia a algum produto?", tipo: "sim_nao" },
        { id: "pref", rotulo: "Preferência de corte e barba", tipo: "texto_longo" }] },
      { id: "m4", tipo: "evolucao", nome: "Atendimento", ordem: 2, ativo: true, campos: [
        { id: "feito", rotulo: "Serviço feito", tipo: "texto" }, { id: "medida", rotulo: "Máquina / pente usado", tipo: "texto" },
        { id: "obs", rotulo: "Observações para a próxima vez", tipo: "texto_longo" }] }],
    modelos_termo: [dTermoImagem], registros: []
  };
}

// ---------- Ateliê de unhas e sobrancelhas ----------
const UNHAS_DEMO = {
  ...CLINICA_DEMO, tipo: "estetica", id: "demo", nome: "Bruna Nails & Brows", apelido: "bruna-nails",
  slogan: "Unhas de gel, esmaltação e design de sobrancelhas", logo_url: logoDemo("BN", "#B04A6B", "#FBE9EF"),
  cor_primaria: "#B04A6B", cor_secundaria: "#3B1F2B", cor_clara: "#F7DCE5", cor_fundo: "#FBF6F7", cor_texto: "#2E1A22", cor_destaque: "#D9A066", cor_destaque2: "#EBC89B",
  fonte_titulo: "Cormorant Garamond", fonte_texto: "Nunito", instagram: "@brunanails.exemplo", registro: "", responsavel: "Bruna Alves", modalidades: ["clinica"],
  endereco: "Rua Exemplo, 350 – Meireles, Fortaleza", whatsapp: "(85) 90000-2222",
  horarios: { 1: ["09:00", "19:00"], 2: ["09:00", "19:00"], 3: ["09:00", "19:00"], 4: ["09:00", "19:00"], 5: ["09:00", "19:00"], 6: ["08:00", "16:00"] }, intervalo_min: 10,
  sobre: { titulo: "Um ateliê para cuidar de você", texto: "Trabalhamos com hora marcada, materiais esterilizados e um espaço calmo para você relaxar.\nUnhas de gel, esmaltação, design de sobrancelhas e muito carinho em cada detalhe." },
  loja: { pix_chave: "pix@exemplo.com", pix_tipo: "email", pix_nome: "Bruna Nails", pix_cidade: "Fortaleza" }
};
function DEMO_UNHAS() {
  const servicos = [
    dSv("s1", "c1", "Manicure", 40, 35), dSv("s2", "c1", "Pedicure", 50, 40), dSv("s3", "c1", "Pé e mão", 80, 70), dSv("s4", "c1", "Esmaltação em gel (mãos)", 60, 80),
    dSv("s5", "c1", "Alongamento em gel", 150, 180), dSv("s6", "c1", "Manutenção do alongamento", 90, 120), dSv("s7", "c1", "Blindagem das unhas", 70, 90), dSv("s8", "c1", "Remoção de gel", 30, 25),
    dSv("s9", "c2", "Design de sobrancelha", 30, 40), dSv("s10", "c2", "Design com henna", 45, 55), dSv("s11", "c2", "Brow lamination", 60, 130), dSv("s12", "c2", "Epilação de buço", 10, 15)];
  const pacientes = [dCli("p1", "Juliana Prado", "(85) 90000-0201", "Meireles", "Instagram", "1994-02-17"), dCli("p2", "Camila Rocha", "(85) 90000-0202", "Aldeota", "Indicação", "1989-07-30"),
    dCli("p3", "Fernanda Lopes", "(85) 90000-0203", "Cocó", "Instagram"), dCli("p4", "Patrícia Gomes", "(85) 90000-0204", "Fátima", "Google"),
    dCli("p5", "Larissa Matos", "(85) 90000-0205", "Papicu", "Indicação"), dCli("p6", "Renata Vieira", "(85) 90000-0206", "Aldeota", "Instagram")];
  const agendamentos = agendaDemo(servicos, [
    ["a1", "p1", "s6", "pr1", 0, "09:00", "atendido"], ["a2", "p2", "s9", "pr2", 0, "10:00", "atendido"], ["a3", "p3", "s3", "pr3", 0, "11:00", "atendido"],
    ["a4", "p4", "s5", "pr1", 0, "14:00", "confirmado"], ["a5", "p5", "s10", "pr2", 0, "15:00", "agendado"], ["a6", "p6", "s4", "pr3", 0, "16:00", "agendado"],
    ["a7", "p1", "s11", "pr2", 1, "10:00", "agendado"], ["a8", "p2", "s7", "pr1", 1, "14:30", "solicitado", { origem: "online" }], ["a9", "p3", "s2", "pr3", 1, "16:00", "agendado"],
    ["a10", "p4", "s6", "pr1", -1, "10:00", "atendido"], ["a11", "p5", "s9", "pr2", -1, "11:30", "atendido"], ["a12", "p6", "s3", "pr3", -2, "15:00", "atendido"],
    ["a13", "p1", "s4", "pr1", -3, "09:30", "atendido"], ["a14", "p2", "s10", "pr2", -3, "14:00", "atendido"]]);
  const esmalte = (id, nome, cor, estoque) => ({ id, produto_id: "x1", nome, preco: null, estoque, ativo: true, ordem: +id.slice(1) });
  return {
    categorias: [{ id: "c1", nome: "Unhas", ordem: 1 }, { id: "c2", nome: "Sobrancelhas", ordem: 2 }],
    servicos, pacientes, agendamentos,
    profissionais: [{ id: "pr1", nome: "Bruna Alves", cor: "#B04A6B", comissao_pct: 50, ativo: true }, { id: "pr2", nome: "Larissa Exemplo", cor: "#8E6BB0", comissao_pct: 45, ativo: true },
      { id: "pr3", nome: "Camila Exemplo", cor: "#D9A066", comissao_pct: 40, ativo: true }],
    categorias_produto: [{ id: "k1", nome: "Esmaltes", ordem: 1 }, { id: "k2", nome: "Cuidados", ordem: 2 }, { id: "k3", nome: "Sobrancelhas", ordem: 3 }],
    produtos: [
      dProd("x1", "k1", "Esmalte cremoso 9 ml", "Marca Exemplo", 12, 0, "#B04A6B", "frasco", "Secagem rápida, cobertura em 2 camadas.", { destaque: true, controla_estoque: true }),
      dProd("x2", "k1", "Top coat brilho extremo 9 ml", "Marca Exemplo", 18, 14, "#37474f", "frasco", "Brilho de salão que dura mais."),
      dProd("x3", "k1", "Base fortalecedora 9 ml", "Marca Exemplo", 18, 10, "#8E6BB0", "frasco", "Fortalece unhas fracas e quebradiças.", { destaque: true }),
      dProd("x4", "k2", "Óleo de cutícula 15 ml", "Marca Exemplo", 16.9, 22, "#D9A066", "frasco", "Hidrata e amacia as cutículas."),
      dProd("x5", "k2", "Hidratante de mãos 60 g", "Marca Exemplo", 24.9, 3, "#c97b8f", "pote", "Textura leve, absorção rápida."),
      dProd("x6", "k2", "Lixa profissional (kit 5 un)", "", 14.9, 30, "#607d8b", "barra", "Lixas 180/240 duráveis."),
      dProd("x7", "k3", "Gel fixador de sobrancelha", "Marca Exemplo", 29.9, 9, "#5d4037", "frasco", "Fixa e disciplina os fios o dia todo."),
      dProd("x8", "k3", "Henna para sobrancelha – tubo", "Marca Exemplo", 39.9, 2, "#6d4c41", "pote", "Para retoque entre as sessões.")],
    produto_variantes: [esmalte("v1", "Rosé nude", "", 9), esmalte("v2", "Vermelho clássico", "", 6), esmalte("v3", "Vinho", "", 4), esmalte("v4", "Branco gelo", "", 0)],
    pacotes: [{ id: "pc1", nome: "Manutenção do gel – 3 sessões", servico_id: "s6", sessoes: 3, preco: 330, validade_dias: 75, ativo: true },
      { id: "pc2", nome: "Pé e mão do mês – 4 sessões", servico_id: "s3", sessoes: 4, preco: 250, validade_dias: 60, ativo: true }],
    pacotes_paciente: [{ id: "pp1", paciente_id: "p4", pacote_id: "pc1", nome: "Manutenção do gel – 3 sessões", servico_id: "s6", sessoes_total: 3, preco: 330, data_compra: somarDiasDemo(-14), validade: null, pagamento_id: "pg3", cancelado: false }],
    pagamentos: [pgDemo("pg1", "p1", "Manutenção do alongamento", 120, "Pix", "pago", 0, "a1"), pgDemo("pg2", "p2", "Design de sobrancelha", 40, "Cartão de débito", "pago", 0, "a2"),
      pgDemo("pg3", "p4", "Manutenção do gel – 3 sessões", 330, "Cartão de crédito", "pago", -14), pgDemo("pg4", "p3", "Pé e mão", 70, "Dinheiro", "pendente", 0, "a3")],
    modelos_ficha: [
      { id: "m1", tipo: "anamnese", nome: "Ficha da cliente", ordem: 1, ativo: true, campos: [
        { id: "alergia", rotulo: "Alergia a esmalte, gel ou henna?", tipo: "sim_nao" },
        { id: "unhas", rotulo: "Condição das unhas", tipo: "multipla", opcoes: ["Normais", "Fracas", "Quebradiças", "Manchadas", "Roída"] },
        { id: "gest", rotulo: "Gestante ou amamentando?", tipo: "sim_nao" }, { id: "obs", rotulo: "Observações", tipo: "texto_longo" }] },
      { id: "m2", tipo: "avaliacao", nome: "Mapeamento de sobrancelha", ordem: 2, ativo: true, campos: [
        { id: "formato", rotulo: "Formato desejado", tipo: "escolha", opcoes: ["Natural", "Arqueada", "Reta", "Marcada"] },
        { id: "henna", rotulo: "Cor da henna", tipo: "texto" }, { id: "obs", rotulo: "Observações", tipo: "texto_longo" }] },
      { id: "m4", tipo: "evolucao", nome: "Atendimento – Unhas", ordem: 3, ativo: true, campos: [
        { id: "serv", rotulo: "Serviço feito", tipo: "texto" }, { id: "cor", rotulo: "Cor / marca usada", tipo: "texto" }, { id: "obs", rotulo: "Observações", tipo: "texto_longo" }] }],
    modelos_termo: [dTermoImagem], registros: []
  };
}

// ---------- Clínica dermatológica ----------
const DERMATO_DEMO = {
  ...CLINICA_DEMO, tipo: "clinica", id: "demo", nome: "Clínica Derma Lumina", apelido: "derma-lumina",
  slogan: "Dermatologia clínica e estética com cuidado de verdade", logo_url: logoDemo("DL", "#0F766E", "#E6F7F4"),
  cor_primaria: "#0F766E", cor_secundaria: "#0B2E2B", cor_clara: "#D3EFEA", cor_fundo: "#F5FAF9", cor_texto: "#0F2422", cor_destaque: "#E07A5F", cor_destaque2: "#F2B5A0",
  fonte_titulo: "Lora", fonte_texto: "Open Sans", instagram: "@dermalumina.exemplo", registro: "CRM-CE 00000 · RQE 0000", responsavel: "Dra. Helena Prado", modalidades: ["clinica"],
  endereco: "Av. Exemplo, 800 – Aldeota, Fortaleza", whatsapp: "(85) 90000-3333",
  horarios: { 1: ["08:00", "18:00"], 2: ["08:00", "18:00"], 3: ["08:00", "18:00"], 4: ["08:00", "18:00"], 5: ["08:00", "17:00"], 6: ["08:00", "12:00"] }, intervalo_min: 15,
  sobre: { titulo: "Quem cuida da sua pele", texto: "Sou médica dermatologista, com atuação em dermatologia clínica, cirúrgica e estética.\nMeu cuidado é olhar para a sua pele como um todo: tratar a causa, prevenir e valorizar o que você tem de melhor." },
  loja: { pix_chave: "pix@exemplo.com", pix_tipo: "email", pix_nome: "Derma Lumina", pix_cidade: "Fortaleza" }
};
function DEMO_DERMATO() {
  const servicos = [
    dSv("s1", "c1", "Consulta dermatológica", 40, 350), dSv("s2", "c1", "Retorno", 20, 150), dSv("s3", "c1", "Consulta de acne", 40, 320), dSv("s4", "c1", "Mapeamento de pintas (dermatoscopia)", 40, 280),
    dSv("s5", "c2", "Limpeza de pele profunda", 90, 220), dSv("s6", "c2", "Peeling químico", 60, 300), dSv("s7", "c2", "Microagulhamento", 60, 450), dSv("s8", "c2", "Toxina botulínica", 45, 1200),
    dSv("s9", "c2", "Preenchimento com ácido hialurônico", 60, 1500), dSv("s10", "c2", "Laser de fotorrejuvenescimento", 45, 600)];
  const pacientes = [
    { ...dCli("p1", "Mariana Alves", "(85) 90000-0301", "Aldeota", "Indicação", "1987-03-22"), cep: "60000-000", rua: "Rua Exemplo", numero: "100", cpf: "000.000.000-00" },
    dCli("p2", "Carlos Eduardo", "(85) 90000-0302", "Meireles", "Google", "1975-10-05"), dCli("p3", "Beatriz Nogueira", "(85) 90000-0303", "Cocó", "Instagram", "1999-06-11"),
    dCli("p4", "Roberto Faria", "(85) 90000-0304", "Fátima", "Convênio"), dCli("p5", "Sofia Martins", "(85) 90000-0305", "Papicu", "Instagram", "1995-01-30")];
  const agendamentos = agendaDemo(servicos, [
    ["a1", "p1", "s1", null, 0, "08:30", "atendido"], ["a2", "p2", "s4", null, 0, "09:30", "atendido"], ["a3", "p3", "s3", null, 0, "10:30", "confirmado"],
    ["a4", "p4", "s2", null, 0, "14:00", "agendado"], ["a5", "p5", "s7", null, 0, "15:00", "agendado"],
    ["a6", "p1", "s6", null, 1, "09:00", "agendado"], ["a7", "p5", "s8", null, 1, "10:30", "solicitado", { origem: "online" }], ["a8", "p3", "s5", null, 2, "14:00", "agendado"],
    ["a9", "p2", "s1", null, -2, "09:00", "atendido"], ["a10", "p5", "s5", null, -3, "10:00", "atendido"]]);
  const reg = (id, pac, modelo, respostas, dia) => ({ id, paciente_id: pac, tipo: modelo.tipo, modelo_id: modelo.id, modelo_nome: modelo.nome, campos: modelo.campos, respostas,
    data: somarDiasDemo(dia), autor_nome: "Dra. Helena Prado", criado_em: new Date(Date.now() + dia * 864e5).toISOString() });
  const modelos_ficha = [
    { id: "m1", tipo: "anamnese", nome: "Anamnese dermatológica", ordem: 1, ativo: true, campos: [
      { id: "queixa", rotulo: "Queixa principal", tipo: "texto_longo" }, { id: "tempo", rotulo: "Há quanto tempo?", tipo: "texto" },
      { id: "fototipo", rotulo: "Fototipo (Fitzpatrick)", tipo: "escolha", opcoes: ["I", "II", "III", "IV", "V", "VI"] },
      { id: "protetor", rotulo: "Usa protetor solar todo dia?", tipo: "sim_nao" },
      { id: "familia", rotulo: "Histórico de câncer de pele na família?", tipo: "sim_nao" },
      { id: "alergias", rotulo: "Alergias", tipo: "texto" }, { id: "meds", rotulo: "Medicamentos e cosméticos em uso", tipo: "texto_longo" }] },
    { id: "m2", tipo: "avaliacao", nome: "Avaliação da pele", ordem: 2, ativo: true, campos: [
      { id: "tipo", rotulo: "Tipo de pele", tipo: "escolha", opcoes: ["Normal", "Seca", "Oleosa", "Mista", "Sensível"] },
      { id: "lesoes", rotulo: "Lesões observadas", tipo: "multipla", opcoes: ["Acne", "Manchas", "Melasma", "Rosácea", "Cicatrizes", "Pintas atípicas", "Rugas"] },
      { id: "regiao", rotulo: "Região", tipo: "texto" }, { id: "conduta", rotulo: "Conduta", tipo: "texto_longo" }] },
    { id: "m3", tipo: "plano", nome: "Plano de tratamento", ordem: 3, ativo: true, campos: [
      { id: "objetivos", rotulo: "Objetivos", tipo: "texto_longo" }, { id: "sessoes", rotulo: "Número de sessões", tipo: "numero" }, { id: "reavaliacao", rotulo: "Reavaliar em", tipo: "data" }] },
    { id: "m4", tipo: "evolucao", nome: "Evolução da sessão", ordem: 4, ativo: true, campos: [
      { id: "proc", rotulo: "Procedimento realizado", tipo: "texto_longo" }, { id: "produtos", rotulo: "Produtos e lotes", tipo: "texto" },
      { id: "reacao", rotulo: "Reação / intercorrências", tipo: "texto_longo" }] }];
  return {
    categorias: [{ id: "c1", nome: "Consultas", ordem: 1 }, { id: "c2", nome: "Procedimentos estéticos", ordem: 2 }],
    servicos, pacientes, agendamentos, modelos_ficha,
    registros: [
      reg("r1", "p1", modelos_ficha[0], { queixa: "Manchas no rosto que pioram no verão e acne na região do queixo.", tempo: "Cerca de 2 anos", fototipo: "III", protetor: false, familia: true, alergias: "Nenhuma", meds: "Anticoncepcional" }, -20),
      reg("r2", "p1", modelos_ficha[1], { tipo: "Mista", lesoes: ["Acne", "Melasma"], regiao: "Face (malar e mento)", conduta: "Iniciar clareador e protetor com cor. Peeling em 15 dias." }, -20),
      reg("r3", "p1", modelos_ficha[2], { objetivos: "Uniformizar o tom da pele e controlar a acne.", sessoes: 4 }, -20)],
    pacotes: [{ id: "pc1", nome: "Microagulhamento – 3 sessões", servico_id: "s7", sessoes: 3, preco: 1200, validade_dias: 120, ativo: true },
      { id: "pc2", nome: "Peeling – 4 sessões", servico_id: "s6", sessoes: 4, preco: 1000, validade_dias: 120, ativo: true }],
    pacotes_paciente: [{ id: "pp1", paciente_id: "p5", pacote_id: "pc1", nome: "Microagulhamento – 3 sessões", servico_id: "s7", sessoes_total: 3, preco: 1200, data_compra: somarDiasDemo(-7), validade: null, pagamento_id: "pg3", cancelado: false }],
    pagamentos: [pgDemo("pg1", "p1", "Consulta dermatológica", 350, "Cartão de crédito", "pago", 0, "a1"), pgDemo("pg2", "p2", "Mapeamento de pintas", 280, "Pix", "pago", 0, "a2"),
      pgDemo("pg3", "p5", "Microagulhamento – 3 sessões", 1200, "Cartão de crédito", "pago", -7), pgDemo("pg4", "p3", "Consulta de acne", 320, "Pix", "pendente", 0, "a3")]
  };
}
const DEMOS = {
  barbearia: { empresa: BARBEARIA_DEMO, dados: DEMO_BARBEARIA },
  unhas: { empresa: UNHAS_DEMO, dados: DEMO_UNHAS },
  dermato: { empresa: DERMATO_DEMO, dados: DEMO_DERMATO }
};

// Lista os registros de uma tabela da clínica do usuário.
// periodo (opcional): { campo: "data", de: "2026-12-01", ate: "2026-12-31" }
async function listar(tabela, periodo) {
  if (MODO_DEMO) {
    const salvo = localStorage.getItem("demo_" + tabela);
    const base = DEMOS[DEMO_LINK] ? { ...DEMO_DADOS, ...comCustoDemo(DEMOS[DEMO_LINK].dados()) } : DEMO_LINK === "salao" ? { ...DEMO_DADOS, ...DEMO_SALAO } : DEMO_LINK === "loja" ? { ...DEMO_DADOS, ...comCustoDemo(DEMO_LOJA()) } : DEMO_DADOS;
    let lista = salvo ? JSON.parse(salvo) : structuredClone(base[tabela] || []);
    if (periodo) lista = lista.filter((r) => r[periodo.campo] >= periodo.de && r[periodo.campo] <= periodo.ate);
    return lista;
  }
  // Sempre só da empresa em que a pessoa está (o administrador enxerga todas no banco)
  let consulta = banco.from(tabela).select("*").eq("clinica_id", (await usuarioAtual()).clinica_id);
  if (periodo) consulta = consulta.gte(periodo.campo, periodo.de).lte(periodo.campo, periodo.ate);
  const { data, error } = await consulta;
  if (error) throw error;
  return data;
}

// Lista registros em que um campo tem um valor (ex.: registros do paciente X).
async function listarPor(tabela, campo, valor) {
  if (MODO_DEMO) return (await listar(tabela)).filter((r) => r[campo] === valor);
  const { data, error } = await banco.from(tabela).select("*").eq("clinica_id", (await usuarioAtual()).clinica_id).eq(campo, valor);
  if (error) throw error;
  return data;
}

// Lista registros em que um campo está numa lista de valores (ex.: pagamentos destes agendamentos)
async function listarEm(tabela, campo, valores) {
  if (!valores.length) return [];
  if (MODO_DEMO) return (await listar(tabela)).filter((r) => valores.includes(r[campo]));
  const { data, error } = await banco.from(tabela).select("*").eq("clinica_id", (await usuarioAtual()).clinica_id).in(campo, valores);
  if (error) throw error;
  return data;
}

// Perfis que veem o financeiro
const PERFIS_FINANCEIRO = ["dono", "recepcao", "admin_sistema"];
const FORMAS_PAGAMENTO = ["Pix", "Dinheiro", "Cartão de débito", "Cartão de crédito", "Transferência", "Outro"];

// 1234.5 -> "mil, duzentos e trinta e quatro reais e cinquenta centavos"
function valorPorExtenso(valor) {
  const u = ["", "um", "dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez", "onze", "doze",
    "treze", "quatorze", "quinze", "dezesseis", "dezessete", "dezoito", "dezenove"];
  const d = ["", "", "vinte", "trinta", "quarenta", "cinquenta", "sessenta", "setenta", "oitenta", "noventa"];
  const c = ["", "cento", "duzentos", "trezentos", "quatrocentos", "quinhentos", "seiscentos", "setecentos", "oitocentos", "novecentos"];
  const ate999 = (n) => {
    if (n === 100) return "cem";
    const partes = [];
    if (n >= 100) partes.push(c[Math.floor(n / 100)]);
    const r = n % 100;
    if (r >= 20) { partes.push(d[Math.floor(r / 10)]); if (r % 10) partes.push(u[r % 10]); }
    else if (r) partes.push(u[r]);
    return partes.join(" e ");
  };
  const inteiro = Math.floor(valor + 1e-9), centavos = Math.round((valor - inteiro) * 100);
  const milhoes = Math.floor(inteiro / 1e6), milhares = Math.floor((inteiro % 1e6) / 1000), resto = inteiro % 1000;
  const blocos = [];
  if (milhoes) blocos.push(ate999(milhoes) + (milhoes === 1 ? " milhão" : " milhões"));
  if (milhares) blocos.push(milhares === 1 ? "mil" : ate999(milhares) + " mil");
  if (resto) blocos.push(ate999(resto));
  let texto = blocos.length > 1 && resto && (resto < 100 || resto % 100 === 0) ? blocos.slice(0, -1).join(", ") + " e " + blocos.at(-1) : blocos.join(", ");
  if (inteiro) texto += (inteiro === 1 ? " real" : (resto === 0 && !milhares && milhoes ? " de reais" : " reais"));
  if (centavos) texto += (inteiro ? " e " : "") + ate999(centavos) + (centavos === 1 ? " centavo" : " centavos");
  return texto || "zero real";
}

// ---------------------------------------------------------------------
// PACOTES: quantas sessões foram usadas, agendadas e quantas restam
// ---------------------------------------------------------------------

// Carrega pacotes vendidos (de um paciente ou de todos) já com o uso calculado
async function carregarPacotesComUso(pacienteId, faltaDesconta) {
  const lista = pacienteId ? await listarPor("pacotes_paciente", "paciente_id", pacienteId) : await listar("pacotes_paciente");
  const ags = await listarEm("agendamentos", "pacote_paciente_id", lista.map((p) => p.id));
  return lista.map((p) => calcularUso(p, ags.filter((a) => a.pacote_paciente_id === p.id), faltaDesconta));
}

function calcularUso(p, ags, faltaDesconta) {
  const conta = (a) => a.status === "atendido" || (faltaDesconta && a.status === "faltou");
  const usadas = ags.filter(conta).length + (Number(p.sessoes_anteriores) || 0);
  const agendadas = ags.filter((a) => ["agendado", "confirmado", "solicitado"].includes(a.status)).length;
  const restantes = Math.max(0, p.sessoes_total - usadas);
  const livres = Math.max(0, restantes - agendadas);
  let situacao = "ativo";
  if (p.cancelado) situacao = "cancelado";
  else if (restantes === 0) situacao = "concluido";
  else if (p.validade && p.validade < dataISO()) situacao = "vencido";
  else if ((restantes <= 2 && p.sessoes_total > 2) || (p.validade && p.validade <= somarDias(dataISO(), 7))) situacao = "acabando";
  return { ...p, usadas, agendadas, restantes, livres, situacao };
}
// Número da sessão dentro do pacote (contando as feitas antes do sistema), até o atendimento "a"
function numeroDaSessao(pacote, ags, a, faltaDesconta) {
  const conta = (x) => x.status === "atendido" || (faltaDesconta && x.status === "faltou");
  const chave = (x) => `${x.data} ${String(x.hora).slice(0, 5)} ${x.id}`;
  return (Number(pacote.sessoes_anteriores) || 0) + ags.filter((x) => conta(x) && chave(x) <= chave(a)).length;
}
const SITUACAO_PACOTE = { ativo: "Ativo", acabando: "Acabando", vencido: "Vencido", concluido: "Concluído", cancelado: "Cancelado" };

// Opções do termo de imagem (a primeira não permite fotos)
const OPCOES_IMAGEM = [
  "Não autorizo fotos nem vídeos",
  "Autorizo só para o prontuário (não divulgar)",
  "Autorizo prontuário e divulgação, sem mostrar o rosto",
  "Autorizo prontuário e divulgação, inclusive com o rosto"
];

// Situação da autorização de imagem do paciente, pelo termo mais recente não revogado
function autorizacaoImagem(termos) {
  const validos = termos.filter((t) => t.tipo === "imagem" && !t.revogado_em)
    .sort((a, b) => b.assinado_em.localeCompare(a.assinado_em));
  return validos[0]?.opcao_imagem || null;
}


// ---------------------------------------------------------------------
// CAMPOS ESPECIAIS DA FICHA: tabela, desenho do corpo, assinatura e aviso
// Valores guardados: tabela = [[rótulo, célula1, célula2...], ...]
//                    mapa = [{x, y}] em % da imagem · assinatura = imagem PNG (texto)
// ---------------------------------------------------------------------
const colunasTabela = (c) => (c.colunas || []).map((x) => (typeof x === "string" ? { nome: x } : x));
const linhasTabela = (c) => [
  ...(c.linhas || []).map((r) => ({ rotulo: r })),
  ...Array.from({ length: Number(c.linhas_livres) || 0 }, () => ({ rotulo: "", livre: true }))
];
const ehAssinaturaValida = (v) => typeof v === "string" && /^data:image\/png;base64,[A-Za-z0-9+/=]+$/.test(v);
const CAMPOS_ESPECIAIS = ["tabela", "mapa", "assinatura", "aviso"];

// Tabela para preencher: no celular cada linha vira um cartão; no computador, uma grade
function htmlTabelaEdicao(c, v) {
  const cols = colunasTabela(c), n = cols.length, salvos = Array.isArray(v) ? v : [];
  const cab = `<div class="tab-cab" style="--n:${n}"><span>${escapar(c.rotulo_linha || "")}</span>${cols.map((k) => `<span>${escapar(k.nome)}</span>`).join("")}</div>`;
  const linhas = linhasTabela(c).map((l, i) => {
    const linha = salvos[i] || [];
    const rot = l.livre
      ? `<input class="tab-livre" data-rot value="${escapar(linha[0] ?? "")}" placeholder="${escapar(c.rotulo_linha || "Item")}" aria-label="${escapar(c.rotulo_linha || "Item")} ${i + 1}" maxlength="80">`
      : `<strong data-rot="${escapar(l.rotulo)}">${escapar(l.rotulo)}</strong>`;
    const celulas = cols.map((k, j) => {
      const val = linha[j + 1] ?? "";
      return k.marca
        ? `<button type="button" class="tab-marca ${val ? "marcada" : ""}" data-cel="${j}" aria-pressed="${val ? "true" : "false"}"><span class="tab-nome">${escapar(k.nome)}</span></button>`
        : `<label class="tab-cel"><span class="tab-nome">${escapar(k.nome)}</span><input data-cel="${j}" value="${escapar(val)}" maxlength="200"></label>`;
    }).join("");
    return `<div class="tab-linha" style="--n:${n}"><div class="tab-rot">${rot}</div>${celulas}</div>`;
  }).join("");
  return `<label>${escapar(c.rotulo)}</label><div class="tab-ficha ${cols.length > 5 ? "tab-larga" : ""}" data-c="${escapar(c.id)}" data-tabela>${cab}${linhas}</div>`;
}
// Lê a tabela preenchida; devolve null se estiver toda em branco
function lerTabela(el) {
  let algum = false;
  const linhas = [...el.querySelectorAll(".tab-linha")].map((l) => {
    const rot = l.querySelector("[data-rot]");
    const rotulo = rot.tagName === "INPUT" ? rot.value.trim() : rot.dataset.rot;
    const celulas = [...l.querySelectorAll("[data-cel]")].map((x) => x.tagName === "BUTTON" ? (x.classList.contains("marcada") ? "x" : "") : x.value.trim());
    if (celulas.some(Boolean) || (rot.tagName === "INPUT" && rotulo)) algum = true;
    return [rotulo, ...celulas];
  });
  return algum ? linhas : null;
}

// Desenho do corpo: toque marca um ponto, toque no ponto tira
const pontoMapaHtml = (p) => `<i class="ponto" style="left:${Number(p.x) || 0}%;top:${Number(p.y) || 0}%"></i>`;
function htmlMapaEdicao(c, v) {
  const pts = Array.isArray(v) ? v : [];
  return `<label>${escapar(c.rotulo)}</label><div class="mapa" data-c="${escapar(c.id)}" data-mapa>
    <div class="mapa-img"><img src="${escapar(c.imagem || "corpo.jpg")}" alt="Desenho do corpo" draggable="false">${pts.map(pontoMapaHtml).join("")}</div>
    <div class="mapa-rodape"><small class="dica">Toque no desenho para marcar. Toque numa marca para tirar.</small>
    <button type="button" class="link" data-limpar-mapa>Limpar marcas</button></div></div>`;
}
function lerMapa(el) {
  const pts = [...el.querySelectorAll(".ponto")].map((i) => ({ x: parseFloat(i.style.left), y: parseFloat(i.style.top) }));
  return pts.length ? pts : null;
}
function aoTocarMapa(e) {
  const caixa = e.target.closest(".mapa-img");
  if (!caixa) return;
  if (e.target.classList.contains("ponto")) { e.target.remove(); return; }
  const r = caixa.getBoundingClientRect();
  const x = ((e.clientX - r.left) / r.width) * 100, y = ((e.clientY - r.top) / r.height) * 100;
  caixa.insertAdjacentHTML("beforeend", pontoMapaHtml({ x: x.toFixed(1), y: y.toFixed(1) }));
}

// Quadro de assinatura com o dedo (a imagem fica em canvas._tem / toDataURL)
function ligarQuadro(canvas, inicial) {
  const escala = Math.min(window.devicePixelRatio || 1, 2);
  canvas.width = canvas.clientWidth * escala; canvas.height = canvas.clientHeight * escala;
  const ctx = canvas.getContext("2d");
  ctx.scale(escala, escala);
  ctx.lineWidth = 2.2; ctx.lineCap = "round"; ctx.lineJoin = "round"; ctx.strokeStyle = "#10233f";
  canvas._tem = false;
  if (ehAssinaturaValida(inicial)) {
    const img = new Image();
    img.onload = () => { ctx.drawImage(img, 0, 0, canvas.clientWidth, canvas.clientHeight); canvas._tem = true; };
    img.src = inicial;
  }
  let desenhando = false;
  const ponto = (e) => { const r = canvas.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; };
  canvas.onpointerdown = (e) => { desenhando = true; canvas.setPointerCapture(e.pointerId); ctx.beginPath(); ctx.moveTo(...ponto(e)); };
  canvas.onpointermove = (e) => { if (!desenhando) return; ctx.lineTo(...ponto(e)); ctx.stroke(); canvas._tem = true; };
  canvas.onpointerup = canvas.onpointercancel = () => { desenhando = false; };
}
function htmlAssinaturaEdicao(c) {
  return `<label>${escapar(c.rotulo)}</label><div class="quadro-assinatura quadro-ficha" data-c="${escapar(c.id)}" data-assinatura>
    <canvas aria-label="${escapar(c.rotulo)}"></canvas><span class="linha-assinatura">Assine aqui</span></div>
    <button type="button" class="link" data-limpar-assin>Limpar assinatura</button>`;
}
// Liga os quadros de assinatura de um contêiner (depois que ele ficou visível)
function iniciarAssinaturas(raiz, respostas) {
  raiz.querySelectorAll("[data-assinatura]").forEach((q) => ligarQuadro(q.querySelector("canvas"), respostas?.[q.dataset.c]));
}
const lerAssinatura = (q) => { const c = q.querySelector("canvas"); return c._tem ? c.toDataURL("image/png") : null; };

// Um clique nos botões especiais dentro do formulário da ficha
function aoClicarCamposEspeciais(e) {
  const marca = e.target.closest(".tab-marca");
  if (marca) { const on = marca.classList.toggle("marcada"); marca.setAttribute("aria-pressed", on); return; }
  if (e.target.closest("[data-limpar-mapa]")) { e.target.closest(".mapa").querySelectorAll(".ponto").forEach((i) => i.remove()); return; }
  if (e.target.closest("[data-limpar-assin]")) {
    const q = e.target.closest("[data-limpar-assin]").previousElementSibling;
    ligarQuadro(q.querySelector("canvas"));
    return;
  }
  aoTocarMapa(e);
}

// Texto simples de um valor (resumos e exportações)
function textoValorCampo(c, v) {
  if (CAMPOS_ESPECIAIS.includes(c.tipo)) return "";
  if (v === undefined || v === null || v === "" || (Array.isArray(v) && !v.length)) return "";
  if (Array.isArray(v)) return v.join(", ");
  if (c.tipo === "sim_nao") return v ? "Sim" : "Não";
  if (c.tipo === "data") return String(v).slice(0, 10).split("-").reverse().join("/");
  if (c.tipo === "escala") return v + "/10";
  return String(v) + (c.unidade ? " " + c.unidade : "");
}

// Leitura (tela e PDF): devolve HTML já protegido; vazio se não há resposta
function htmlCampoLeitura(c, v) {
  if (c.tipo === "aviso" || c.tipo === "titulo") return "";
  if (c.tipo === "tabela") {
    if (!Array.isArray(v)) return "";
    const cols = colunasTabela(c);
    const linhas = v.filter((l) => Array.isArray(l) && l.slice(1).some(Boolean));
    if (!linhas.length) return "";
    return `<div class="tab-rolagem"><table class="tab-leitura"><thead><tr><th>${escapar(c.rotulo_linha || "")}</th>${cols.map((k) => `<th>${escapar(k.nome)}</th>`).join("")}</tr></thead><tbody>` +
      linhas.map((l) => `<tr><th>${escapar(l[0])}</th>${cols.map((k, j) => `<td>${k.marca ? (l[j + 1] ? "✓" : "") : escapar(l[j + 1] || "")}</td>`).join("")}</tr>`).join("") + `</tbody></table></div>`;
  }
  if (c.tipo === "mapa") {
    if (!Array.isArray(v) || !v.length) return "";
    return `<div class="mapa-img mapa-leitura"><img src="${escapar(c.imagem || "corpo.jpg")}" alt="Desenho do corpo">${v.map(pontoMapaHtml).join("")}</div>`;
  }
  if (c.tipo === "assinatura") return ehAssinaturaValida(v) ? `<img class="assin-img" src="${v}" alt="Assinatura">` : "";
  return escapar(textoValorCampo(c, v));
}

// Ficha em branco para imprimir e preencher à mão
function htmlCampoBranco(c) {
  const r = escapar(c.rotulo);
  const caixas = (ops) => (ops || []).map((o) => `<span class="cx">☐ ${escapar(o)}</span>`).join(" ");
  switch (c.tipo) {
    case "titulo": return `<h3 class="secao-branco">${r}</h3>`;
    case "aviso": return `<p class="aviso-branco">${r}</p>`;
    case "escolha": case "multipla": return `<div class="campo-branco"><b>${r}</b> ${caixas(c.opcoes)}</div>`;
    case "sim_nao": return `<div class="campo-branco"><b>${r}</b> ${caixas(["Sim", "Não"])}</div>`;
    case "escala": return `<div class="campo-branco"><b>${r}</b> ${Array.from({ length: 11 }, (_, n) => `<span class="cx">${n}</span>`).join(" ")}</div>`;
    case "texto_longo": return `<div class="campo-branco"><b>${r}</b><div class="linhas-branco"></div></div>`;
    case "mapa": return `<div class="campo-branco"><b>${r}</b><div class="mapa-img"><img src="${escapar(c.imagem || "corpo.jpg")}" alt=""></div></div>`;
    case "assinatura": return `<div class="assin-branco"><div class="linha"></div>${r}</div>`;
    case "tabela": {
      const cols = colunasTabela(c);
      return `<div class="campo-branco"><b>${r}</b><table class="tab-leitura tab-branca"><thead><tr><th>${escapar(c.rotulo_linha || "")}</th>${cols.map((k) => `<th>${escapar(k.nome)}</th>`).join("")}</tr></thead><tbody>` +
        linhasTabela(c).map((l) => `<tr><th>${escapar(l.rotulo)}</th>${cols.map(() => "<td></td>").join("")}</tr>`).join("") + `</tbody></table></div>`;
    }
    default: return `<div class="campo-branco"><b>${r}${c.unidade ? " (" + escapar(c.unidade) + ")" : ""}:</b> <span class="traco"></span></div>`;
  }
}

// ---------------------------------------------------------------------
// EXPORTAR DADOS (LGPD: o paciente e a clínica têm direito aos seus dados)
// ---------------------------------------------------------------------
function baixarArquivo(nome, conteudo, tipo) {
  const url = URL.createObjectURL(new Blob([conteudo], { type: tipo }));
  const a = Object.assign(document.createElement("a"), { href: url, download: nome });
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 2000);
}
// Planilha CSV que abre certo no Excel brasileiro (ponto e vírgula e acentos)
function paraCSV(lista, colunas) {
  const cel = (v) => { const s = v == null ? "" : Array.isArray(v) ? v.join(", ") : typeof v === "object" ? JSON.stringify(v) : String(v);
    return /[";\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
  return "\ufeff" + [colunas.map(([, t]) => t).join(";"), ...lista.map((r) => colunas.map(([c]) => cel(r[c])).join(";"))].join("\r\n");
}
const nomeArquivo = (t) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^A-Za-z0-9]+/g, "-").replace(/^-|-$/g, "").toLowerCase();

// Tudo de um paciente, num arquivo JSON
async function exportarPaciente(pacienteId) {
  const tabelas = ["agendamentos", "registros", "fotos", "pagamentos", "pacotes_paciente", "termos_assinados"];
  const [p] = await listarPor("pacientes", "id", pacienteId);
  const dados = { exportado_em: new Date().toISOString(), paciente: p };
  for (const t of tabelas) { try { dados[t] = await listarPor(t, "paciente_id", pacienteId); } catch { dados[t] = "sem permissão"; } }
  dados.observacao = "As fotos estão listadas pelo caminho no armazenamento; os arquivos de imagem são entregues à parte, se solicitados.";
  registrarAuditoria("exportar_paciente", pacienteId);
  baixarArquivo(`dados-${nomeArquivo(p.nome)}-${dataISO()}.json`, JSON.stringify(dados, null, 2), "application/json");
}

// Perfis que podem ver dados clínicos (ficha, evolução, fotos)
const PERFIS_CLINICOS = ["dono", "profissional"];

// Registra na auditoria quem viu ou fez o quê (falha aqui não trava a tela)
async function registrarAuditoria(acao, paciente_id, registro_id = null) {
  if (MODO_DEMO) return;
  const u = await usuarioAtual();
  const { error } = await banco.from("auditoria").insert({ clinica_id: u.clinica_id, acao, paciente_id, registro_id });
  if (error) console.error("auditoria:", error);
}

// Envia foto para a pasta PRIVADA da clínica. Devolve o caminho guardado.
async function enviarFoto(pacienteId, arquivo) {
  const leve = await comprimirImagem(arquivo, 1600, 0.82);   // ~200–400 KB em vez de 3–8 MB
  if (MODO_DEMO) {
    return await new Promise((ok) => { const l = new FileReader(); l.onload = () => ok(l.result); l.readAsDataURL(leve); });
  }
  const u = await usuarioAtual();
  const caminho = `${u.clinica_id}/${pacienteId}/${Date.now()}-${Math.random().toString(36).slice(2, 7)}.jpg`;
  const { error } = await banco.storage.from("fotos").upload(caminho, leve, { contentType: "image/jpeg" });
  if (error) throw error;
  return caminho;
}

// Diminui a foto antes de enviar: maior lado com no máximo "limite" pixels, em JPEG.
// Também corrige a rotação de fotos de celular. Se algo falhar, envia a original.
async function comprimirImagem(arquivo, limite = 1600, qualidade = 0.82) {
  if (!arquivo.type.startsWith("image/") || arquivo.type === "image/svg+xml") return arquivo;
  try {
    const img = await createImageBitmap(arquivo, { imageOrientation: "from-image" });
    const escala = Math.min(1, limite / Math.max(img.width, img.height));
    const canvas = document.createElement("canvas");
    canvas.width = Math.round(img.width * escala);
    canvas.height = Math.round(img.height * escala);
    const ctx = canvas.getContext("2d");
    ctx.fillStyle = "#fff"; ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise((ok) => canvas.toBlob(ok, "image/jpeg", qualidade));
    return blob && blob.size < arquivo.size ? blob : arquivo;
  } catch (erro) {
    console.warn("Não foi possível comprimir a foto:", erro);
    return arquivo;
  }
}

// Foto de produto da loja: pasta pública (aparece na vitrine). Devolve o link.
async function enviarFotoProduto(arquivo) {
  const leve = await comprimirImagem(arquivo, 1200, 0.85);
  if (MODO_DEMO) return await new Promise((ok) => { const l = new FileReader(); l.onload = () => ok(l.result); l.readAsDataURL(leve); });
  const u = await usuarioAtual();
  const caminho = `${u.clinica_id}/${Date.now()}-${Math.random().toString(36).slice(2, 7)}.jpg`;
  const { error } = await banco.storage.from("produtos").upload(caminho, leve, { contentType: "image/jpeg" });
  if (error) throw error;
  return banco.storage.from("produtos").getPublicUrl(caminho).data.publicUrl;
}

// Link temporário (1 hora) para ver uma foto privada
async function linkFoto(caminho) {
  if (MODO_DEMO || caminho.startsWith("data:")) return caminho;
  const { data, error } = await banco.storage.from("fotos").createSignedUrl(caminho, 3600);
  if (error) throw error;
  return data.signedUrl;
}

// Apaga um registro (usado só onde apagar é permitido, ex.: bloqueios).
async function apagar(tabela, id) {
  if (MODO_DEMO) {
    const lista = (await listar(tabela)).filter((r) => r.id !== id);
    localStorage.setItem("demo_" + tabela, JSON.stringify(lista));
    return;
  }
  const { error } = await banco.from(tabela).delete().eq("id", id);
  if (error) throw error;
}


// ---------------------------------------------------------------------
// EXCLUSÕES (as funções do banco apagam também o que depende do registro)
// ---------------------------------------------------------------------
function demoLista(tabela) { return listar(tabela); }
function demoSalvar(tabela, lista) { localStorage.setItem("demo_" + tabela, JSON.stringify(lista)); }

// Agendamento cancelado
async function excluirAgendamento(id) {
  if (MODO_DEMO) {
    demoSalvar("agendamentos", (await demoLista("agendamentos")).filter((a) => a.id !== id));
    return;
  }
  const { error } = await banco.rpc("excluir_agendamento", { p_id: id });
  if (error) throw error;
}
// Todos os cancelados; devolve quantos
async function excluirCancelados() {
  if (MODO_DEMO) {
    const todos = await demoLista("agendamentos");
    demoSalvar("agendamentos", todos.filter((a) => a.status !== "cancelado"));
    return todos.filter((a) => a.status === "cancelado").length;
  }
  const { data, error } = await banco.rpc("excluir_agendamentos_cancelados");
  if (error) throw error;
  return data || 0;
}
// Paciente com tudo o que é dele (fichas, fotos, termos, pacotes, cobranças)
async function excluirPaciente(id) {
  if (MODO_DEMO) {
    for (const t of ["agendamentos", "registros", "fotos", "termos_assinados", "pacotes_paciente", "pagamentos"])
      demoSalvar(t, (await demoLista(t)).filter((r) => r.paciente_id !== id));
    demoSalvar("pacientes", (await demoLista("pacientes")).filter((r) => r.id !== id));
    return;
  }
  const { data, error } = await banco.rpc("excluir_paciente", { p_id: id });
  if (error) throw error;
  if (data?.length) await banco.storage.from("fotos").remove(data).catch((e) => console.error(e));
}
// ---------------------------------------------------------------------
// ESTOQUE E VENDA NO BALCÃO (loja, salão e estética)
// ---------------------------------------------------------------------
// Preço que vale hoje: da variação, senão o promocional, senão o normal
const precoDoProduto = (p, v) => Number(v?.preco ?? p.preco_promocional ?? p.preco ?? 0);
const custoDoProduto = (p, v) => (v?.custo ?? p.custo) == null ? null : Number(v?.custo ?? p.custo);

// tipo: entrada | saida | perda | ajuste (ajuste = contagem: a quantidade é o novo estoque)
async function moverEstoque(produtoId, varianteId, tipo, qtd, custo, motivo) {
  if (MODO_DEMO) {
    const p = (await listar("produtos")).find((x) => x.id === produtoId);
    const v = varianteId ? (await listar("produto_variantes")).find((x) => x.id === varianteId) : null;
    if (!p) throw new Error("Produto não encontrado.");
    const atual = v ? v.estoque : p.estoque;
    if (tipo !== "ajuste" && qtd <= 0) throw new Error("Informe uma quantidade maior que zero.");
    const delta = tipo === "ajuste" ? qtd - atual : tipo === "entrada" ? qtd : -qtd;
    const novo = atual + delta;
    if (novo < 0) throw new Error("O estoque não pode ficar negativo (hoje: " + atual + ").");
    const extra = tipo === "entrada" && custo != null ? { custo } : {};
    if (v) await gravar("produto_variantes", { id: v.id, estoque: novo, ...extra }); else await gravar("produtos", { id: p.id, estoque: novo, ...extra });
    await gravar("movimentos_estoque", { produto_id: p.id, variante_id: varianteId || null, tipo, quantidade: delta, saldo: novo,
      custo_unit: custo ?? null, motivo: motivo || null, criado_em: new Date().toISOString() });
    return novo;
  }
  const { data, error } = await banco.rpc("mover_estoque", { p_produto: produtoId, p_variante: varianteId || null, p_tipo: tipo,
    p_qtd: qtd, p_custo: custo ?? null, p_motivo: motivo || null });
  if (error) throw error;
  return data;
}

// itens: [{ produto, variante, qtd }]; o preço sempre vem do cadastro
async function venderBalcao(itens, { paciente = null, nome = "", pagamento = "dinheiro", desconto = 0, pago = true } = {}) {
  if (!MODO_DEMO) {
    const { data, error } = await banco.rpc("venda_balcao", { p_itens: itens, p_paciente: paciente, p_nome: nome || null,
      p_pagamento: pagamento, p_desconto: desconto || 0, p_pago: pago });
    if (error) throw error;
    return data;
  }
  const prods = await listar("produtos"), vars = await listar("produto_variantes"), pedidos = await listar("pedidos");
  let sub = 0; const linhas = [];
  for (const it of itens) {
    const p = prods.find((x) => x.id === it.produto), v = it.variante ? vars.find((x) => x.id === it.variante) : null;
    if (!p) throw new Error("Um produto não está mais disponível.");
    if (p.controla_estoque !== false && (v ? v.estoque : p.estoque) < it.qtd) throw new Error(`Só há ${v ? v.estoque : p.estoque} de ${p.nome}.`);
    const preco = precoDoProduto(p, v); sub += preco * it.qtd;
    linhas.push({ p, v, qtd: it.qtd, preco });
  }
  const des = Math.min(Math.max(desconto || 0, 0), sub);
  const pac = paciente ? (await listar("pacientes")).find((x) => x.id === paciente) : null;
  const numero = pedidos.reduce((m, x) => Math.max(m, x.numero || 0), 0) + 1;
  const ped = await gravar("pedidos", { numero, paciente_id: paciente, cliente_nome: nome || pac?.nome || "Cliente do balcão",
    cliente_telefone: pac?.telefone || "", entrega: "retirada", subtotal: sub, desconto: des, total: sub - des, pagamento, pago, status: "entregue",
    origem: "balcao", criado_em: new Date().toISOString(), pago_em: pago ? new Date().toISOString() : null });
  for (const l of linhas) {
    await gravar("pedido_itens", { pedido_id: ped.id, produto_id: l.p.id, variante_id: l.v?.id || null, nome: l.p.nome, variante: l.v?.nome || null,
      quantidade: l.qtd, preco_unit: l.preco, total: l.preco * l.qtd, custo_unit: custoDoProduto(l.p, l.v) });
    if (l.p.controla_estoque !== false) {
      const novo = (l.v ? l.v.estoque : l.p.estoque) - l.qtd;
      if (l.v) await gravar("produto_variantes", { id: l.v.id, estoque: novo }); else await gravar("produtos", { id: l.p.id, estoque: novo });
      await gravar("movimentos_estoque", { produto_id: l.p.id, variante_id: l.v?.id || null, tipo: "venda", quantidade: -l.qtd, saldo: novo,
        custo_unit: custoDoProduto(l.p, l.v), motivo: "Pedido " + numero, criado_em: new Date().toISOString() });
    }
  }
  return { ok: true, id: ped.id, numero, total: sub - des };
}

// Pacote vendido + a cobrança dele no financeiro
async function excluirPacotePaciente(id) {
  if (MODO_DEMO) {
    const pacs = await demoLista("pacotes_paciente");
    const pac = pacs.find((x) => x.id === id);
    const ags = await demoLista("agendamentos");
    if (ags.some((a) => a.pacote_paciente_id === id && a.status === "atendido")) throw new Error("Este pacote já tem sessões atendidas. Use Cancelar pacote para manter o histórico.");
    demoSalvar("agendamentos", ags.map((a) => a.pacote_paciente_id === id ? { ...a, pacote_paciente_id: null } : a));
    demoSalvar("pacotes_paciente", pacs.filter((x) => x.id !== id));
    let estavaPaga = false, removida = false;
    if (pac?.pagamento_id) {
      const pgs = await demoLista("pagamentos");
      estavaPaga = pgs.find((g) => g.id === pac.pagamento_id)?.status === "pago";
      removida = pgs.some((g) => g.id === pac.pagamento_id);
      demoSalvar("pagamentos", pgs.filter((g) => g.id !== pac.pagamento_id));
    }
    return { cobranca_removida: removida, estava_paga: estavaPaga };
  }
  const { data, error } = await banco.rpc("excluir_pacote_paciente", { p_id: id });
  if (error) throw error;
  return data;
}

// ---------------------------------------------------------------------
// DATAS (sempre no horário local, nunca em UTC)
// ---------------------------------------------------------------------

// Data de hoje no formato do banco: "2026-12-17"
function dataISO(d = new Date()) {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}
// "2026-12-17" -> objeto Date ao meio-dia (evita erro de fuso)
function paraData(iso) { const [a, m, d] = iso.split("-").map(Number); return new Date(a, m - 1, d, 12); }
// Soma dias a uma data "AAAA-MM-DD"
function somarDias(iso, dias) { const d = paraData(iso); d.setDate(d.getDate() + dias); return dataISO(d); }
// "09:30" -> 570 minutos
function minutos(hora) { const [h, m] = String(hora).slice(0, 5).split(":").map(Number); return h * 60 + m; }
// 570 -> "09:30"
function hora(min) { return `${String(Math.floor(min / 60)).padStart(2, "0")}:${String(min % 60).padStart(2, "0")}`; }
const DIAS_SEMANA = ["Domingo", "Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado"];

// Cria (sem id) ou altera (com id) um registro. Devolve o registro salvo.
async function gravar(tabela, registro) {
  if (MODO_DEMO) {
    const lista = await listar(tabela);
    if (!registro.id) registro.id = "d" + Date.now() + Math.random().toString(36).slice(2, 7);
    const i = lista.findIndex((r) => r.id === registro.id);
    if (i >= 0) lista[i] = { ...lista[i], ...registro }; else lista.push(registro);
    localStorage.setItem("demo_" + tabela, JSON.stringify(lista));
    return registro;
  }
  const { id, ...dados } = registro;
  const consulta = id
    ? banco.from(tabela).update(dados).eq("id", id)
    : banco.from(tabela).insert({ ...dados, clinica_id: (await usuarioAtual()).clinica_id });
  const { data, error } = await consulta.select().single();
  if (error) throw error;
  return data;
}

// Formata número como dinheiro: 150 -> "R$ 150,00"
// Preço zero aparece como "Gratuito"
const textoPreco = (v) => Number(v) === 0 ? "Gratuito" : dinheiro(v);
function dinheiro(valor) {
  return Number(valor).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

// Evita que texto digitado vire HTML na tela
function escapar(texto) {
  return String(texto ?? "").replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
}

// Nomes das modalidades para mostrar na tela
const MODALIDADES = { clinica: "Na clínica", domicilio: "A domicílio", online: "Online" };

// ---------------------------------------------------------------------
// AVISOS NA TELA
// ---------------------------------------------------------------------
function mostrarAviso(texto, tipo = "ok") {
  let caixa = document.getElementById("aviso");
  if (!caixa) {
    caixa = document.createElement("div");
    caixa.id = "aviso";
    document.body.appendChild(caixa);
  }
  caixa.textContent = texto;
  caixa.className = "aviso aviso-" + tipo + " visivel";
  clearTimeout(caixa._tempo);
  caixa._tempo = setTimeout(() => caixa.classList.remove("visivel"), 3000);
}

// Preenche os rodapés: <div data-rodape></div>
document.addEventListener("DOMContentLoaded", () => {
  if (DEMO_LINK && !document.body.classList.contains("sem-faixa-demo")) {
    let faixa = document.getElementById("faixa-demo");
    if (!faixa) { faixa = document.createElement("div"); faixa.id = "faixa-demo"; document.body.prepend(faixa); }
    faixa.className = "faixa-demo";
    const loja = DEMO_LINK === "loja";
    faixa.innerHTML = /(agendar|loja)\.html$/.test(location.pathname)
      ? `Esta é a página que seu cliente vê${loja ? "" : " para agendar"} · <a href="index.html">Voltar ao sistema</a>`
      : `Demonstração com dados fictícios · <a href="${loja ? "loja.html" : "agendar.html"}">${loja ? "Ver a loja online" : "Ver página de agendamento"}</a> · <a href="#" onclick="sair();return false">Sair</a>`;
  }
  document.querySelectorAll("[data-rodape]").forEach((el) => {
    el.className = "rodape-dev";
    el.innerHTML = `Desenvolvido por <strong>${DESENVOLVEDOR}</strong> · <a href="termos-uso.html">Termos de uso e privacidade</a>`;
  });
});

// Registra o service worker (deixa o app instalável no celular)
if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js").catch(() => {});

// ---------------------------------------------------------------------
// TIPO DE NEGÓCIO E PALAVRAS DAS TELAS
// O sistema foi escrito com palavras de clínica. Para outros negócios,
// as telas trocam as palavras sozinhas, conforme o que está salvo em
// clinicas.tipo e clinicas.vocabulario (editável em Configurações).
// ---------------------------------------------------------------------
const PALAVRAS_PADRAO = {
  cliente: "paciente", clientes: "pacientes",
  ficha: "ficha clínica", prontuario: "prontuário", anamnese: "anamnese",
  evolucao: "evolução", plano: "plano de tratamento",
  negocio: "clínica", genero: "a"
};
const TIPOS_NEGOCIO = {
  clinica:  { nome: "Clínica ou consultório de saúde", palavras: {} },
  estetica: { nome: "Estética", palavras: { cliente: "cliente", clientes: "clientes", ficha: "ficha",
              prontuario: "histórico", evolucao: "sessão", negocio: "clínica", genero: "a" } },
  salao:    { nome: "Salão de beleza, barbearia ou esmalteria", palavras: { cliente: "cliente", clientes: "clientes",
              ficha: "ficha", prontuario: "histórico", anamnese: "entrevista", evolucao: "anotação",
              plano: "plano de cuidados", negocio: "salão", genero: "o" } },
  loja:     { nome: "Loja (venda de produtos)", palavras: { cliente: "cliente", clientes: "clientes",
              negocio: "loja", genero: "a" } },
  outro:    { nome: "Outro tipo de negócio", palavras: { cliente: "cliente", clientes: "clientes",
              ficha: "ficha de atendimento", prontuario: "histórico", anamnese: "entrevista", evolucao: "anotação",
              plano: "plano de atendimento", negocio: "empresa", genero: "a" } }
};
// O que cada tipo de negócio recebe (aparece ao escolher o tipo)
const DESCRICAO_TIPO = {
  clinica:  "Agenda, pacientes, ficha clínica e prontuário, termos assinados, pacotes de sessões, financeiro e relatórios.",
  estetica: "Agenda, clientes, fichas de avaliação, termos e contratos, pacotes, profissionais com comissão, venda de produtos (caixa e estoque), financeiro e relatórios.",
  salao:    "Agenda por profissional, clientes, ficha leve da cliente, pacotes, comissão por profissional, venda de produtos (caixa e estoque), financeiro e relatórios.",
  loja:     "Produtos com custo, margem e variações, estoque com entradas e saídas, caixa de balcão, loja online com pedidos, vendas e lucro. Sem agenda e sem ficha.",
  outro:    "Agenda, clientes, fichas de atendimento, pacotes, financeiro e relatórios."
};
// Palavras finais de um negócio: padrão < tipo < o que a dona editou
function palavrasDoNegocio(c) {
  return { ...PALAVRAS_PADRAO, ...(TIPOS_NEGOCIO[c?.tipo]?.palavras || {}), ...(c?.vocabulario || {}) };
}

function plural(palavra) {
  // "ficha da cliente" -> "fichas da cliente": só a parte antes de "de/da/do"
  const partes = palavra.split(/(\s+(?:de|da|do|das|dos)\s+.*)$/);
  const antes = partes[0].split(" ").map((p) =>
    /ão$/.test(p) ? p.replace(/ão$/, "ões") : /[rsz]$/.test(p) ? p + "es" : /l$/.test(p) ? p.replace(/l$/, "is") :
    /m$/.test(p) ? p.replace(/m$/, "ns") : p + "s").join(" ");
  return antes + (partes[1] || "");
}
function mesmaCaixa(modelo, texto) {
  if (modelo.length > 1 && modelo === modelo.toUpperCase()) return texto.toUpperCase();
  return modelo[0] === modelo[0].toUpperCase() ? texto[0].toUpperCase() + texto.slice(1) : texto;
}

let regrasPalavras = [];
function montarRegrasPalavras(c) {
  const v = palavrasDoNegocio(c), p = PALAVRAS_PADRAO, regras = [];
  const L = "\\p{L}";
  const regra = (de, para) => regras.push([new RegExp(`(?<![${L}])(${de})(?![${L}])`, "giu"), para]);
  const troca = (singular, novo, pluralDe, pluralNovo) => {
    if (novo === singular) return;
    regra(pluralDe || plural(singular), (m) => mesmaCaixa(m, pluralNovo || plural(novo)));
    regra(singular, (m) => mesmaCaixa(m, novo));
  };
  troca("ficha clínica", v.ficha, "fichas clínicas");
  troca("plano de tratamento", v.plano, "planos de tratamento");
  troca(p.cliente, v.cliente, p.clientes, v.clientes);
  troca("prontuário", v.prontuario);
  troca("anamnese", v.anamnese);
  troca("evolução", v.evolucao);
  if (v.negocio !== p.negocio || v.genero !== p.genero) {
    regra("dados clínicos|registros clínicos|perfis clínicos", (m) => m.split(" ")[0] + " de atendimento");
    if (v.genero === "o") {
      const art = { a: "o", da: "do", na: "no", pela: "pelo", uma: "um", esta: "este", nesta: "neste", desta: "deste",
        essa: "esse", nessa: "nesse", dessa: "desse", sua: "seu", outra: "outro", nossa: "nosso", "à": "ao", nova: "novo" };
      regras.push([new RegExp(`(?<![${L}])(${Object.keys(art).join("|")})\\s+(clínica)(?![${L}])`, "giu"),
        (m, a, cl) => mesmaCaixa(a, art[a.toLowerCase()]) + " " + mesmaCaixa(cl, v.negocio)]);
      regras.push([new RegExp(`(?<![${L}])(as|das|nas|suas)\\s+(clínicas)(?![${L}])`, "giu"),
        (m, a, cl) => mesmaCaixa(a, { as: "os", das: "dos", nas: "nos", suas: "seus" }[a.toLowerCase()]) + " " + mesmaCaixa(cl, plural(v.negocio))]);
    }
    regra("clínicas", (m) => mesmaCaixa(m, plural(v.negocio)));
    regra("clínica", (m) => mesmaCaixa(m, v.negocio));
  }
  regrasPalavras = regras;
}
function trocarPalavras(texto) {
  if (!texto || !regrasPalavras.length) return texto;
  for (const [re, para] of regrasPalavras) texto = texto.replace(re, para);
  return texto;
}
const NAO_TRADUZIR = "script,style,textarea,[data-sem-traducao],[data-marca]";
function traduzirTela(raiz) {
  if (!regrasPalavras.length || !raiz) return;
  if (raiz.nodeType === 3) {
    if (raiz.parentElement && !raiz.parentElement.closest(NAO_TRADUZIR)) {
      const novo = trocarPalavras(raiz.nodeValue);
      if (novo !== raiz.nodeValue) raiz.nodeValue = novo;
    }
    return;
  }
  if (raiz.nodeType !== 1 || raiz.closest?.(NAO_TRADUZIR)) return;
  const andar = document.createTreeWalker(raiz, NodeFilter.SHOW_TEXT);
  let no;
  while ((no = andar.nextNode())) traduzirTela(no);
  [raiz, ...raiz.querySelectorAll("[placeholder],[title],[aria-label],input[type=button],input[type=submit]")].forEach((el) => {
    if (el.closest(NAO_TRADUZIR)) return;
    ["placeholder", "title", "aria-label"].forEach((a) => {
      const val = el.getAttribute?.(a);
      if (val) { const novo = trocarPalavras(val); if (novo !== val) el.setAttribute(a, novo); }
    });
    if (el.tagName === "INPUT" && /button|submit/.test(el.type)) el.value = trocarPalavras(el.value);
  });
}
let observadorPalavras = null;
function aplicarPalavras(c) {
  if (/admin\.html$/.test(location.pathname)) return; // painel do administrador fica com as palavras originais
  montarRegrasPalavras(c);
  if (!regrasPalavras.length) return;
  const rodar = (fn) => { observadorPalavras?.disconnect(); fn(); observadorPalavras?.observe(document.documentElement, { childList: true, subtree: true, characterData: true }); };
  rodar(() => { traduzirTela(document.body); document.title = trocarPalavras(document.title); });
  if (!observadorPalavras) {
    observadorPalavras = new MutationObserver((mudancas) => rodar(() => mudancas.forEach((m) =>
      m.type === "characterData" ? traduzirTela(m.target) : m.addedNodes.forEach(traduzirTela))));
    observadorPalavras.observe(document.documentElement, { childList: true, subtree: true, characterData: true });
  }
}

// ---------------------------------------------------------------------
// MENU LATERAL (computador) E GAVETA (celular)
// Aparece em todas as telas internas que têm <header class="topo">.
// ---------------------------------------------------------------------
const ICONES = {
  inicio: '<path d="M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>',
  agenda: '<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M8 3v4M16 3v4M3 10h18"/><path d="M8 14h3v3H8z"/>',
  pacientes: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  servicos: '<path d="M12 3l2.4 5 5.6.8-4 3.9.9 5.5L12 15.6 7.1 18.2 8 12.7 4 8.8 9.6 8z"/>',
  pacotes: '<path d="M3 8l9-5 9 5v8l-9 5-9-5z"/><path d="M3 8l9 5 9-5M12 13v8"/>',
  financeiro: '<rect x="2" y="6" width="20" height="13" rx="3"/><path d="M2 10h20"/><circle cx="16.5" cy="14.5" r="1.5"/>',
  relatorios: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  lembretes: '<path d="M21 12a8 8 0 0 1-11.6 7.1L4 21l1.9-5.4A8 8 0 1 1 21 12z"/>',
  modelos: '<rect x="5" y="3" width="14" height="18" rx="2"/><path d="M9 3v3h6V3M9 11h6M9 15h4"/>',
  equipe: '<circle cx="9" cy="8" r="3.5"/><path d="M2 20a7 7 0 0 1 14 0"/><circle cx="17" cy="9" r="2.5"/><path d="M17 14a5 5 0 0 1 5 5"/>',
  configuracoes: '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M2 12h3M19 12h3M4.9 19.1L7 17M17 7l2.1-2.1"/>',
  admin: '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/><path d="M9 12l2 2 4-4"/>',
  sair: '<path d="M15 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3M10 17l5-5-5-5M15 12H3"/>',
  menu: '<path d="M4 6h16M4 12h16M4 18h16"/>',
  whatsapp: '<path d="M4 20l1.3-3.9A8.5 8.5 0 1 1 8 19z"/><path d="M9 9.5c0 3 2.5 5.5 5.5 5.5l1.2-1.4-2-1-1 .8c-1-.4-1.8-1.2-2.2-2.2l.8-1-1-2z"/>',
  instagram: '<rect x="3" y="3" width="18" height="18" rx="5"/><circle cx="12" cy="12" r="4"/><circle cx="17.5" cy="6.5" r="1"/>',
  mapa: '<path d="M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>',
  relogio: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  casa: '<path d="M3 11l9-7 9 7"/><path d="M5 10v10h14V10"/>',
  selo: '<circle cx="12" cy="9" r="6"/><path d="M8.5 14L7 22l5-3 5 3-1.5-8"/>',
  sacola: '<path d="M5 8h14l-1.2 12.1a1 1 0 0 1-1 .9H7.2a1 1 0 0 1-1-.9z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
  etiqueta: '<path d="M3 12V4a1 1 0 0 1 1-1h8l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.5"/>',
  loja: '<path d="M4 9l1.5-5h13L20 9"/><path d="M4 9v11h16V9"/><path d="M4 9a2.7 2.7 0 0 0 5.3 0 2.7 2.7 0 0 0 5.4 0 2.7 2.7 0 0 0 5.3 0"/><path d="M10 20v-5h4v5"/>',
  sino: '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10 21a2 2 0 0 0 4 0"/>'
};
const icone = (nome) => `<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICONES[nome] || ""}</svg>`;

const MENU = [
  { href: "index.html", nome: "Início", icone: "inicio" },
  { href: "pedidos.html", nome: "Pedidos", icone: "sacola", tipos: ["loja"], dica: "Pedidos da loja online" },
  { href: "caixa.html", nome: "Caixa", icone: "financeiro", tipos: ["loja", "salao", "estetica"], dica: "Venda no balcão" },
  { href: "produtos.html", nome: "Produtos", icone: "etiqueta", tipos: ["loja", "salao", "estetica"], dica: "Cadastro, preço de custo e margem" },
  { href: "estoque.html", nome: "Estoque", icone: "pacotes", tipos: ["loja", "salao", "estetica"], perfis: ["dono", "recepcao", "admin_sistema"], dica: "Entradas, saídas e alertas" },
  { href: "vendas.html", nome: "Vendas e lucro", icone: "relatorios", tipos: ["loja", "salao", "estetica"], perfis: ["dono", "admin_sistema"], dica: "Venda de produtos: faturamento, lucro e mais vendidos" },
  { href: "agenda.html", nome: "Agenda", icone: "agenda", modulo: "agenda", semLoja: true, dica: "Atendimentos do dia e da semana" },
  { href: "proximos.html", nome: "Próximos", icone: "lembretes", modulo: "agenda", semLoja: true, dica: "Lista dos próximos agendamentos" },
  { href: "pacientes.html", nome: "Pacientes", icone: "pacientes", modulo: "pacientes", dica: "Cadastro, ficha e termos" },
  { href: "servicos.html", nome: "Serviços", icone: "servicos", modulo: "servicos", semLoja: true, dica: "Preços, duração e categorias" },
  { href: "pacotes.html", nome: "Pacotes", icone: "pacotes", modulo: "pacotes", semLoja: true, dica: "Sessões usadas e restantes" },
  { href: "profissionais.html", nome: "Profissionais", icone: "equipe", tipos: ["salao", "estetica"], perfis: ["dono", "recepcao", "admin_sistema"], dica: "Quem atende e a comissão de cada um" },
  { href: "comissoes.html", nome: "Comissões", icone: "financeiro", tipos: ["salao", "estetica"], perfis: ["dono", "admin_sistema"], dica: "Quanto cada profissional ganhou no período" },
  { href: "financeiro.html", nome: "Financeiro", icone: "financeiro", modulo: "financeiro", semLoja: true, perfis: ["dono", "recepcao", "admin_sistema"], dica: "Recebimentos, a receber e recibos" },
  { href: "relatorios.html", nome: "Relatórios", icone: "relatorios", modulo: "relatorios", semLoja: true, perfis: ["dono", "admin_sistema"], dica: "Faturamento, faltas e pacientes" },
  { href: "lembretes.html", nome: "Lembretes", icone: "lembretes", modulo: "lembretes", semLoja: true, dica: "WhatsApp de amanhã, aniversários e retornos" },
  { href: "modelos.html", nome: "Modelos de ficha", icone: "modelos", modulo: "ficha", semLoja: true, perfis: ["dono", "admin_sistema"], dica: "Perguntas da anamnese, avaliação e evolução" },
  { href: "equipe.html", nome: "Equipe", icone: "equipe", perfis: ["dono", "admin_sistema"], dica: "Usuários, perfis e convites" },
  { href: "configuracoes.html", nome: "Configurações", icone: "configuracoes", perfis: ["dono", "admin_sistema"], dica: "Marca, horários, online e recibo" },
  { href: "admin.html", nome: "Painel do administrador", icone: "admin", perfis: ["admin_sistema"], dica: "Empresas clientes, módulos e suporte" }
];
const NOMES_PERFIL = { dono: "Dona", profissional: "Profissional", recepcao: "Recepção", admin_sistema: "Administrador" };

// Itens do menu que este usuário vê nesta empresa
function itensMenu(clinica, usuario) {
  const perfil = usuario?.perfil;
  const loja = clinica?.tipo === "loja";
  return MENU.filter((i) => !(i.href === "modelos.html" && clinica?.tipo === "salao"))
    .filter((i) => (i.tipos ? i.tipos.includes(clinica?.tipo) : !(loja && i.semLoja))).filter((i) => (!i.perfis || i.perfis.includes(perfil)) &&
    (!i.modulo || perfil === "admin_sistema" || moduloAtivo(clinica, i.modulo)));
}

function montarMoldura(c) {
  const topo = document.querySelector("header.topo");
  if (!topo || document.body.classList.contains("sem-lateral")) return;
  const atual = location.pathname.split("/").pop() || "index.html";
  const itens = itensMenu(c, usuarioGuardado);
  const logo = c.logo_url ? `<img src="${escapar(logoMostrada(c.logo_url))}" alt="">` : `<span class="logo-iniciais">${iniciais(c.nome)}</span>`;
  let lateral = document.getElementById("lateral");
  if (!lateral) {
    lateral = document.createElement("aside");
    lateral.id = "lateral"; lateral.className = "lateral";
    document.body.prepend(lateral);
    const fundo = document.createElement("div");
    fundo.className = "lateral-fundo"; fundo.onclick = () => document.body.classList.remove("gaveta-aberta");
    document.body.prepend(fundo);
    // Botão de menu no topo (celular); a seta para o início some, o menu já leva lá
    const botao = document.createElement("button");
    botao.type = "button"; botao.className = "botao-gaveta"; botao.setAttribute("aria-label", "Abrir menu");
    botao.innerHTML = icone("menu");
    botao.onclick = () => document.body.classList.add("gaveta-aberta");
    topo.prepend(botao);
    topo.querySelectorAll('a[href="index.html"]').forEach((a) => a.classList.add("seta-inicio"));
    document.body.classList.add("com-lateral");
  }
  lateral.innerHTML = `
    <div class="lateral-marca">
      <div class="lateral-logo">${logo}</div>
      <strong>${escapar(c.nome)}</strong>
      ${c.slogan ? `<small>${escapar(c.slogan)}</small>` : ""}
    </div>
    <nav class="lateral-menu">${itens.map((i) =>
      `<a href="${i.href}" class="${i.href === atual ? "ativo" : ""}">${icone(i.icone)}<span>${i.nome}</span></a>`).join("")}</nav>
    <div class="lateral-pe">
      ${usuarioGuardado ? `<div class="lateral-usuario"><span class="avatar">${iniciais(usuarioGuardado.nome || "?")}</span>
        <div><strong>${escapar((usuarioGuardado.nome || "").split(" ")[0])}</strong><small>${NOMES_PERFIL[usuarioGuardado.perfil] || ""}</small></div></div>` : ""}
      ${"Notification" in window && Notification.permission === "default" && (moduloAtivo(c, "online") || c.tipo === "loja") ? `<button type="button" class="lateral-avisos" onclick="ativarAvisos(this)">${icone("sino")} Ligar avisos de pedidos</button>` : ""}
      <button type="button" class="lateral-sair" onclick="sair()">${icone("sair")} Sair</button>
      <div class="lateral-dev">${DESENVOLVEDOR}</div>
    </div>`;
}

// ---------------------------------------------------------------------
// AVISO DE PEDIDOS DO AGENDAMENTO ONLINE
// Com o app aberto (ou em segundo plano), confere a cada minuto se
// chegou pedido novo: mostra aviso, notificação e um contador no menu.
// ---------------------------------------------------------------------
let vigiaPedidos = null;
function vigiarPedidos(c) {
  const loja = c.tipo === "loja";
  if (vigiaPedidos || !usuarioGuardado || (!loja && !moduloAtivo(c, "online")) || /admin\.html$/.test(location.pathname)) return;
  const pagina = loja ? "pedidos.html" : "agenda.html";
  const chave = "pedidos_vistos_" + c.id;
  const conferir = async () => {
    try {
      const lista = loja ? await listarPor("pedidos", "status", "novo")
        : (await listarPor("agendamentos", "status", "solicitado")).filter((a) => a.data >= dataISO());
      const n = lista.length;
      document.querySelectorAll(`.lateral-menu a[href="${pagina}"]`).forEach((a) => {
        a.querySelector(".contador")?.remove();
        if (n) a.insertAdjacentHTML("beforeend", `<span class="contador">${n}</span>`);
      });
      document.querySelector(".botao-gaveta")?.classList.toggle("tem-aviso", n > 0);
      const vistos = new Set(JSON.parse(localStorage.getItem(chave) || "[]"));
      const novos = lista.filter((a) => !vistos.has(a.id));
      localStorage.setItem(chave, JSON.stringify(lista.map((a) => a.id)));
      if (!novos.length || localStorage.getItem(chave + "_iniciado") !== "1") { localStorage.setItem(chave + "_iniciado", "1"); return; }
      const texto = loja ? (novos.length === 1 ? `Novo pedido nº ${novos[0].numero} na loja` : `${novos.length} novos pedidos na loja`)
        : novos.length === 1 ? "Novo pedido de agendamento online" : `${novos.length} novos pedidos de agendamento online`;
      mostrarAviso(texto + (loja ? ". Veja em Pedidos." : ". Veja na Agenda."));
      if ("Notification" in window && Notification.permission === "granted") {
        const reg = await navigator.serviceWorker?.getRegistration();
        const opcoes = { body: loja ? "Toque para ver o pedido." : "Toque para abrir a agenda e confirmar.", icon: "icone-192.png", badge: "icone-192.png", tag: "pedidos",
          data: { url: loja ? "pedidos.html" : "agenda.html?data=" + novos[0].data } };
        reg ? reg.showNotification(texto, opcoes) : new Notification(texto, opcoes);
      }
    } catch (e) { console.error(e); }
  };
  conferir();
  vigiaPedidos = setInterval(conferir, 60000);
  document.addEventListener("visibilitychange", () => { if (!document.hidden) conferir(); });
}
async function ativarAvisos(botao) {
  if (!("Notification" in window)) { mostrarAviso("Este navegador não mostra notificações.", "erro"); return; }
  const r = await Notification.requestPermission();
  mostrarAviso(r === "granted" ? "Avisos ligados neste aparelho." : "Avisos não autorizados. Libere nas configurações do navegador.", r === "granted" ? "ok" : "erro");
  if (r !== "default") botao?.remove();
}


// ---------------------------------------------------------------------
// PIX "COPIA E COLA" (padrão do Banco Central, Pix estático com valor)
// ---------------------------------------------------------------------
function semAcento(t) { return String(t || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^A-Za-z0-9 ]/g, "").toUpperCase(); }
function crc16(txt) {
  let crc = 0xFFFF;
  for (let i = 0; i < txt.length; i++) {
    crc ^= txt.charCodeAt(i) << 8;
    for (let j = 0; j < 8; j++) crc = crc & 0x8000 ? (crc << 1) ^ 0x1021 : crc << 1;
    crc &= 0xFFFF;
  }
  return crc.toString(16).toUpperCase().padStart(4, "0");
}
// Chave como o Pix espera: telefone com +55, CPF/CNPJ só números, e-mail minúsculo
function chavePix(chave, tipo) {
  const c = String(chave || "").trim();
  if (tipo === "telefone") return "+55" + c.replace(/\D/g, "").replace(/^55(?=\d{10,11}$)/, "");
  if (tipo === "cpf") return c.replace(/\D/g, "");
  if (tipo === "email") return c.toLowerCase();
  return c;
}
function pixCopiaECola({ chave, tipo, nome, cidade, valor, txid }) {
  const campo = (id, v) => id + String(v.length).padStart(2, "0") + v;
  const conta = campo("00", "br.gov.bcb.pix") + campo("01", chavePix(chave, tipo));
  const carga = campo("00", "01") + campo("26", conta) + campo("52", "0000") + campo("53", "986") +
    (valor ? campo("54", Number(valor).toFixed(2)) : "") + campo("58", "BR") +
    campo("59", semAcento(nome).slice(0, 25) || "LOJA") + campo("60", semAcento(cidade).slice(0, 15) || "BRASIL") +
    campo("62", campo("05", (semAcento(txid).replace(/ /g, "") || "***").slice(0, 25))) + "6304";
  return carga + crc16(carga);
}
// Desenha o QR Code do Pix (biblioteca leve, carregada só quando precisa)
async function desenharQR(elemento, texto) {
  try {
    if (!window.QRCode) await new Promise((ok, erro) => {
      const sc = document.createElement("script");
      sc.src = "https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js";
      sc.onload = ok; sc.onerror = erro; document.head.appendChild(sc);
    });
    elemento.innerHTML = "";
    new QRCode(elemento, { text: texto, width: 220, height: 220, correctLevel: QRCode.CorrectLevel.M });
  } catch (e) { elemento.innerHTML = '<p class="dica">Use o Pix copia e cola abaixo.</p>'; }
}
const STATUS_PEDIDO = { novo: "Novo", separando: "Separando", saiu: "Saiu para entrega", pronto: "Pronto para retirar", entregue: "Entregue", cancelado: "Cancelado" };
const PAGAMENTO_PEDIDO = { pix: "Pix", cartao: "Cartão na entrega/retirada", dinheiro: "Dinheiro na entrega/retirada" };


// ---------------------------------------------------------------------
// COBRAR: Pix com QR Code e copia e cola + link de cartão (opcional),
// com mensagem pronta para o WhatsApp do cliente.
// ---------------------------------------------------------------------
async function abrirCobranca({ valor, descricao, telefone, nome, txid }) {
  const c = await carregarClinica(), l = c.loja || {};
  let jan = document.getElementById("janela-cobranca");
  if (!jan) {
    jan = document.createElement("div");
    jan.id = "janela-cobranca"; jan.className = "janela";
    jan.addEventListener("click", (e) => { if (e.target === jan) jan.classList.add("oculto"); });
    document.body.appendChild(jan);
  }
  const pix = l.pix_chave ? pixCopiaECola({ chave: l.pix_chave, tipo: l.pix_tipo, nome: l.pix_nome || c.nome, cidade: l.pix_cidade || c.cidade || "Fortaleza",
    valor, txid: txid || "COBRANCA" }) : "";
  const tel = String(telefone || "").replace(/\D/g, "");
  jan.innerHTML = `<div class="cartao janela-caixa cobranca">
    <h2>Cobrar ${dinheiro(valor)}</h2>
    <p class="dica">${escapar(descricao || "")}${nome ? " · " + escapar(nome) : ""}</p>
    ${pix ? `<div class="caixa-pix"><div class="qr-pix" id="qr-cobranca"></div>
        <label>Pix copia e cola</label><textarea readonly rows="3" id="pix-cobranca">${pix}</textarea>
        <button type="button" class="secundario largo" onclick="copiarTexto(document.getElementById('pix-cobranca').value,'Código Pix copiado!')">Copiar código Pix</button>
        <small class="dica">Mostre o QR na tela para o cliente ler, ou mande o código pelo WhatsApp.</small></div>`
      : `<p class="aviso-loja">Cadastre sua chave Pix em Configurações → Recebimento por Pix para gerar o QR Code.</p>`}
    <label for="link-cartao">Link de pagamento no cartão (opcional)</label>
    <input id="link-cartao" placeholder="Cole aqui o link criado no app da sua maquininha ou banco" >
    <small class="dica">Ex.: link de pagamento do Mercado Pago, InfinitePay, PagBank ou outro. O cliente paga no cartão pelo celular.</small>
    <div class="botoes-janela">
      <button type="button" class="secundario" onclick="document.getElementById('janela-cobranca').classList.add('oculto')">Fechar</button>
      <span style="flex:1"></span>
      ${tel ? `<button type="button" id="botao-cobrar-whats">Enviar no WhatsApp</button>` : ""}
    </div></div>`;
  jan.classList.remove("oculto");
  if (pix) desenharQR(document.getElementById("qr-cobranca"), pix);
  document.getElementById("botao-cobrar-whats")?.addEventListener("click", () => {
    const link = document.getElementById("link-cartao").value.trim();
    const texto = `Olá${nome ? ", " + nome.split(" ")[0] : ""}! Segue a cobrança de ${dinheiro(valor)}${descricao ? " (" + descricao + ")" : ""}.` +
      (pix ? `\n\nPix copia e cola:\n${pix}` : "") + (link ? `\n\nPara pagar no cartão: ${link}` : "") +
      `\n\nDepois, é só mandar o comprovante aqui. Obrigado!`;
    window.open(`https://wa.me/55${tel}?text=${encodeURIComponent(texto)}`, "_blank");
  });
}
async function copiarTexto(texto, aviso) {
  try { await navigator.clipboard.writeText(texto); mostrarAviso(aviso || "Copiado!"); }
  catch { mostrarAviso("Não foi possível copiar. Selecione e copie.", "erro"); }
}


// ---------- CEP (ViaCEP, gratuito) ----------
async function consultarCep(cep) {
  try {
    const r = await fetch(`https://viacep.com.br/ws/${String(cep).replace(/\D/g, "")}/json/`);
    const d = await r.json();
    if (d.erro) return null;
    return { rua: d.logradouro || "", bairro: d.bairro || "", cidade: d.localidade || "", uf: d.uf || "" };
  } catch { return null; }
}
// Liga um campo de CEP: coloca a máscara e, com 8 números, chama aoAchar({rua, bairro, cidade, uf})
function ligarCep(input, aoAchar) {
  if (!input) return;
  input.addEventListener("input", async () => {
    const n = input.value.replace(/\D/g, "").slice(0, 8);
    input.value = n.length > 5 ? n.slice(0, 5) + "-" + n.slice(5) : n;
    if (n.length < 8) return;
    const d = await consultarCep(n);
    if (d) aoAchar(d); else mostrarAviso("CEP não encontrado.", "erro");
  });
}

// ---------- Cores a partir da logo ----------
function hslParaHex(h, s, l) {
  h = ((h % 360) + 360) % 360; s = Math.max(0, Math.min(1, s)); l = Math.max(0, Math.min(1, l));
  const k = (n) => (n + h / 30) % 12, a = s * Math.min(l, 1 - l);
  const f = (n) => l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)));
  return "#" + [f(0), f(8), f(4)].map((x) => Math.round(x * 255).toString(16).padStart(2, "0")).join("").toUpperCase();
}
// Lê a logo (arquivo ou endereço) e devolve as 7 cores do app, na ordem de CORES: principal, topo, clara, fundo, texto, destaque, detalhe
async function coresDaLogo(fonte) {
  let img;
  if (typeof fonte === "string") {
    img = await new Promise((ok, falha) => { const i = new Image(); i.crossOrigin = "anonymous"; i.onload = () => ok(i); i.onerror = falha; i.src = fonte; });
  } else img = await createImageBitmap(fonte);
  const T = 64, c = document.createElement("canvas"); c.width = T; c.height = T;
  const x = c.getContext("2d", { willReadFrequently: true }); x.drawImage(img, 0, 0, T, T);
  const px = x.getImageData(0, 0, T, T).data, baldes = {};
  let escuros = 0, total = 0;
  for (let i = 0; i < px.length; i += 4) {
    const [r, g, b, al] = [px[i] / 255, px[i + 1] / 255, px[i + 2] / 255, px[i + 3]];
    if (al < 200) continue;
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn;
    if (l > 0.93) continue;                       // fundo branco
    total++; if (l < 0.25) escuros++;
    const s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1));
    if (s < 0.25) continue;                       // cinzas não definem a marca
    let h = d === 0 ? 0 : mx === r ? ((g - b) / d) % 6 : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
    h = (h * 60 + 360) % 360;
    const k = Math.round(h / 15) % 24;
    baldes[k] = baldes[k] || { n: 0, h: 0, s: 0, l: 0 };
    baldes[k].n += s; baldes[k].h += h * s; baldes[k].s += s * s; baldes[k].l += l * s;
  }
  let melhor = null;
  for (const b of Object.values(baldes)) if (!melhor || b.n > melhor.n) melhor = b;
  let h, s;
  if (melhor && melhor.n > 8) { h = melhor.h / melhor.n; s = Math.min(0.85, Math.max(0.45, melhor.s / melhor.n)); }
  else { h = 215; s = 0.2; }                      // logo preta, branca ou cinza: azul-acinzentado discreto
  const principal = hslParaHex(h, s, 0.36);
  const topo = hslParaHex(h, Math.min(s, 0.6), 0.16);
  return [principal, topo, hslParaHex(h, Math.min(s, 0.7), 0.92), hslParaHex(h, 0.2, 0.975),
    hslParaHex(h, 0.25, 0.14), hslParaHex(h + 180, 0.6, 0.5), hslParaHex(h + 35, 0.5, 0.6)];
}
