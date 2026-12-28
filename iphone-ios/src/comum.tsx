// Peças usadas por várias telas do app de campo.
import { registroDoItem } from './dominio/informativo';
import { useCallback, useEffect, useRef, useState } from 'react';
import { banco, copia, hashBytes, uuid, type Foto, type Item, type Registro } from './banco';
import { agendarEnvio } from './servidor';
import { tipoEf } from './estruturaEntrada';
import { anotar, vistoriaEmUso } from './medidor';
import { type Capturada } from './Camera';
import { Icone } from './Icone';
import { nomeCitado } from './dominio/conferencia';

export type Tela = { t: 'inicio'; aba?: 'vistorias' | 'envio' } | { t: 'vistoria'; id: string; aba?: 'ambientes' | 'imovel' | 'envio' } | { t: 'item'; id: string; item: string } | { t: 'reparos'; id: string };
export const TIPO_ROT: Record<string, string> = { entrada: 'Entrada', saida: 'Saída', revistoria: 'Revistoria', constatacao: 'Constatação' };
export const Tipo = ({ t }: { t: string }) => <span className={`selo t-${t}`}>{(TIPO_ROT[t] ?? t).toUpperCase()}</span>;
// ===== Mapa: escolhe entre Waze, Google Maps e Mapas da Apple (e lembra, se o vistoriador quiser) =====
type AppMapa = 'waze' | 'google' | 'apple';
const APPS_MAPA: [AppMapa, string][] = [['waze', 'Waze'], ['google', 'Google Maps'], ['apple', 'Mapas (Apple)']];
export const mapaPreferido = (): AppMapa | null => { try { const x = localStorage.getItem('rv-mapa'); return x === 'waze' || x === 'google' || x === 'apple' ? x : null; } catch { return null; } };
export const nomeMapa = (a: AppMapa | null) => APPS_MAPA.find(([k]) => k === a)?.[1] ?? '';
export const esquecerMapa = () => { try { localStorage.removeItem('rv-mapa'); } catch { /* sem armazenamento */ } };
function linkMapa(app: AppMapa, lat?: number | null, lng?: number | null, endereco?: string) {
  const ll = lat && lng ? `${lat},${lng}` : ''; const q = encodeURIComponent(endereco ?? '');
  if (app === 'waze') return ll ? `https://waze.com/ul?ll=${ll}&navigate=yes` : `https://waze.com/ul?q=${q}&navigate=yes`;
  if (app === 'google') return `https://www.google.com/maps/dir/?api=1&destination=${ll || q}`;
  return `https://maps.apple.com/?daddr=${ll || q}`;
}
export function BotaoMapa({ className, lat, lng, endereco, rotulo = true }: { className: string; lat?: number | null; lng?: number | null; endereco: string; rotulo?: boolean }) {
  const [aberto, setAberto] = useState(false); const [sempre, setSempre] = useState(false);
  const pref = mapaPreferido();
  const escolher = (app: AppMapa) => { if (sempre) { try { localStorage.setItem('rv-mapa', app); } catch { /* sem armazenamento */ } } setAberto(false); };
  // Links de verdade (e não location.href): é o toque num link que faz o iPhone abrir o aplicativo instalado.
  if (pref) return <a className={className} href={linkMapa(pref, lat, lng, endereco)} target="_blank" rel="noopener" aria-label="Mapa"><Icone n="mapa" />{rotulo && 'Mapa'}</a>;
  return (<>
    <button className={className} onClick={() => setAberto(true)} aria-label="Mapa"><Icone n="mapa" />{rotulo && 'Mapa'}</button>
    {aberto && <div className="folha-fundo" onClick={() => setAberto(false)}><div className="folha" onClick={(e) => e.stopPropagation()} data-sem-arrasto>
      <span className="puxador" /><h3>Abrir o endereço em</h3>
      {APPS_MAPA.map(([k, n]) => <a key={k} className="bt-lar" style={{ justifyContent: 'center', textDecoration: 'none' }} href={linkMapa(k, lat, lng, endereco)} target="_blank" rel="noopener" onClick={() => escolher(k)}>{n}</a>)}
      <label className="pq" style={{ display: 'flex', gap: 8, alignItems: 'center' }}><input type="checkbox" checked={sempre} onChange={(e) => setSempre(e.target.checked)} />Usar sempre o que eu escolher agora</label>
      <p className="pq">Para trocar depois: Perfil › Aplicativo de mapa.</p>
    </div></div>}
  </>);
}

