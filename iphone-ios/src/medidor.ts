// Medidor de desempenho do app de campo: anota quanto cada coisa demorou (gravar foto, banco do aparelho, câmera, envio)
// e os tropeços (tela travada, câmera preta, banco sem resposta), e manda ao servidor de minuto em minuto.
// Só números e nomes técnicos: nenhum texto de vistoria, endereço ou foto sai por aqui.
export const VERSAO_APP = 'v30';

interface Medida { em: string; tipo: string; ms: number | null; vistoria: string | null; extra: Record<string, unknown> | null }
type Enviar = (lote: Medida[], aparelho: string, versao: string) => Promise<boolean>;

const fila: Medida[] = [];
let enviar: Enviar | null = null;
let vistoriaAtual: string | null = null;
let estadoExtra: () => Promise<Record<string, unknown>> = async () => ({});

export function descricaoAparelho(): string {
  const ua = navigator.userAgent; const ios = ua.match(/OS (\d+[_\d]*) like Mac/)?.[1]?.replace(/_/g, '.') ?? '';
  const tela = `${screen.width}x${screen.height}@${window.devicePixelRatio || 1}`;
  return `${/iPhone/.test(ua) ? 'iPhone' : /iPad/.test(ua) ? 'iPad' : /Android/.test(ua) ? 'Android' : 'outro'} iOS ${ios} ${tela}`.trim();
}

/** Anota uma medida. `ms` = quanto demorou (ou null para um acontecimento). */
export function anotar(tipo: string, ms: number | null = null, extra: Record<string, unknown> | null = null) {
  try {
    fila.push({ em: new Date().toISOString(), tipo, ms: ms == null ? null : Math.round(ms), vistoria: vistoriaAtual, extra });
    if (fila.length > 400) fila.splice(0, fila.length - 400); // sem internet: guarda só as 400 mais novas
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
  try { if (!(await enviar(lote, descricaoAparelho(), VERSAO_APP))) fila.unshift(...lote); } catch { fila.unshift(...lote); } finally { mandando = false; }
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
