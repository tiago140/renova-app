// Serviços do escritório usados pelo app (os mesmos RPCs do Android): assinatura, visita frustrada, recusa,
// situação/refazer do painel, correções offline, limpeza do aparelho, perfil, histórico do imóvel, alertas.
import { banco, caminhoNoServidor, hashTexto, pasta, snapshot, type Registro } from './banco';
import { dominio } from './dominio';
import { confirmadaEm, emailAtual, encerrarBackups, posicao, sb, sessaoOuErro, TEMPO_BACKUP } from './servidor';

const on = () => navigator.onLine;
const aparelho = () => (/iPhone|iPad/.test(navigator.userAgent) ? 'iPhone (webapp)' : 'Navegador (webapp)');

// ---------- assinatura ----------
export const termoVersao = '2026-11-16';
export const termoAssinatura = 'Autorizo a Renova Vistorias a usar esta assinatura nos laudos das vistorias que eu concluir neste aplicativo. Ela só é aplicada quando eu mesmo confirmo "Assinar e concluir" em cada vistoria, e cada assinatura fica registrada com data, hora, local e aparelho. Posso refazer a assinatura quando quiser.';
const ch = async (k: string) => `assinatura_${k}_${((await emailAtual()) ?? '').toLowerCase()}`;
export async function tenhoAssinatura() {
  if ((await banco.chave(await ch('tem'))) || (await banco.chave(await ch('cadastro')))) return true;
  if (!on()) return false;
  try { const r = await sb.rpc('rv_assinatura_minha'); if ((r.data as { tem?: boolean } | null)?.tem) { await banco.guardarChave(await ch('tem'), true); return true; } } catch { /* */ }
  return false;
}
export async function cadastrarAssinatura(tracos: number[][][]) { await banco.guardarChave(await ch('cadastro'), { tracos, termo: termoVersao }); enviarAssinaturas(); }
export async function registrarAssinatura(r: Registro, metodo: string) {
  const pos = await posicao(); const k = await ch('fila');
  const fila = ((await banco.chave<Record<string, unknown>[]>(k)) ?? []).filter((e) => e.vistoria !== r.vistoria.id);
  fila.push({ vistoria: r.vistoria.id, metodo, em: new Date().toISOString(), lat: pos?.lat ?? null, lng: pos?.lng ?? null, hash: await hashTexto(JSON.stringify(snapshot(r))) });
  await banco.guardarChave(k, fila); return pos;
}
let enviandoAss = false;
export async function enviarAssinaturas() {
  if (enviandoAss || !on()) return; enviandoAss = true;
  try {
    const kc = await ch('cadastro'); const c = await banco.chave<{ tracos: unknown; termo: string }>(kc);
    if (c) { const g = await sb.rpc('rv_assinatura_cadastrar', { p_tracos: c.tracos, p_termo: c.termo, p_aparelho: aparelho() }); if (g.error) return; await banco.guardarChave(kc, null); await banco.guardarChave(await ch('tem'), true); }
    const kf = await ch('fila'); const fila = (await banco.chave<Record<string, unknown>[]>(kf)) ?? []; const resto: Record<string, unknown>[] = [];
    for (const e of fila) { const g = await sb.rpc('rv_assinar_vistoria', { p_vistoria: e.vistoria, p_metodo: e.metodo, p_assinado_em: e.em, p_lat: e.lat, p_lng: e.lng, p_aparelho: aparelho(), p_hash: e.hash }); if (g.error) resto.push(e); }
    await banco.guardarChave(kf, resto);
  } catch { /* tenta depois */ } finally { enviandoAss = false; }
}

