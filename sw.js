// =====================================================================
// sw.js — Service worker: deixa o app instalável e abrindo mais rápido.
// Sempre que publicar mudanças, aumente o número da VERSAO.
// =====================================================================
const VERSAO = "clinica-v104";
const ARQUIVOS = ["index.html", "configuracoes.html", "servicos.html", "pacientes.html", "agenda.html", "ficha.html", "modelos.html", "financeiro.html", "pacotes.html", "agendar.html", "termos.html", "termo.html", "equipe.html", "admin.html", "cadastro.html", "relatorios.html", "prontuario.html", "antes-depois.html", "lembretes.html", "recibo.html", "termos-uso.html", "nova-senha.html", "conheca.html", "pacote.html", "loja.html", "produtos.html", "pedidos.html", "proximos.html", "caixa.html", "estoque.html", "vendas.html", "profissionais.html", "comissoes.html", "corpo.jpg", "estilo.css", "comum.js", "config.js",
                  "manifest.json", "icone-192.png", "icone-512.png"];

self.addEventListener("install", (e) => {
  e.waitUntil(caches.open(VERSAO).then((c) => c.addAll(ARQUIVOS)));
  self.skipWaiting();
});

self.addEventListener("activate", (e) => {
  e.waitUntil(caches.keys().then((nomes) =>
    Promise.all(nomes.filter((n) => n !== VERSAO).map((n) => caches.delete(n)))));
  self.clients.claim();
});

// Busca primeiro na internet (dados sempre atualizados); sem internet, usa a cópia.
self.addEventListener("fetch", (e) => {
  if (e.request.method !== "GET" || !e.request.url.startsWith(self.location.origin)) return;
  e.respondWith(
    fetch(e.request)
      .then((r) => { const copia = r.clone(); caches.open(VERSAO).then((c) => c.put(e.request, copia)); return r; })
      .catch(() => caches.match(e.request))
  );
});

// Toque na notificação de pedido novo: abre a agenda
self.addEventListener("notificationclick", (e) => {
  e.notification.close();
  const url = e.notification.data?.url || "agenda.html";
  e.waitUntil(clients.matchAll({ type: "window", includeUncontrolled: true }).then((lista) => {
    const aberta = lista.find((c) => "focus" in c);
    if (aberta) { aberta.navigate(url); return aberta.focus(); }
    return clients.openWindow(url);
  }));
});
