// Banco local do app de campo (IndexedDB): vistorias inteiras (mesmo formato do snapshot do app Android),
// os arquivos das fotos e a fila de envio. Nada depende de internet para gravar.

export interface Vistoria {
  id: string; tipo: 'entrada' | 'saida' | 'constatacao' | 'revistoria'; status: 'emAndamento' | 'finalizadaAguardandoEnvio';
  endereco: string; agenda_id: string | null; agendada_para: string; solicitante: string; vistoriador: string;
  codigo_rv: string | null; tipo_imovel: string; metragem: number | null; garantia: string; observacoes: string;
  inicio: string; fim: string | null; latitude: number | null; longitude: number | null; raio_m: number; excecao_local: number;
  com_chaves: number | null; qtd_chaves: number; desc_chaves: string; motivo_sem_chaves: string; local_chaves: string;
  faxinado: number | null; /** Saída livre: entrada de terceiros, sem entrada nossa; o vistoriador faz do zero (Tiago, 27/12/2026). */ livre?: boolean; entrada_id: string | null; origem_remota: string | null; entrada_resumo: string; distancia_conclusao: number | null;
}
export interface Ambiente { id: string; vistoria_id: string; nome: string; ordem: number; observacao: string; complemento: string; faxina: number | null; faxina_texto: string; extra?: number }
export interface Item {
  id: string; ambiente_id: string; nome: string; ordem: number; descricao: string; estado: string; material: string; cor: string; pintura: string;
  situacao: string; reparo: string; classificacao: string; quantidade: number; cantos: number; subitem: number; pai_id: string | null;
  ficha: string; copiloto: string; entrada_texto: string; entrada_item_id: string | null;
  /** Adicionado pelo vistoriador numa vistoria que veio da entrada (Tiago, 24/12/2026). */
  extra?: number;
}
export interface Medidor { vistoria_id: string; tipo: 'agua' | 'energia' | 'gas'; numero: string; leitura: string; ligado: number; nao_possui: number }
export interface Foto {
  id: string; vistoria_id: string; item_id: string; item: string; ambiente: string; midia: 'foto' | 'video'; lente: string;
  bytes: number; sha256: string; capturada_em: string; oculta: number; origem: string; marcacao: string | null;
  origem_id?: string | null; nitidez?: number | null; hash?: string | null; enviada_em?: string | null; mini_enviada?: boolean; ia?: boolean;
}
export interface Registro {
  vistoria: Vistoria; ambientes: Ambiente[]; itens: Item[]; medidores: Medidor[]; fotos: Foto[];
  /** Termo de comparecimento assinado na tela (dominio/termo.ts). */
  termo?: import('./dominio/termo').Termo | null;
  atualizado_em: string; enviado_hash?: string | null; enviado_em?: string | null; dono: string;
  equipe?: import('./equipe').Equipe | null;
  /** Saída/revistoria: fotos da vistoria de origem por item (caminho no servidor), para comparar. */
  entrada_fotos?: Record<string, string[]>;
  /** Data (ISO) de cada foto de `entrada_fotos`, na mesma ordem; faltando, o selo fica sem data. */
  entrada_fotos_em?: Record<string, string[]>;
  /** A estrutura veio do arquivo da entrada (ZIP + JSON + PDF) e está travada. */
  entrada_zip?: boolean;
  /** As fotos já saíram do aparelho depois do backup de 24 h, conferidas no servidor (não são fotos perdidas). */
  fotos_fora?: string | null;
  /** Pedidos de "refazer" do escritório e itens reabertos (vistoria em ajuste). */
  refazer?: { pedidos: Record<string, unknown>[]; liberados: Record<string, string>; em: string } | null;
}

import { anotar } from './medidor';

