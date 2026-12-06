// Renova Campo: guarda o app no aparelho para abrir sem internet. Só arquivos do próprio app (/campo/);
// chamadas ao servidor (Supabase) nunca passam pelo cache.
const CACHE = 'renova-campo-v2';
self.addEventListener('install', (e) => { e.waitUntil(caches.open(CACHE).then((c) => c.addAll(['/campo/', '/campo/modelos_painel.json', '/campo/dominio.js', '/campo/fichas_itens.json', '/campo/marcas.json', '/campo/logo_renova_branco.png', '/campo/icon-192.png']))); self.skipWaiting(); });
self.addEventListener('activate', (e) => { e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin || !u.pathname.startsWith('/campo/')) return;
  const pagina = e.request.mode === 'navigate';
  e.respondWith((async () => {
    const c = await caches.open(CACHE);
    if (pagina) {   // página: rede primeiro (versão nova), sem rede usa a guardada
      try { const r = await fetch(e.request); c.put('/campo/', r.clone()); return r; } catch { return (await c.match('/campo/')) || Response.error(); }
    }
    // regras do app (dominio.js, fichas, modelos): rede primeiro para pegar a versão nova; sem rede, a guardada
    if (/\/(dominio\.js|fichas_itens\.json|marcas\.json|modelos_painel\.json)$/.test(u.pathname)) {
      try { const r = await fetch(e.request); if (r.ok) c.put(e.request, r.clone()); return r; } catch { return (await c.match(e.request)) || Response.error(); }
    }
    const g = await c.match(e.request);
    if (g) return g;
    const r = await fetch(e.request);
    if (r.ok) c.put(e.request, r.clone());
    return r;
  })());
});
