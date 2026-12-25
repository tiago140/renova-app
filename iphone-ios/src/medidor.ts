// Medidor de desempenho do app de campo: anota quanto cada coisa demorou (gravar foto, banco do aparelho, câmera, envio)
// e os tropeços (tela travada, câmera preta, banco sem resposta), e manda ao servidor de minuto em minuto.
// Só números e nomes técnicos: nenhum texto de vistoria, endereço ou foto sai por aqui.
export const VERSAO_APP = 'v44';

interface Medida { em: string; tipo: string; ms: number | null; vistoria: string | null; extra: Record<string, unknown> | null }
type Enviar = (lote: Medida[], aparelho: string, versao: string) => Promise<boolean>;

// 20/12/2026: a fila fica guardada no aparelho. Antes ficava só na memória e se perdia quando o iPhone fechava o app (por isso
// "foto_perdida", "foto_subiu_miniatura" e "foto_arquivo_ruim" nunca chegavam ao servidor).
const CHAVE_FILA = 'campo-medidas';
const fila: Medida[] = (() => { try { const f = JSON.parse(localStorage.getItem(CHAVE_FILA) ?? '[]'); return Array.isArray(f) ? f.slice(-400) : []; } catch { return []; } })();
let gravarFila: ReturnType<typeof setTimeout> | undefined;
const guardarFila = () => { clearTimeout(gravarFila); gravarFila = setTimeout(() => { try { localStorage.setItem(CHAVE_FILA, JSON.stringify(fila.slice(-400))); } catch { /* sem espaço */ } }, 500); };
/** Acontecimentos que não podem esperar o próximo minuto (o app pode ser fechado antes). */
const URGENTES = new Set(['foto_perdida', 'foto_subiu_miniatura', 'foto_arquivo_ruim', 'foto_danificada', 'erro_js', 'banco_falhou']);
let enviar: Enviar | null = null;
let vistoriaAtual: string | null = null;
let estadoExtra: () => Promise<Record<string, unknown>> = async () => ({});

export function descricaoAparelho(): string {
  const ua = navigator.userAgent; const ios = ua.match(/OS (\d+[_\d]*) like Mac/)?.[1]?.replace(/_/g, '.') ?? '';
  const tela = `${screen.width}x${screen.height}@${window.devicePixelRatio || 1}`;
  return `${/iPhone/.test(ua) ? 'iPhone' : /iPad/.test(ua) ? 'iPad' : /Android/.test(ua) ? 'Android' : 'outro'} iOS ${ios} ${tela}`.trim();
}

// ---------- contador local (para a tela "Desempenho do envio"; não sai do aparelho) ----------
export interface ResumoLocal { fotos: number; falhas: number; mb: number; kbps: number; travadas: number; errosJs: number; ultimaRodadaMs: number; ultimaRodadaFotos: number; ultimoSucesso: string | null; falhasRecentes: string[]; recentes: { em: string; tipo: string; texto: string }[] }
const CHAVE_LOCAL = 'campo-desempenho';
const vazio = (): ResumoLocal => ({ fotos: 0, falhas: 0, mb: 0, kbps: 0, travadas: 0, errosJs: 0, ultimaRodadaMs: 0, ultimaRodadaFotos: 0, ultimoSucesso: null, falhasRecentes: [], recentes: [] });
let local: ResumoLocal = (() => { try { return { ...vazio(), ...(JSON.parse(localStorage.getItem(CHAVE_LOCAL) ?? '{}') as Partial<ResumoLocal>) }; } catch { return vazio(); } })();
const guardarLocal = () => { try { localStorage.setItem(CHAVE_LOCAL, JSON.stringify(local)); } catch { /* sem espaço: segue só na memória */ } };
export const resumoLocal = (): ResumoLocal => local;
/** Falhas (rodadas com falha) nas últimas 24 horas. */
export const falhas24h = (agora = Date.now()) => (local.falhasRecentes ?? []).filter((t) => agora - Date.parse(t) < 86400000).length;
/** Média móvel da velocidade (a primeira medida vira a média). */
export const mediaMovel = (atual: number, nova: number, peso = 0.3) => (nova <= 0 ? atual : atual <= 0 ? nova : atual * (1 - peso) + nova * peso);
function contar(tipo: string, ms: number | null, extra: Record<string, unknown> | null) {
  try {
    const ex = extra ?? {}; const agora = new Date().toISOString();
    if (tipo === 'envio_rodada') {
      const fotos = Number(ex.fotos) || 0; const falhas = Number(ex.falhas) || 0;
      local.fotos += fotos; local.mb += Number(ex.mb) || 0;
      // Uma rodada com falha conta UMA vez (uma queda de rede derrubava várias fotos de uma vez e inflava o número).
      if (falhas > 0) { local.falhas += 1; local.falhasRecentes = [...(local.falhasRecentes ?? []), agora].slice(-500); }
      local.kbps = mediaMovel(local.kbps, Number(ex.kbps) || 0); local.ultimaRodadaMs = ms ?? 0; local.ultimaRodadaFotos = fotos;
      if (fotos > 0 && falhas === 0) local.ultimoSucesso = agora;
    } else if (tipo === 'tela_travou') local.travadas++;
    else if (tipo === 'erro_js') local.errosJs++;
    const falha = tipo === 'erro_js' || tipo === 'foto_nao_subiu' || tipo.endsWith('_erro') || tipo === 'tela_travou';
    if (falha) { local.recentes = [{ em: agora, tipo, texto: String(ex.erro ?? (tipo === 'tela_travou' ? `app sem responder por ${Math.round((ms ?? 0) / 1000)} s` : tipo)).slice(0, 140) }, ...local.recentes].slice(0, 10); }
    if (tipo === 'envio_rodada' || falha) guardarLocal();
  } catch { /* contar nunca pode atrapalhar o app */ }
}