const NOME = 'renova-campo';
let _db: Promise<IDBDatabase> | null = null;
function abrir(): Promise<IDBDatabase> {
  if (_db) return _db;
  const p = new Promise<IDBDatabase>((ok, erro) => {
    const r = indexedDB.open(NOME, 1);
    r.onupgradeneeded = () => {
      const db = r.result;
      db.createObjectStore('vistorias', { keyPath: 'vistoria.id' });
      db.createObjectStore('arquivos');   // fotoId → Blob (e fotoId.mini → Blob)
      db.createObjectStore('chaves');     // config: agenda em cache, sessão etc.
    };
    r.onsuccess = () => {
      const db = r.result;
      db.onclose = () => { if (_db === p) _db = null; };
      db.onversionchange = () => { try { db.close(); } catch { /* */ } if (_db === p) _db = null; };
      ok(db);
    };
    r.onerror = () => { if (_db === p) _db = null; erro(r.error ?? new Error('Não abriu a memória do aparelho.')); };
  });
  _db = p;
  return p;
}
/** Larga a ligação com o banco; a próxima gravação abre outra. */
function religar() { const p = _db; _db = null; p?.then((db) => { try { db.close(); } catch { /* */ } }).catch(() => {}); }
// O iPhone às vezes perde a ligação com o banco quando o app volta do segundo plano, e aí o pedido nunca responde
// (a foto não grava e tudo o que vem depois fica esperando). Ao voltar para a tela, abre uma ligação nova.
if (typeof document !== 'undefined') document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') religar(); });

const PRAZO = 12000;
class SemResposta extends Error {}
/** Uma operação no banco com prazo: sem resposta (ou ligação perdida), cancela, abre outra ligação e tenta de novo uma vez. */
async function operar<T>(fazer: (db: IDBDatabase, guardar: (t: IDBTransaction) => void) => Promise<T>, prazo = PRAZO): Promise<T> {
  const t0 = performance.now();
  for (let vez = 0; ; vez++) {
    let t: IDBTransaction | null = null; let timer: ReturnType<typeof setTimeout> | undefined;
    const limite = new Promise<never>((_, e) => { timer = setTimeout(() => e(new SemResposta()), prazo); });
    try {
      const db = await Promise.race([abrir(), limite]);
      const r = await Promise.race([fazer(db, (x) => { t = x; }), limite]);
      const ms = performance.now() - t0; if (ms > 800 || vez) anotar(vez ? 'banco_recuperou' : 'banco_lento', ms, { loja: (t as IDBTransaction | null)?.objectStoreNames?.[0] ?? '' });
      return r;
    } catch (e) {
      const er = e as Error;
      const perdeu = er instanceof SemResposta || /InvalidStateError|UnknownError|TransactionInactiveError/.test(er?.name ?? '') || /connection|database server/i.test(er?.message ?? '');
      if (!perdeu) throw e;
      try { (t as IDBTransaction | null)?.abort(); } catch { /* já acabou */ }
      anotar(vez >= 2 ? 'banco_falhou' : 'banco_sem_resposta', performance.now() - t0, { erro: er instanceof SemResposta ? 'prazo' : String(er?.name || er?.message).slice(0, 80) });
      religar();
      // 20/12/2026: três tentativas com espera crescente (antes era uma só e a foto ficava sem gravar).
      if (vez >= 2) throw new Error('o aparelho não respondeu ao gravar. Feche o app e abra de novo.');
      await new Promise((ok) => setTimeout(ok, vez === 0 ? 300 : 1200));
    } finally { clearTimeout(timer); }
  }
}
function tx<T>(loja: string, modo: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T> | void, prazo = PRAZO): Promise<T> {
  return operar<T>((db, guardar) => new Promise<T>((ok, erro) => {
    const t = db.transaction(loja, modo); guardar(t);
    const s = t.objectStore(loja);
    const req = fn(s);
    t.oncomplete = () => ok(req ? (req as IDBRequest<T>).result : (undefined as T));
    // Sem motivo informado, o iPhone manda nulo e quem lê a mensagem quebra.
    t.onerror = () => erro(t.error ?? new Error('Não gravou na memória do aparelho.'));
    t.onabort = () => erro(t.error ?? new Error('Gravação cancelada (memória do aparelho cheia?)'));
  }), prazo);
}

