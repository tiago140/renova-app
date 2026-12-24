// Renova Campo: guarda o app no aparelho para abrir sem internet. Só arquivos do próprio app (/iphone/);
// chamadas ao servidor (Supabase) nunca passam pelo cache.
const CACHE = 'renova-campo-v39';
self.addEventListener('install', (e) => { e.waitUntil(caches.open(CACHE).then((c) => c.addAll(['/iphone/', '/iphone/modelos_painel.json', '/iphone/dominio.js', '/iphone/fichas_itens.json', '/iphone/marcas.json', '/iphone/logo_renova_branco.png', '/iphone/icon-192.png', '/iphone/icon-180.png']))); self.skipWaiting(); });
self.addEventListener('activate', (e) => { e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin || !u.pathname.startsWith('/iphone/')) return;
  const pagina = e.request.mode === 'navigate';
  e.respondWith((async () => {
    const c = await caches.open(CACHE);
    if (pagina) {   // página: rede primeiro (versão nova), sem rede usa a guardada
      try { const r = await fetch(e.request); c.put('/iphone/', r.clone()); return r; } catch { return (await c.match('/iphone/')) || Response.error(); }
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

// Notificações: tocar abre (ou traz para a frente) o app.
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((cs) => { const c = cs.find((x) => x.url.includes('/iphone/')); return c ? c.focus() : self.clients.openWindow('/iphone/'); }));
});
// Aviso enviado pelo servidor (push), quando existir: mostra mesmo com o app fechado.
self.addEventListener('push', (e) => {
  let d = {}; try { d = e.data ? e.data.json() : {}; } catch (_) { d = { corpo: e.data ? e.data.text() : '' }; }
  e.waitUntil(self.registration.showNotification(d.titulo || 'Renova Vistoria', { body: d.corpo || '', icon: '/iphone/icon-192.png', badge: '/iphone/icon-192.png', tag: d.tag || undefined }));
});