// ---------- visita frustrada / recusa ----------
export const motivosFrustrada: Record<string, string> = { morador_ausente: 'Inquilino/morador não apareceu ou atrasou', sem_acesso: 'Chave não abre / sem acesso ao imóvel', imovel_impedido: 'Imóvel impedido (obra, ocupado, em uso)', cancelada_na_hora: 'Cancelada na hora pelo cliente' };
interface Frustrada { agenda_id: string; motivo: string; obs: string; em: string; lat: number | null; lng: number | null; foto: string }
export async function registrarFrustrada(agendaId: string, motivo: string, obs: string, foto: Blob) {
  const pos = await posicao(); const em = new Date().toISOString(); const k = `frustrada:${agendaId}`;
  await banco.guardarArquivo(k, foto);
  const fila = ((await banco.chave<Frustrada[]>('frustradas')) ?? []).filter((f) => f.agenda_id !== agendaId);
  fila.push({ agenda_id: agendaId, motivo, obs, em, lat: pos?.lat ?? null, lng: pos?.lng ?? null, foto: k });
  await banco.guardarChave('frustradas', fila); await enviarFrustradas();
}
export async function enviarFrustradas() {
  if (!on()) return; const fila = (await banco.chave<Frustrada[]>('frustradas')) ?? []; const resto: Frustrada[] = [];
  for (const f of fila) {
    try {
      const b = await banco.arquivo(f.foto); const caminho = `frustradas/${f.agenda_id}/${Date.parse(f.em)}.jpg`;
      if (b) { const up = await sb.storage.from('vistorias').upload(caminho, b, { contentType: 'image/jpeg', upsert: true }); if (up.error && !/exists/i.test(up.error.message)) throw up.error; }
      const g = await sb.rpc('rv_app_frustrada_registrar', { agenda_id: f.agenda_id, motivo: f.motivo, foto_path: caminho, registrada_em: f.em, obs: f.obs || null, lat: f.lat, lng: f.lng });
      if (g.error) throw g.error; await banco.apagarArquivo(f.foto);
    } catch { resto.push(f); }
  }
  await banco.guardarChave('frustradas', resto);
}
export const frustradasPendentes = async () => new Set(((await banco.chave<Frustrada[]>('frustradas')) ?? []).map((f) => f.agenda_id));
export async function desfazerFrustrada(agendaId: string) { const g = await sb.rpc('rv_app_frustrada_desfazer', { agenda_id: agendaId }); if (g.error) throw g.error; }
export async function recusarAgenda(agendaId: string, motivo: string) { await sessaoOuErro(); const g = await sb.rpc('rv_app_recusar', { agenda_id: agendaId, motivo }); if (g.error) throw g.error; }

// ---------- situação no painel e pedidos de refazer ----------
export interface Situacao { vistoria_id: string; codigo_rv: string | null; situacao: string | null; liberada_em?: string | null; refazer_pendentes: number }
export async function situacoes(ids: string[]): Promise<Record<string, Situacao>> {
  const cache = (await banco.chave<Record<string, Situacao>>('situacoes')) ?? {};
  if (!on() || !ids.length) return cache;
  try {
    const g = await sb.rpc('rv_app_situacoes', { p_ids: ids }); if (g.error) return cache;
    const l = await dominio<Situacao[]>('situacoes', { dados: g.data });
    for (const s of l) cache[s.vistoria_id] = s; await banco.guardarChave('situacoes', cache);
  } catch { /* */ }
  return cache;
}
/** Baixa os pedidos de refazer e guarda no registro (itens reabertos = "vistoria em ajuste"). */
export async function buscarRefazer(vid: string) {
  if (!on()) return; const r = await banco.ler(vid); if (!r) return;
  const g = await sb.rpc('rv_app_refazer', { p_vistoria_id: vid }); if (g.error) return;
  const x = await dominio<{ pedidos: Record<string, unknown>[]; liberados: Record<string, string>; emAberto: number }>('refazer', { dados: g.data, vistoria: vid, ambientes: r.ambientes, itens: r.itens });
  const feitos = new Set((r.refazer?.pedidos ?? []).filter((p) => p.estado === 'enviado' || p.estado === 'feito').map((p) => p.id));
  const pedidos = x.pedidos.map((p) => (feitos.has(p.id) && p.estado === 'pendente' ? { ...p, estado: 'enviado' } : p));
  const abertos = pedidos.filter((p) => p.estado === 'pendente' || p.estado === 'aberto');
  const liberados: Record<string, string> = {}; for (const [k, m] of Object.entries(x.liberados)) if (abertos.some((p) => p.item_id === k || (!p.item_id && r.itens.find((i) => i.id === k)?.ambiente_id === p.ambiente_id))) liberados[k] = m;
  await banco.mudar(vid, (x) => { x.refazer = pedidos.length ? { pedidos, liberados, em: new Date().toISOString() } : null; });
  // Ajuste pedido depois do backup de 24 h: as miniaturas voltam do servidor para o vistoriador ver as fotos do item.
  if (abertos.length && r.fotos_fora) void (async () => {
    for (const f of r.fotos) { if (f.oculta || (await banco.arquivo(`${f.id}.mini`))) continue;
      const d = await sb.storage.from('vistorias').download(caminhoNoServidor(f, pasta(r)).replace(/\.(jpg|mp4)$/, '.mini.jpg')).catch(() => null);
      if (d?.data) await banco.guardarArquivo(`${f.id}.mini`, d.data); }
  })().catch(() => {});
}
/** "Enviar ajustes": marca os pedidos como feitos no painel (depois de os dados subirem). */
export async function enviarAjustes(vid: string) {
  const r = await banco.ler(vid); if (!r?.refazer) return 0; let n = 0;
  for (const p of r.refazer.pedidos) if (p.estado === 'pendente' || p.estado === 'aberto') { const g = await sb.rpc('rv_app_refazer_feito', { p_refazer_id: p.id }); if (g.error) throw g.error; p.estado = 'feito'; n++; }
  const ped = r.refazer.pedidos; await banco.mudar(vid, (x) => { if (x.refazer) { x.refazer.pedidos = ped; x.refazer.liberados = {}; } }); return n;
}