// Arquivos das fotos. No iPhone, um Blob guardado no IndexedDB fica num arquivo à parte e às vezes volta com o tamanho certo e
// sem conteúdo (o servidor recebia a foto vazia). Por isso fotos e miniaturas são guardadas como bytes (ArrayBuffer), dentro do
// próprio banco; só vídeo grande continua como Blob. Quem lê recebe sempre um Blob, como antes (arquivos antigos também funcionam).
const LIMITE_BYTES = 40 * 1024 * 1024;
type Guardado = Blob | { buf: ArrayBuffer; tipo: string };
const comoBlob = (v: Guardado | undefined): Blob | undefined => (!v ? undefined : v instanceof Blob ? v : new Blob([v.buf], { type: v.tipo }));
export async function hashBytes(b: ArrayBuffer) {
  const h = await crypto.subtle.digest('SHA-256', b);
  return [...new Uint8Array(h)].map((x) => x.toString(16).padStart(2, '0')).join('');
}
/** Segunda cópia da foto, em outro lugar do aparelho (Cache Storage), até ela subir ao servidor: se o arquivo principal
 *  estragar, a foto volta daqui. Falhar aqui nunca atrapalha a foto. */
const CACHE_COPIA = 'renova-fotos-copia';
const urlCopia = (k: string) => `/copia-foto/${encodeURIComponent(k)}`;
export const copia = {
  async guardar(k: string, buf: ArrayBuffer, tipo: string): Promise<boolean> {
    try { if (typeof caches === 'undefined' || buf.byteLength > LIMITE_BYTES) return false; const c = await caches.open(CACHE_COPIA); await c.put(urlCopia(k), new Response(buf.slice(0), { headers: { 'content-type': tipo } })); return true; } catch { return false; }
  },
  async ler(k: string): Promise<ArrayBuffer | null> {
    try { if (typeof caches === 'undefined') return null; const r = await (await caches.open(CACHE_COPIA)).match(urlCopia(k)); return r ? await r.arrayBuffer() : null; } catch { return null; }
  },
  async apagar(k: string) { try { if (typeof caches !== 'undefined') await (await caches.open(CACHE_COPIA)).delete(urlCopia(k)); } catch { /* */ } },
};

export const banco = {
  listar: () => tx<Registro[]>('vistorias', 'readonly', (s) => s.getAll()),
  ler: (id: string) => tx<Registro | undefined>('vistorias', 'readonly', (s) => s.get(id)),
  gravar: (r: Registro) => { r.atualizado_em = new Date().toISOString(); return tx('vistorias', 'readwrite', (s) => s.put(r)); },
  /** Lê, muda e grava na MESMA transação: nada que aconteça ao mesmo tempo (foto, ditado, envio) se perde. */
  mudar: (id: string, f: (r: Registro) => void | false) => operar((db, guardar) => new Promise<Registro | undefined>((ok, erro) => {
    const t = db.transaction('vistorias', 'readwrite'); guardar(t); const st = t.objectStore('vistorias'); let fim: Registro | undefined;
    const g = st.get(id);
    g.onsuccess = () => { const r = g.result as Registro | undefined; if (!r) return; try { if (f(r) === false) { fim = r; return; } } catch (e) { t.abort(); erro(e); return; } r.atualizado_em = new Date().toISOString(); st.put(r); fim = r; };
    t.oncomplete = () => ok(fim); t.onerror = () => erro(t.error ?? new Error('Não gravou na memória do aparelho.')); t.onabort = () => erro(t.error ?? new Error('Gravação cancelada (memória do aparelho cheia?)'));
  })),
  apagar: (id: string) => tx('vistorias', 'readwrite', (s) => s.delete(id)),
  arquivo: async (k: string): Promise<Blob | undefined> => comoBlob(await tx<Guardado | undefined>('arquivos', 'readonly', (s) => s.get(k))),
  /** O conteúdo do arquivo em bytes (nulo se não existe ou não dá para ler). */
  bytes: async (k: string): Promise<ArrayBuffer | null> => {
    const v = await tx<Guardado | undefined>('arquivos', 'readonly', (s) => s.get(k)); if (!v) return null;
    if (v instanceof Blob) { try { return await v.arrayBuffer(); } catch { return null; } }
    return v.buf ?? null;
  },
  guardarBytes: (k: string, buf: ArrayBuffer, tipo: string) => tx('arquivos', 'readwrite', (s) => s.put({ buf, tipo }, k), 45000),
  guardarArquivo: async (k: string, b: Blob) => {
    if (b.size > LIMITE_BYTES) return tx('arquivos', 'readwrite', (s) => s.put(b, k), 45000);
    const buf = await b.arrayBuffer(); if (!buf.byteLength) throw new Error('arquivo vazio');
    return tx('arquivos', 'readwrite', (s) => s.put({ buf, tipo: b.type }, k), 45000);
  },
  apagarArquivo: async (k: string) => { await tx('arquivos', 'readwrite', (s) => s.delete(k)); void copia.apagar(k); },
  chave: <T,>(k: string) => tx<T | undefined>('chaves', 'readonly', (s) => s.get(k)),
  guardarChave: (k: string, v: unknown) => tx('chaves', 'readwrite', (s) => s.put(v, k)),
};

