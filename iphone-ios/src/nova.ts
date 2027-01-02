// Nova (IA) e ditado por voz — os mesmos serviços do app Android.
// descrever-item: modo 'descrever' (texto a partir das fotos) ou 'corrigir' (revisa o texto escrito/ditado).
import { banco, type Foto } from './banco';
import { sb, sessaoOuErro, URL } from './servidor';

export interface Alteracao { de: string; para: string; motivo: string; tipo: string }
export interface RespostaNova { texto: string; alteracoes: Alteracao[]; avisos: string[] }

const LADO = 768; // o mesmo "lado econômico" do Android
async function reduzir(b: Blob): Promise<string> {
  const img = await createImageBitmap(b);
  const k = Math.min(1, LADO / Math.max(img.width, img.height));
  const c = new OffscreenCanvas(Math.round(img.width * k), Math.round(img.height * k));
  c.getContext('2d')!.drawImage(img, 0, 0, c.width, c.height);
  const j = await c.convertToBlob({ type: 'image/jpeg', quality: 0.75 });
  const bytes = new Uint8Array(await j.arrayBuffer());
  let s = ''; for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(s);
}

export async function pedirNova(p: {
  modo: 'descrever' | 'corrigir'; tipoVistoria: string; ambiente: string; item: string; quantidade: number;
  pintura?: string; estado?: string; textoAtual?: string; fotos: Foto[]; agendaId?: string | null; garantia?: string;
  fichaId?: string; camposEsperados?: string[]; ficha?: Record<string, unknown>;
}, tentativa = 0): Promise<RespostaNova> {
  if (!navigator.onLine) throw new Error('Sem internet. A Nova precisa de conexão.');
  const s = await sessaoOuErro();
  const max = p.modo === 'descrever' ? 4 : 3;
  const fotos: string[] = []; const legendas: string[] = [];
  for (const f of p.fotos.filter((x) => x.midia === 'foto' && !x.oculta).slice(-max)) {
    const b = await banco.arquivo(f.id); if (b) { fotos.push(await reduzir(b)); legendas.push(f.marcacao ?? ''); }
  }
  if (p.modo === 'descrever' && !fotos.length) throw new Error('Tire ao menos uma foto do item para a Nova descrever.');
  if (p.modo === 'corrigir' && !p.textoAtual?.trim()) throw new Error('Escreva ou dite o texto antes de pedir a revisão.');
  const corpo: Record<string, unknown> = { modo: p.modo, tipoVistoria: p.tipoVistoria === 'saida' ? 'saida' : p.tipoVistoria, quantidade: Math.max(1, p.quantidade), fotos };
  if (legendas.some(Boolean)) corpo.legendas = legendas;
  if (p.fichaId && p.fichaId !== 'generica') corpo.fichaId = p.fichaId;
  if (p.camposEsperados?.length) corpo.camposEsperados = p.camposEsperados.slice(0, 30);
  if (p.ficha && Object.keys(p.ficha).length && JSON.stringify(p.ficha).length < 3000) corpo.ficha = p.ficha;
  const op = (k: string, v?: string | null) => { if (v?.trim()) corpo[k] = v.trim(); };
  op('ambiente', p.ambiente); op('item', p.item); op('pintura', p.pintura); op('estado', p.estado); op('textoAtual', p.textoAtual);
  op('agendaId', p.agendaId); op('garantia', p.garantia);
  const ctl = new AbortController(); const t = setTimeout(() => ctl.abort(), 60000);
  let r: Response;
  try {
    r = await fetch(`${URL}/functions/v1/descrever-item`, {
      method: 'POST', signal: ctl.signal,
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${s.access_token}`, apikey: import.meta.env.VITE_SUPABASE_ANON_KEY as string },
      body: JSON.stringify(corpo),
    });
  } catch (e) {
    throw new Error((e as Error).name === 'AbortError' ? 'A Nova demorou demais para responder. Tente de novo.' : 'Não foi possível falar com a Nova. Confira a internet.');
  } finally { clearTimeout(t); }
  const j = await r.json().catch(() => ({}));
  if (!r.ok) { const m = String(j.error ?? j.erro ?? `A Nova respondeu ${r.status}.`);
    if (/fora do formato|incompleta/i.test(m) && tentativa < 1) return pedirNova(p, tentativa + 1); // a 2ª tentativa costuma resolver
    throw new Error(/fora do formato/i.test(m) && p.modo === 'descrever' ? `A Nova não conseguiu descrever "${p.item}" por estas fotos. Confira se as fotos mostram mesmo este item (de perto e com luz) e tente de novo, ou escreva/dite o texto.` : m); }
  return {
    texto: String(j.texto ?? ''),
    alteracoes: Array.isArray(j.alteracoes) ? j.alteracoes.map((a: Record<string, unknown>) => ({ de: String(a.de ?? ''), para: String(a.para ?? ''), motivo: String(a.motivo ?? ''), tipo: String(a.tipo ?? 'escrita') })) : [],
    avisos: Array.isArray(j.avisos) ? j.avisos.map(String) : [],
  };
}

/** Aplica as propostas de "fato" que o vistoriador aceitou (troca a 1ª ocorrência). */
export function comFatos(texto: string, aceitas: Alteracao[]) {
  let t = texto; for (const a of aceitas) if (a.de && t.includes(a.de)) t = t.replace(a.de, a.para); return t;
}

// ---------- Ditado ----------
type Reconhecedor = { lang: string; continuous: boolean; interimResults: boolean; start: () => void; stop: () => void;
  onresult: ((e: { resultIndex: number; results: ArrayLike<{ isFinal: boolean; 0: { transcript: string } }> }) => void) | null;
  onend: (() => void) | null; onerror: ((e: { error: string }) => void) | null };
const Ctor = () => (window as unknown as { SpeechRecognition?: new () => Reconhecedor; webkitSpeechRecognition?: new () => Reconhecedor }).SpeechRecognition
  ?? (window as unknown as { webkitSpeechRecognition?: new () => Reconhecedor }).webkitSpeechRecognition;
export const temDitado = () => !!Ctor();

/** Começa a ditar. aoParcial recebe o trecho ainda em reconhecimento; aoFinal, cada frase pronta. Devolve "parar". */
export function ditar(aoFinal: (t: string) => void, aoParcial: (t: string) => void, aoFim: (erro?: string) => void): () => void {
  const C = Ctor();
  if (!C) { aoFim('Este iPhone não liberou o ditado no app. Use o microfone do teclado.'); return () => {}; }
  const r = new C();
  r.lang = 'pt-BR'; r.continuous = true; r.interimResults = true;
  r.onresult = (e) => {
    let parcial = '';
    for (let i = e.resultIndex; i < e.results.length; i++) {
      const x = e.results[i]; const t = x[0].transcript.trim();
      if (x.isFinal) { if (t) aoFinal(t); } else parcial += ` ${t}`;
    }
    aoParcial(parcial.trim());
  };
  r.onerror = (e) => aoFim(e.error === 'not-allowed' || e.error === 'service-not-allowed'
    ? 'Libere o microfone e o reconhecimento de fala em Ajustes › Safari.' : e.error === 'no-speech' ? undefined : `Ditado parou (${e.error}).`);
  r.onend = () => aoFim();
  try { r.start(); } catch (e) { aoFim((e as Error).message); }
  return () => { try { r.stop(); } catch { /* */ } };
}

/** Junta o ditado ao texto: maiúscula no começo, ponto entre frases. */
export function juntarDitado(atual: string, frase: string) {
  let f = frase.trim(); if (!f) return atual;
  f = f[0].toUpperCase() + f.slice(1);
  if (!/[.!?;:]$/.test(f)) f += '.';
  const a = atual.trimEnd();
  if (!a) return f;
  return `${a}${/[.!?;:]$/.test(a) ? '' : '.'} ${f}`;
}

// ---------- Copiloto da saída: entrada × saída ----------
export interface PendenciaIa { descricao: string; reparo: string; classificacao: string; certeza: string; artigo: string; regra: string }
export interface RespostaComparacao { texto: string; pendencias: PendenciaIa[]; avisos: string[] }
export async function compararNova(p: { ambiente: string; item: string; textoEntrada: string; textoSaida: string; situacao: string; fotosSaida: Foto[]; fotosEntrada?: Blob[] }): Promise<RespostaComparacao> {
  if (!navigator.onLine) throw new Error('Sem internet. A Nova precisa de conexão.');
  const s = await sessaoOuErro();
  const fs: string[] = []; for (const f of p.fotosSaida.filter((x) => x.midia === 'foto' && !x.oculta).slice(-4)) { const b = await banco.arquivo(f.id); if (b) fs.push(await reduzir(b)); }
  const fe: string[] = []; for (const b of (p.fotosEntrada ?? []).slice(0, 4)) fe.push(await reduzir(b));
  const corpo: Record<string, unknown> = { modo: 'comparar', ambiente: p.ambiente.trim(), item: p.item.trim(), fotosEntrada: fe, fotosSaida: fs };
  if (p.textoEntrada.trim()) corpo.textoEntrada = p.textoEntrada.trim(); if (p.textoSaida.trim()) corpo.textoSaida = p.textoSaida.trim(); if (p.situacao) corpo.situacao = p.situacao;
  const r = await fetch(`${URL}/functions/v1/descrever-item`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${s.access_token}`, apikey: import.meta.env.VITE_SUPABASE_ANON_KEY as string }, body: JSON.stringify(corpo) })
    .catch(() => { throw new Error('Não foi possível falar com a Nova. Confira a internet.'); });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(String(j.error ?? j.erro ?? `A Nova respondeu ${r.status}.`));
  const str = (v: unknown) => (v == null ? '' : String(v).trim());
  return { texto: str(j.texto), avisos: Array.isArray(j.avisos) ? j.avisos.map(str).filter(Boolean) : [],
    pendencias: (Array.isArray(j.pendencias) ? j.pendencias : []).filter((x: Record<string, unknown>) => str(x.descricao)).map((x: Record<string, unknown>) => ({ descricao: str(x.descricao), reparo: str(x.reparo), classificacao: str(x.classificacao).toLowerCase(), certeza: str(x.certeza) || 'media', artigo: str(x.artigo), regra: str(x.regra) })) };
}