export function useTempo(inicio: string | null, fim: string | null) {
  const [, set] = useState(0);
  useEffect(() => { if (fim) return; const t = setInterval(() => set((x) => x + 1), 30000); return () => clearInterval(t); }, [fim]);
  if (!inicio) return '00:00';
  const m = Math.max(0, Math.floor(((fim ? new Date(fim) : new Date()).getTime() - new Date(inicio).getTime()) / 60000));
  return `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
}

/** Parágrafo longo: 2 linhas e "Saiba mais" (toque abre o texto inteiro). */
export function TextoCurto({ children, linhas = 2 }: { children: React.ReactNode; linhas?: number }) {
  const [aberto, setAberto] = useState(false);
  return <div className="texto-curto"><p className={`pq ${aberto ? '' : 'clamp'}`} style={aberto ? undefined : { WebkitLineClamp: linhas }}>{children}</p>
    <button className="lnk pq" onClick={() => setAberto(!aberto)}>{aberto ? 'Mostrar menos' : 'Saiba mais'}</button></div>;
}

export function BotaoBaixo({ children, onClick, cor = 'laranja', disabled }: { children: React.ReactNode; onClick: () => void; cor?: 'laranja' | 'marinho' | 'claro'; disabled?: boolean }) {
  return <div className="baixo"><button className={`grande ${cor}`} disabled={disabled} onClick={onClick}>{children}</button></div>;
}

export function novoItem(ambiente_id: string, nome: string, ordem: number, extra: Partial<Item> = {}): Item {
  return { id: uuid(), ambiente_id, nome, ordem, descricao: '', estado: '', material: '', cor: '', pintura: '', situacao: '', reparo: '', classificacao: '',
    quantidade: 1, cantos: 0, subitem: 0, pai_id: null, ficha: '{}', copiloto: '{}', entrada_texto: '', entrada_item_id: null, ...extra };
}

// Uma gravação por vez em cada vistoria: foto, ditado e texto ao mesmo tempo não se atropelam (nada se perde).
const filas = new Map<string, Promise<unknown>>();
function emFila<T>(id: string, f: () => Promise<T>): Promise<T> {
  const p = (filas.get(id) ?? Promise.resolve()).then(f, f); filas.set(id, p.catch(() => {})); return p;
}
export interface Desfazer { rotulo: string; registro: Registro }
/** Registro da vistoria + gravação. Com `desfazer`, guarda como estava antes (até 3 ações) para "Desfazer". */
export function useRegistro(id: string) {
  const [r, setR] = useState<Registro | null>(null);
  const [pilha, setPilha] = useState<Desfazer[]>([]);
  useEffect(() => { vistoriaEmUso(id); return () => vistoriaEmUso(null); }, [id]);
  useEffect(() => { banco.ler(id).then((x) => setR(x ?? null)); banco.chave<Desfazer[]>(`desfazer:${id}`).then((p) => setPilha(p ?? [])); }, [id]);
  const salvar = useCallback((f: (r: Registro) => void, desfazer?: string) => emFila(id, async () => {
    if (desfazer) {
      const antes = await banco.ler(id); if (!antes) return;
      const p = [...((await banco.chave<Desfazer[]>(`desfazer:${id}`)) ?? []), { rotulo: desfazer, registro: structuredClone(antes) }].slice(-3);
      await banco.guardarChave(`desfazer:${id}`, p); setPilha(p);
    }
    const atual = await banco.mudar(id, f); if (!atual) return;
    setR({ ...atual }); agendarEnvio();
  }), [id]);
  const recarregar = useCallback(async () => { const x = await banco.ler(id); if (x) setR(x); }, [id]);
  const desfazer = useCallback(async () => {
    const p = (await banco.chave<Desfazer[]>(`desfazer:${id}`)) ?? []; const u = p.pop(); if (!u) return null;
    const atual = await banco.ler(id);
    // as fotos tiradas depois continuam; só volta o que a ação mudou
    const fotosNovas = (atual?.fotos ?? []).filter((f) => !u.registro.fotos.some((x) => x.id === f.id));
    u.registro.fotos = [...u.registro.fotos.map((f) => ({ ...f, enviada_em: atual?.fotos.find((x) => x.id === f.id)?.enviada_em ?? f.enviada_em })), ...fotosNovas];
    u.registro.enviado_hash = null; if (atual?.equipe) u.registro.equipe = atual.equipe;
    await banco.gravar(u.registro); await banco.guardarChave(`desfazer:${id}`, p); setPilha(p); setR({ ...u.registro }); agendarEnvio();
    return u.rotulo;
  }, [id]);
  return { r, salvar, recarregar, desfazer, pilha };
}
/** Cópia do arquivo inteira na memória (vídeo grande fica como está). */
async function firme(b: Blob, tipo: string): Promise<Blob> {
  if (b.size > 40 * 1024 * 1024) return b;
  return new Blob([await b.arrayBuffer()], { type: b.type || tipo });
}
export async function guardarFoto(vid: string, itemId: string, item: string, ambiente: string, c: Capturada): Promise<Foto> {
  const id = uuid();
  // copia para a memória antes de guardar: o iPhone às vezes perde o conteúdo de um arquivo guardado só por referência
  const blob = await firme(c.blob, c.midia === 'video' ? 'video/mp4' : 'image/jpeg');
  if (!blob.size) throw new Error('a foto saiu vazia. Tire de novo.');
  const mini = await firme(c.mini, 'image/jpeg').catch(() => c.mini);
  c = { ...c, blob, mini: mini.size ? mini : blob };
  // O hash é do conteúdo que a câmera entregou. A foto só vale depois de gravada E lida de volta com o mesmo hash
  // (conferir só o tamanho não pega o arquivo vazio do iPhone). Até 3 gravações; sem sucesso, o vistoriador tira de novo ainda no imóvel.
  const bytes = await c.blob.arrayBuffer(); const hash = await hashBytes(bytes);
  const gravarConferindo = async (k: string, b: Blob, buf: ArrayBuffer, h: string | null) => {
    for (let t = 1; t <= 3; t++) {
      try {
        await banco.guardarArquivo(k, b);
        const lido = await banco.bytes(k);
        if (lido && lido.byteLength === buf.byteLength && (h == null || (await hashBytes(lido)) === h)) return true;
      } catch { /* tenta de novo */ }
      anotar('foto_gravacao_corrompida', null, { tentativa: t, midia: c.midia ?? 'foto' });
    }
    return false;
  };
  const guardou = await gravarConferindo(id, c.blob, bytes, c.blob.size > 40 * 1024 * 1024 ? null : hash);
  if (!guardou) { await banco.apagarArquivo(id).catch(() => {}); throw new Error('o aparelho não guardou a foto direito (memória cheia?). Tire de novo.'); }
  const bm = await c.mini.arrayBuffer();
  if (!(await gravarConferindo(`${id}.mini`, c.mini, bm, await hashBytes(bm)))) { await banco.apagarArquivo(id).catch(() => {}); await banco.apagarArquivo(`${id}.mini`).catch(() => {}); throw new Error('o aparelho não guardou a miniatura. Tire de novo.'); }
  if ((c.midia ?? 'foto') === 'foto') void copia.guardar(id, bytes, 'image/jpeg'); // segunda cópia até a foto subir ao servidor
  return { id, vistoria_id: vid, item_id: itemId, item, ambiente, midia: c.midia ?? 'foto', lente: c.lente, bytes: c.blob.size, sha256: hash,
    capturada_em: new Date().toISOString(), oculta: 0, origem: 'app', marcacao: null, enviada_em: null, nitidez: c.nitidez ?? null, hash: c.hash ?? null };
}

export function Mini({ id, f, abrir }: { id: string; f?: Foto; abrir?: () => void }) {
  const [u, setU] = useState('');
  useEffect(() => { let url = ''; banco.arquivo(`${id}.mini`).then((b) => { if (b) { url = URL.createObjectURL(b); setU(url); } }); return () => { if (url) URL.revokeObjectURL(url); }; }, [id]);
  return <span className={`mini ${f?.midia === 'video' ? 'video' : ''}`} onClick={abrir} role={abrir ? 'button' : undefined}>{u ? <img src={u} alt="" /> : null}{f?.marcacao && <i className="marca">{nomeCitado(f.marcacao)}</i>}</span>;
}


export function Barra({ r, voltar, buscar }: { r: Registro; voltar: () => void; buscar?: () => void }) {
  const tempo = useTempo(r.vistoria.inicio, r.vistoria.fim);
  const v = r.vistoria;
  return (
    <header className="barra">
      <button className="redondo" onClick={voltar} aria-label="Voltar"><Icone n="voltar" /></button>
      <div className="barra-t"><b>{v.endereco}</b><span><Tipo t={v.tipo} /> Tempo {tempo}</span></div>
      <BotaoMapa className="redondo" lat={v.latitude} lng={v.longitude} endereco={v.endereco} rotulo={false} />
      {buscar && <button className="redondo" onClick={buscar} aria-label="Buscar item"><Icone n="busca" /></button>}
    </header>
  );
}


/** Campo de texto que guarda o que se digita na hora (sem perder letra no iPhone) e grava ao sair ou após 0,6 s. */
export function Entrada({ valor, aoGravar, ...resto }: { valor: string; aoGravar: (v: string) => void } & Omit<React.InputHTMLAttributes<HTMLInputElement>, 'value' | 'onChange'>) {
  const [t, setT] = useState(valor); const foco = useRef(false); const tm = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  useEffect(() => { if (!foco.current) setT(valor); }, [valor]);
  const gravar = (v: string) => { clearTimeout(tm.current); if (v !== valor) aoGravar(v); };
  return <input {...resto} value={t} onFocus={() => { foco.current = true; }} onChange={(e) => { const v = e.target.value; setT(v); clearTimeout(tm.current); tm.current = setTimeout(() => gravar(v), 600); }} onBlur={() => { foco.current = false; gravar(t); }} />;
}

/** Observação do imóvel e termo de comparecimento: só registro, fora da comparação e das pendências. */
export const registroDe = (r: Registro, i: Item) => registroDoItem(r.ambientes.find((a) => a.id === i.ambiente_id)?.nome ?? '', i.nome, i.situacao);
/** Item pronto: na entrada, com texto e foto; na saída e na revistoria, com a situação marcada. Registro: com texto ou foto. */
export const itemPronto = (r: Registro, i: Item) => (registroDe(r, i) ? !!i.descricao.trim() || r.fotos.some((f) => f.item_id === i.id && !f.oculta) : tipoEf(r) === 'entrada' || r.vistoria.tipo === 'constatacao'
  ? !!i.descricao.trim() && r.fotos.some((f) => f.item_id === i.id && !f.oculta) : !!i.situacao);
export const contarProntos = (r: Registro) => { const l = r.itens.filter((i) => !registroDe(r, i)); return { prontos: l.filter((i) => itemPronto(r, i)).length, total: l.length }; };
/** Último ambiente em que o vistoriador mexeu, por vistoria (só enquanto o app está aberto). */
export const ultimoAmbiente = new Map<string, string>();