// ---------- correções offline, perfil, histórico, alertas ----------
export async function baixarTrocas() {
  try {
    const salvo = await banco.chave<{ trocas: unknown[]; em: number }>('trocas');
    if (salvo) await dominio('trocas', { pares: salvo.trocas });
    if (!on() || (salvo && Date.now() - salvo.em < 12 * 3600e3)) return;
    const g = await sb.rpc('rv_app_trocas_offline', {}); const t = (g.data as { trocas?: unknown[] } | null)?.trocas;
    if (Array.isArray(t)) { await banco.guardarChave('trocas', { trocas: t, em: Date.now() }); await dominio('trocas', { pares: t }); }
  } catch { /* */ }
}
export interface Perfil { nome?: string; master: boolean; gestor: boolean; pode_criar_vistoria: boolean; medidores_no_inicio: boolean }
export async function perfil(): Promise<Perfil> {
  const pad: Perfil = { master: false, gestor: false, pode_criar_vistoria: false, medidores_no_inicio: true };
  const c = (await banco.chave<Perfil>('perfil')) ?? pad; if (!on()) return c;
  try { const g = await sb.rpc('rv_app_perfil', {}); if (g.data && typeof g.data === 'object') { const j = g.data as Record<string, unknown>; const p: Perfil = { nome: j.nome ? String(j.nome) : undefined, master: j.master === true, gestor: j.gestor === true, pode_criar_vistoria: j.pode_criar_vistoria === true || j.podeCriarVistoria === true, medidores_no_inicio: j.medidores_no_inicio !== false }; await banco.guardarChave('perfil', p); return p; } } catch { /* */ }
  return c;
}
export async function historicoImovel(busca: string) { const g = await sb.rpc('app_historico_imovel', { busca }); if (g.error) throw g.error; return (Array.isArray(g.data) ? g.data : []) as Record<string, unknown>[]; }
export async function buscarEntradas(busca: string) { const g = await sb.rpc('app_buscar_entradas', { busca: busca.trim() }); if (g.error) throw g.error; return (Array.isArray(g.data) ? g.data : []) as Record<string, unknown>[]; }
export async function avisarItemNovo(p: Record<string, unknown>) { try { await sb.rpc('rv_item_novo_registrar', p); } catch { /* só aviso */ } }
export async function enviarPosicoes(pontos: Record<string, unknown>[]) { const g = await sb.rpc('rv_app_posicoes', { p_pontos: pontos }); if (g.error) throw g.error; }