/** "Ler pela foto": a Nova lê o nº e a leitura do medidor (ou a quantidade de chaves). Certeza baixa não é usada. */
export async function lerFoto(modo: 'medidor' | 'chaves', fotos: Foto[], tipoMedidor = ''): Promise<Record<string, unknown> | null> {
  if (!navigator.onLine) return null;
  const s = (await sb.auth.getSession()).data.session; if (!s) return null;
  const fs: string[] = []; for (const f of fotos.filter((x) => x.midia === 'foto' && !x.oculta).slice(0, 3)) { const b = await banco.arquivo(f.id); if (b) fs.push(await reduzir(b)); }
  if (!fs.length) return null;
  try {
    const r = await fetch(`${URL}/functions/v1/ler-foto`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${s.access_token}`, apikey: import.meta.env.VITE_SUPABASE_ANON_KEY as string }, body: JSON.stringify({ modo, fotos: fs, ...(tipoMedidor ? { tipoMedidor } : {}) }) });
    if (!r.ok) return null; const j = await r.json(); return j && typeof j === 'object' && String(j.confianca) !== 'baixa' ? j : null;
  } catch { return null; }
}

/** "Descrever com a Nova" em lote: escreve pelas fotos todos os itens em branco (entrada). Um por vez, sem parar no erro. */
export async function descreverLote(alvos: { id: string; nome: string }[], um: (id: string) => Promise<boolean>, progresso: (feitos: number, escritos: number, falhas: string[]) => void, cancelado: () => boolean) {
  let feitos = 0, escritos = 0; const falhas: string[] = [];
  for (const a of alvos) { if (cancelado()) break; let ok = false; try { ok = await um(a.id); } catch { ok = false; } feitos++; if (ok) escritos++; else falhas.push(a.nome); progresso(feitos, escritos, [...falhas]); }
  return { feitos, escritos, falhas };
}

/** Fala livre: a Nova separa o que foi falado sobre o ambiente pelos itens (índices na resposta). */
export async function separarFala(tipoVistoria: string, ambiente: string, itens: string[], fala: string): Promise<{ porItem: Record<number, string>; sobra: string; novos: string[] }> {
  const s = (await sb.auth.getSession()).data.session;
  if (!s) throw new Error('Entre com seu usuário para usar a Nova.');
  const r = await fetch(`${URL}/functions/v1/separar-fala`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${s.access_token}`, apikey: import.meta.env.VITE_SUPABASE_ANON_KEY as string }, body: JSON.stringify({ tipoVistoria, ambiente, itens, fala }), signal: AbortSignal.timeout(65000) })
    .catch(() => { throw new Error('Sem internet. A Nova precisa de conexão.'); });
  const j = await r.json().catch(() => null) as { erro?: string; itens?: { item: number; texto: string }[]; sobra?: string; novos?: { nome: string; texto: string }[] } | null;
  if (!r.ok || !Array.isArray(j?.itens)) throw new Error(j?.erro ?? 'A Nova não respondeu.');
  const porItem: Record<number, string> = {};
  for (const x of j.itens) if (Number.isInteger(x.item) && x.item >= 0 && x.item < itens.length && x.texto?.trim()) porItem[x.item] = x.texto.trim();
  // Item que o ambiente não tem: nome igual a um que já existe soma nele.
  const novos: string[] = [];
  for (const x of j.novos ?? []) {
    const nome = String(x.nome ?? '').trim(), t = String(x.texto ?? '').trim(); if (!nome || !t) continue;
    let k = itens.findIndex((i) => i.toLowerCase() === nome.toLowerCase());
    if (k < 0) k = itens.length + novos.push(nome) - 1;
    porItem[k] = porItem[k] ? `${porItem[k]} ${t}` : t;
  }
  return { porItem, sobra: String(j.sobra ?? '').trim(), novos };
}