/** Pede ao iPhone para não apagar os dados do app quando faltar espaço. */
export async function pedirArmazenamentoPersistente() {
  try { if (navigator.storage?.persist) return await navigator.storage.persist(); } catch { /* sem suporte */ }
  return false;
}
export async function espacoLivre(): Promise<{ usado: number; total: number } | null> {
  try { const e = await navigator.storage.estimate(); return { usado: e.usage ?? 0, total: e.quota ?? 0 }; } catch { return null; }
}

export const uuid = () => crypto.randomUUID();
export async function sha256(b: Blob) { return hashBytes(await b.arrayBuffer()); }

/** O snapshot no formato do app Android (dados/snapshot_vistoria.dart), para o painel ler igual. */
export function snapshot(r: Registro) {
  const v: Record<string, unknown> = { ...r.vistoria };
  if (v.codigo_rv == null) delete v.codigo_rv;
  if (!v.local_chaves) delete v.local_chaves;
  if (!v.garantia) delete v.garantia;
  // `livre: true` só vai na saída livre de verdade; as demais vistorias mantêm o mesmo snapshot (e o mesmo hash).
  if (!(v.livre && r.vistoria.tipo === 'saida' && !r.vistoria.entrada_id && !r.entrada_zip && !r.itens.some((i) => !!i.entrada_item_id))) delete v.livre;
  return {
    versao: 1,
    vistoria: v,
    ambientes: [...r.ambientes].sort((a, b) => a.ordem - b.ordem),
    itens: r.itens,
    medidores: r.medidores,
    ...(r.termo ? { termo: r.termo } : {}),
    fotos: r.fotos.map(({ enviada_em: _e, mini_enviada: _m, hash: _h, ia: _i, ...f }) => ({ ...f, storage_path: caminhoNoServidor(f, pasta(r)) })),
  };
}
/** Na vistoria em equipe as fotos vão na subpasta do membro: {vistoria}/{membro}/{foto}. */
export const pasta = (r: Registro) => (r.equipe ? r.equipe.eu.trim().toLowerCase().replace(/[^a-z0-9]/g, '_') : '');
export const caminhoNoServidor = (f: Pick<Foto, 'vistoria_id' | 'id' | 'midia'>, sub = '') => `${f.vistoria_id}/${sub ? `${sub}/` : ''}${f.id}.${f.midia === 'video' ? 'mp4' : 'jpg'}`;
export async function hashTexto(t: string) {
  const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t));
  return [...new Uint8Array(h)].map((x) => x.toString(16).padStart(2, '0')).join('');
}