// ---------- limpeza do aparelho (fotos de vistoria já liberada no painel) ----------
export async function limparAparelho(manual = false): Promise<{ vistorias: number; fotos: number }> {
  if (!on()) return { vistorias: 0, fotos: 0 };
  await encerrarBackups();
  const g = await sb.rpc('rv_app_limpeza2', {}); if (g.error || !Array.isArray(g.data)) return { vistorias: 0, fotos: 0 };
  let nv = 0, nf = 0;
  for (const l of g.data as { vistoria_id?: string; situacao?: string | null; fotos_confirmadas?: string[]; dias_desde_liberacao?: number | null; dias_minimos?: number | null }[]) {
    if (!l.vistoria_id || (l.situacao != null && l.situacao !== 'liberada' && l.situacao !== 'encerrada')) continue;
    const r = await banco.ler(l.vistoria_id); if (!r || r.vistoria.status === 'emAndamento' || Object.keys(r.refazer?.liberados ?? {}).length) continue;
    const conf = new Set(l.fotos_confirmadas ?? []); const min = l.dias_minimos != null && l.dias_minimos >= 0 ? l.dias_minimos : 1;
    if (!r.fotos.every((f) => f.enviada_em && conf.has(f.id) && f.mini_enviada !== false) || !r.enviado_hash) continue;
    if (!manual && (l.dias_desde_liberacao == null || l.dias_desde_liberacao < min)) continue;
    if (!manual && Date.now() - confirmadaEm(r) < TEMPO_BACKUP) continue; // ainda no backup de 24 h
    for (const f of r.fotos) { await banco.apagarArquivo(f.id); await banco.apagarArquivo(`${f.id}.mini`); nf++; }
    await banco.apagar(r.vistoria.id); nv++;
  }
  return { vistorias: nv, fotos: nf };
}

// ---------- localização do expediente (só com o app aberto: limite do iPhone) ----------
// Mesmas regras do Android: no mínimo 55 s entre pontos; envia se andou mais de 100 m ou passaram 2 min.
let rastreio: number | null = null; let ultimo: { lat: number; lng: number; t: number } | null = null;
export const rastreioLigado = () => localStorage.getItem('campo-rastreio') !== '0';
export async function rastrear() {
  if (rastreio != null || !navigator.geolocation || !rastreioLigado()) return;
  rastreio = navigator.geolocation.watchPosition(async (p) => {
    const agora = Date.now(); const lat = p.coords.latitude, lng = p.coords.longitude;
    const atual = (await banco.listar()).filter((r) => r.vistoria.status === 'emAndamento' && agora - Date.parse(r.vistoria.inicio) < 16 * 3600e3).sort((a, b) => b.atualizado_em.localeCompare(a.atualizado_em))[0];
    if (!atual) return; // fora do expediente: não registra
    if (ultimo) { const dt = agora - ultimo.t; if (dt < 55000) return; const rad = Math.PI / 180; const x = (lng - ultimo.lng) * rad * Math.cos(lat * rad), y = (lat - ultimo.lat) * rad; const d = Math.hypot(x, y) * 6371000; if (d <= 100 && dt < 120000) return; }
    ultimo = { lat, lng, t: agora };
    const ponto: Record<string, unknown> = { lat, lng, acc: Number(p.coords.accuracy.toFixed(1)), em: new Date(agora).toISOString(), vistoria_id: atual.vistoria.id };
    if (p.coords.speed != null && p.coords.speed >= 0) ponto.velocidade = Number(p.coords.speed.toFixed(1)); if (atual.vistoria.agenda_id) ponto.agenda_id = atual.vistoria.agenda_id;
    const fila = [...((await banco.chave<Record<string, unknown>[]>('posicoes')) ?? []), ponto].slice(-500);
    try { if (on()) { await enviarPosicoes(fila); await banco.guardarChave('posicoes', []); } else await banco.guardarChave('posicoes', fila); } catch { await banco.guardarChave('posicoes', fila); }
  }, () => {}, { enableHighAccuracy: true, maximumAge: 30000, timeout: 20000 });
}
export function pararRastreio() { if (rastreio != null) navigator.geolocation.clearWatch(rastreio); rastreio = null; }
/** Medidor desligado / sem fornecimento: avisa o escritório na hora (igual ao Android). */
export async function alertaFornecimento(p: Record<string, unknown>) { try { await sb.rpc('rv_app_alerta_fornecimento', { p }); } catch { /* só aviso */ } }

