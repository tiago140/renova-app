// Banco local do app de campo (IndexedDB): vistorias inteiras (mesmo formato do snapshot do app Android),
// os arquivos das fotos e a fila de envio. Nada depende de internet para gravar.

export interface Vistoria {
  id: string; tipo: 'entrada' | 'saida' | 'constatacao' | 'revistoria'; status: 'emAndamento' | 'finalizadaAguardandoEnvio';
  endereco: string; agenda_id: string | null; agendada_para: string; solicitante: string; vistoriador: string;
  codigo_rv: string | null; tipo_imovel: string; metragem: number | null; garantia: string; observacoes: string;
  inicio: string; fim: string | null; latitude: number | null; longitude: number | null; raio_m: number; excecao_local: number;
  com_chaves: number | null; qtd_chaves: number; desc_chaves: string; motivo_sem_chaves: string; local_chaves: string;
  faxinado: number | null; entrada_id: string | null; origem_remota: string | null; entrada_resumo: string; distancia_conclusao: number | null;
}
export interface Ambiente { id: string; vistoria_id: string; nome: string; ordem: number; observacao: string; complemento: string; faxina: number | null; faxina_texto: string }
export interface Item {
  id: string; ambiente_id: string; nome: string; ordem: number; descricao: string; estado: string; material: string; cor: string; pintura: string;
  situacao: string; reparo: string; classificacao: string; quantidade: number; cantos: number; subitem: number; pai_id: string | null;
  ficha: string; copiloto: string; entrada_texto: string; entrada_item_id: string | null;
}
export interface Medidor { vistoria_id: string; tipo: 'agua' | 'energia' | 'gas'; numero: string; leitura: string; ligado: number; nao_possui: number }
export interface Foto {
  id: string; vistoria_id: string; item_id: string; item: string; ambiente: string; midia: 'foto' | 'video'; lente: string;
  bytes: number; sha256: string; capturada_em: string; oculta: number; origem: string; marcacao: string | null;
  origem_id?: string | null; nitidez?: number | null; hash?: string | null; enviada_em?: string | null; mini_enviada?: boolean;
}
export interface Registro {
  vistoria: Vistoria; ambientes: Ambiente[]; itens: Item[]; medidores: Medidor[]; fotos: Foto[];
  atualizado_em: string; enviado_hash?: string | null; enviado_em?: string | null; dono: string;
  equipe?: import('./equipe').Equipe | null;
  /** Saída/revistoria: fotos da vistoria de origem por item (caminho no servidor), para comparar. */
  entrada_fotos?: Record<string, string[]>;
  /** Pedidos de "refazer" do escritório e itens reabertos (vistoria em ajuste). */
  refazer?: { pedidos: Record<string, unknown>[]; liberados: Record<string, string>; em: string } | null;
}

const NOME = 'renova-campo';
let _db: Promise<IDBDatabase> | null = null;
function abrir(): Promise<IDBDatabase> {
  if (_db) return _db;
  _db = new Promise((ok, erro) => {
    const r = indexedDB.open(NOME, 1);
    r.onupgradeneeded = () => {
      const db = r.result;
      db.createObjectStore('vistorias', { keyPath: 'vistoria.id' });
      db.createObjectStore('arquivos');   // fotoId → Blob (e fotoId.mini → Blob)
      db.createObjectStore('chaves');     // config: agenda em cache, sessão etc.
    };
    r.onsuccess = () => ok(r.result);
    r.onerror = () => erro(r.error);
  });
  return _db;
}
function tx<T>(loja: string, modo: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T> | void): Promise<T> {
  return abrir().then((db) => new Promise<T>((ok, erro) => {
    const t = db.transaction(loja, modo);
    const s = t.objectStore(loja);
    const req = fn(s);
    t.oncomplete = () => ok(req ? (req as IDBRequest<T>).result : (undefined as T));
    t.onerror = () => erro(t.error);
    t.onabort = () => erro(t.error ?? new Error('Gravação cancelada (memória do aparelho cheia?)'));
  }));
}

export const banco = {
  listar: () => tx<Registro[]>('vistorias', 'readonly', (s) => s.getAll()),
  ler: (id: string) => tx<Registro | undefined>('vistorias', 'readonly', (s) => s.get(id)),
  gravar: (r: Registro) => { r.atualizado_em = new Date().toISOString(); return tx('vistorias', 'readwrite', (s) => s.put(r)); },
  /** Lê, muda e grava na MESMA transação: nada que aconteça ao mesmo tempo (foto, ditado, envio) se perde. */
  mudar: (id: string, f: (r: Registro) => void | false) => abrir().then((db) => new Promise<Registro | undefined>((ok, erro) => {
    const t = db.transaction('vistorias', 'readwrite'); const st = t.objectStore('vistorias'); let fim: Registro | undefined;
    const g = st.get(id);
    g.onsuccess = () => { const r = g.result as Registro | undefined; if (!r) return; try { if (f(r) === false) { fim = r; return; } } catch (e) { t.abort(); erro(e); return; } r.atualizado_em = new Date().toISOString(); st.put(r); fim = r; };
    t.oncomplete = () => ok(fim); t.onerror = () => erro(t.error); t.onabort = () => erro(t.error ?? new Error('Gravação cancelada (memória do aparelho cheia?)'));
  })),
  apagar: (id: string) => tx('vistorias', 'readwrite', (s) => s.delete(id)),
  arquivo: (k: string) => tx<Blob | undefined>('arquivos', 'readonly', (s) => s.get(k)),
  guardarArquivo: (k: string, b: Blob) => tx('arquivos', 'readwrite', (s) => s.put(b, k)),
  apagarArquivo: (k: string) => tx('arquivos', 'readwrite', (s) => s.delete(k)),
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
export async function sha256(b: Blob) {
  const h = await crypto.subtle.digest('SHA-256', await b.arrayBuffer());
  return [...new Uint8Array(h)].map((x) => x.toString(16).padStart(2, '0')).join('');
}

/** O snapshot no formato do app Android (dados/snapshot_vistoria.dart), para o painel ler igual. */
export function snapshot(r: Registro) {
  const v: Record<string, unknown> = { ...r.vistoria };
  if (v.codigo_rv == null) delete v.codigo_rv;
  if (!v.local_chaves) delete v.local_chaves;
  if (!v.garantia) delete v.garantia;
  return {
    versao: 1,
    vistoria: v,
    ambientes: [...r.ambientes].sort((a, b) => a.ordem - b.ordem),
    itens: r.itens,
    medidores: r.medidores,
    fotos: r.fotos.map(({ enviada_em: _e, mini_enviada: _m, hash: _h, ...f }) => ({ ...f, storage_path: caminhoNoServidor(f, pasta(r)) })),
  };
}
/** Na vistoria em equipe as fotos vão na subpasta do membro: {vistoria}/{membro}/{foto}. */
export const pasta = (r: Registro) => (r.equipe ? r.equipe.eu.trim().toLowerCase().replace(/[^a-z0-9]/g, '_') : '');
export const caminhoNoServidor = (f: Pick<Foto, 'vistoria_id' | 'id' | 'midia'>, sub = '') => `${f.vistoria_id}/${sub ? `${sub}/` : ''}${f.id}.${f.midia === 'video' ? 'mp4' : 'jpg'}`;
export async function hashTexto(t: string) {
  const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t));
  return [...new Uint8Array(h)].map((x) => x.toString(16).padStart(2, '0')).join('');
}