/** Anota uma medida. `ms` = quanto demorou (ou null para um acontecimento). */
export function anotar(tipo: string, ms: number | null = null, extra: Record<string, unknown> | null = null) {
  contar(tipo, ms, extra);
  try {
    fila.push({ em: new Date().toISOString(), tipo, ms: ms == null ? null : Math.round(ms), vistoria: vistoriaAtual, extra });
    // Sem internet: guarda as 400 mais novas, mas os acontecimentos de foto nunca saem por causa das rotineiras.
    if (fila.length > 400) { const k = fila.findIndex((m) => !URGENTES.has(m.tipo)); fila.splice(k >= 0 ? k : 0, 1); }
    guardarFila();
    if (URGENTES.has(tipo)) setTimeout(() => { void despachar(); }, 1500);
  } catch { /* medir nunca pode atrapalhar o app */ }
}
/** Mede quanto uma tarefa demora; só anota se passar de `minimo` ms (ou se falhar). */
export async function cronometrar<T>(tipo: string, f: () => Promise<T>, minimo = 0, extra: Record<string, unknown> | null = null): Promise<T> {
  const t0 = performance.now();
  try { const r = await f(); const ms = performance.now() - t0; if (ms >= minimo) anotar(tipo, ms, extra); return r; }
  catch (e) { anotar(`${tipo}_erro`, performance.now() - t0, { ...(extra ?? {}), erro: String((e as Error)?.message ?? e).slice(0, 160) }); throw e; }
}
export function vistoriaEmUso(id: string | null) { vistoriaAtual = id; }

let mandando = false;
async function despachar() {
  if (mandando || !enviar || !fila.length || !navigator.onLine) return;
  mandando = true;
  const lote = fila.splice(0, 100);
  try { if (!(await enviar(lote, descricaoAparelho(), VERSAO_APP))) fila.unshift(...lote); } catch { fila.unshift(...lote); } finally { mandando = false; guardarFila(); }
}

/** Liga o medidor: como enviar e o que anotar no retrato periódico do aparelho. */
export function ligarMedidor(f: Enviar, estado: () => Promise<Record<string, unknown>>) {
  if (enviar) return; enviar = f; estadoExtra = estado;
  anotar('app_abriu', Math.round(performance.now()), { online: navigator.onLine });
  // tela travada: um relógio de 1 s que atrasa mais de 1,5 s quer dizer que o app ficou sem responder nesse tempo
  let ultimo = performance.now();
  setInterval(() => {
    const agora = performance.now(); const atraso = agora - ultimo - 1000; ultimo = agora;
    if (document.visibilityState === 'visible' && atraso > 1500 && atraso < 120000) anotar('tela_travou', atraso);
  }, 1000);
  document.addEventListener('visibilitychange', () => { ultimo = performance.now(); anotar(document.visibilityState === 'visible' ? 'app_voltou' : 'app_saiu'); if (document.visibilityState === 'hidden') despachar(); });
  window.addEventListener('error', (e) => anotar('erro_js', null, { erro: String(e.message).slice(0, 200), onde: `${String(e.filename ?? '').split('/').pop()}:${e.lineno}` }));
  window.addEventListener('unhandledrejection', (e) => anotar('erro_js', null, { erro: String((e.reason as Error)?.message ?? e.reason).slice(0, 200), promessa: true }));
  window.addEventListener('online', () => anotar('internet_voltou')); window.addEventListener('offline', () => anotar('internet_caiu'));
  const retrato = async () => {
    if (document.visibilityState !== 'visible') return;
    let espaco: Record<string, unknown> = {};
    try { const e = await navigator.storage.estimate(); espaco = { usado_mb: Math.round((e.usage ?? 0) / 1048576), cota_mb: Math.round((e.quota ?? 0) / 1048576) }; } catch { /* */ }
    let mais: Record<string, unknown> = {}; try { mais = await estadoExtra(); } catch { /* */ }
    anotar('retrato', null, { ...espaco, ...mais, online: navigator.onLine });
  };
  setTimeout(retrato, 15000); setInterval(retrato, 5 * 60000);
  setInterval(despachar, 60000); setTimeout(despachar, 20000);
}