// ---------- avisos: nova vistoria na agenda e recados do escritório ----------
export interface AvisoRenova { id: string; titulo: string; texto: string }
/** Mostra a notificação do iPhone quando o app está fora da tela (precisa da permissão); com o app na tela, quem mostra é o próprio app. */
export async function notificar(titulo: string, corpo: string) {
  try {
    if (typeof Notification === 'undefined' || Notification.permission !== 'granted' || document.visibilityState === 'visible') return;
    const reg = await navigator.serviceWorker?.getRegistration('/iphone/');
    if (reg) await reg.showNotification(titulo, { body: corpo, icon: '/iphone/icon-192.png', badge: '/iphone/icon-192.png', tag: titulo + corpo });
  } catch { /* sem suporte */ }
}
export const notificacoes = () => (typeof Notification === 'undefined' ? 'sem' : Notification.permission);
const VAPID = 'BEsfKz5EW0PvTemosx0ahiDTdmE3m6Zxf50dCxO_AX4KwjmJwgoJT4hYnKE4IEzHa5eA3Zp-0tyraR1xd7Ejm-M';
const b64 = (b: ArrayBuffer | null) => (b ? btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '') : '');
/** Inscreve este aparelho para receber notificação mesmo com o app fechado. Devolve '' se deu certo, ou o motivo. */
export async function inscreverPush(): Promise<string> {
  try {
    if (typeof Notification === 'undefined' || Notification.permission !== 'granted') return 'sem permissão';
    const reg = await navigator.serviceWorker?.ready; if (!reg?.pushManager) return 'este iPhone não oferece notificações para o app (precisa do iOS 16.4 ou mais novo, aberto pelo ícone)';
    const chave = Uint8Array.from(atob(VAPID.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
    let sub = await reg.pushManager.getSubscription();
    if (!sub) sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: chave });
    const g = await sb.rpc('rv_push_inscrever', { p_endpoint: sub.endpoint, p_p256dh: b64(sub.getKey('p256dh')), p_auth: b64(sub.getKey('auth')), p_aparelho: aparelho() });
    if (g.error) return g.error.message;
    localStorage.setItem('campo-push', '1'); return '';
  } catch (e) { return (e as Error).message; }
}
export async function sairPush() {
  try { const reg = await navigator.serviceWorker?.getRegistration('/iphone/'); const sub = await reg?.pushManager?.getSubscription(); if (sub) { await sb.rpc('rv_push_sair', { p_endpoint: sub.endpoint }); await sub.unsubscribe(); } } catch { /* */ }
  localStorage.removeItem('campo-push');
}
export async function pedirNotificacoes() { try { const p = await Notification.requestPermission(); if (p === 'granted') return (await inscreverPush()) || 'granted'; return p; } catch { return 'sem'; } }
/** Compara a agenda com o que este aparelho já conhecia: devolve os agendamentos novos (na 1ª vez, nada). */
export async function novasNaAgenda(itens: { id: string; minha: boolean; tipo: string; endereco: string; dia: string; inicio: string }[]) {
  const k = `agenda_conhecida_${((await emailAtual()) ?? '').toLowerCase()}`;
  const est = await banco.chave<{ conhecidos: string[]; novos: Record<string, string> }>(k);
  const minhas = itens.filter((i) => i.minha); const conhecidos = new Set(est?.conhecidos ?? []); const novos = { ...(est?.novos ?? {}) };
  const chegaram = est ? minhas.filter((i) => !conhecidos.has(i.id)) : [];
  for (const i of chegaram) novos[i.id] = new Date().toISOString();
  for (const [id, em] of Object.entries(novos)) if (Date.now() - Date.parse(em) > 3 * 864e5 || !minhas.some((i) => i.id === id)) delete novos[id];
  await banco.guardarChave(k, { conhecidos: minhas.map((i) => i.id), novos });
  for (const i of chegaram) notificar('Nova vistoria', `${i.tipo} · ${i.endereco}`);
  return { chegaram, novos: new Set(Object.keys(novos)) };
}
export async function tirarSeloNovo(id: string) {
  const k = `agenda_conhecida_${((await emailAtual()) ?? '').toLowerCase()}`; const est = await banco.chave<{ conhecidos: string[]; novos: Record<string, string> }>(k);
  if (est?.novos?.[id]) { delete est.novos[id]; await banco.guardarChave(k, est); }
}
export async function avisosRenova(): Promise<AvisoRenova[]> {
  if (!on()) return [];
  try {
    const g = await sb.rpc('rv_app_avisos', {}); if (g.error || !Array.isArray(g.data)) return [];
    const l = (g.data as Record<string, unknown>[]).map((x) => ({ id: String(x.id ?? '').trim(), titulo: String(x.titulo ?? '').trim(), texto: String(x.texto ?? '').trim() })).filter((a) => a.id && a.texto);
    const vistos = new Set((await banco.chave<string[]>('avisos_mostrados')) ?? []);
    for (const a of l) if (!vistos.has(a.id)) { notificar(a.titulo || 'Aviso da Renova', a.texto); vistos.add(a.id); }
    await banco.guardarChave('avisos_mostrados', [...vistos].slice(-200));
    return l;
  } catch { return []; }
}
