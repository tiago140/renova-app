// Fotos do item: visualizador (tela cheia), "O que esta foto mostra?" (marcação) e editor (desenhar na foto).
// Mesmo comportamento do Android: a edição grava uma foto NOVA (origem 'edicao') e esconde a original.
import { useEffect, useRef, useState } from 'react';
import { banco, type Foto } from './banco';
import { citadosNoTexto, marcacaoCanto, cantosPorItem, marcacoesDeComponente, marcacoesDeDefeito, nomeCitado } from './dominio/conferencia';
import { girar, miniatura } from './Camera';
import { Icone } from './Icone';

function useArquivo(id: string | null) {
  const [u, setU] = useState('');
  useEffect(() => {
    let url = ''; setU('');
    if (id) banco.arquivo(id).then((b) => {
      if (!b) return;
      // Vídeo: o iPhone recusa tocar com o "codecs=…" que a gravação põe no tipo; fica só "video/mp4" (02/01/2027).
      url = URL.createObjectURL(b.type.startsWith('video/') ? b.slice(0, b.size, b.type.split(';')[0]) : b); setU(url);
    });
    return () => { if (url) URL.revokeObjectURL(url); };
  }, [id]);
  return u;
}

export function EscolherMarcacao({ texto, exigeCantos, atual, aoEscolher, aoFechar }: {
  texto: string; exigeCantos: boolean; atual: string | null; aoEscolher: (m: string | null) => void; aoFechar: () => void;
}) {
  const cit = citadosNoTexto(texto);
  const grupo = (t: string, ops: (string | null)[]) => ops.length ? (
    <><h4 className="rot">{t}</h4><div className="chips">{ops.map((o) => (
      <button key={o ?? '-'} className={`chip ${o === atual ? 'sel' : ''}`} onClick={() => aoEscolher(o)}>{o ? nomeCitado(o) : 'Detalhe / extra'}</button>))}</div></>) : null;
  return (
    <div className="folha-fundo" onClick={aoFechar}>
      <div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>O que esta foto mostra?</h3>
        {exigeCantos && grupo('Fotos em X', Array.from({ length: cantosPorItem }, (_, i) => marcacaoCanto(i + 1)))}
        {grupo('Citado no texto', cit)}
        {grupo('Livre', [null])}
        {grupo('Componentes', marcacoesDeComponente.filter((m) => !cit.includes(m)))}
        {grupo('Defeitos', marcacoesDeDefeito.filter((m) => !cit.includes(m)))}
      </div>
    </div>
  );
}

export function Visualizador({ fotos, inicial, texto, exigeCantos, editavel, aoFechar, aoMarcar, aoApagar, aoEditar, soApagar }: {
  fotos: Foto[]; inicial: string; texto: string; exigeCantos: boolean; editavel: boolean; aoFechar: () => void; soApagar?: boolean;
  aoMarcar: (f: Foto, m: string | null) => Promise<void>; aoApagar: (f: Foto) => Promise<void>; aoEditar: (f: Foto, jpeg: Blob, mini: Blob) => Promise<void>;
}) {
  const [i, setI] = useState(() => Math.max(0, fotos.findIndex((f) => f.id === inicial)));
  const [marcar, setMarcar] = useState(false);
  const [editar, setEditar] = useState(false);
  const [confirmar, setConfirmar] = useState(false);
  const [girando, setGirando] = useState(false);
  const f = fotos[Math.min(i, fotos.length - 1)];
  const url = useArquivo(f?.id ?? null);
  const toque = useRef<number | null>(null);
  useEffect(() => { if (!fotos.length) aoFechar(); }, [fotos.length]); // eslint-disable-line react-hooks/exhaustive-deps
  if (!f) return null;
  const hora = new Date(f.capturada_em).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
  return (
    <div className="visu" onTouchStart={(e) => { toque.current = e.touches[0].clientX; }}
      onTouchEnd={(e) => { const x0 = toque.current; if (x0 == null) return; const dx = e.changedTouches[0].clientX - x0; if (Math.abs(dx) > 60) setI((k) => Math.max(0, Math.min(fotos.length - 1, k + (dx < 0 ? 1 : -1)))); toque.current = null; }}>
      <div className="visu-topo">
        <button className="cam-circ" onClick={aoFechar} aria-label="Fechar">✕</button>
        <div className="cam-tit"><b>{f.item}</b><span>{i + 1} de {fotos.length} · {hora}{f.lente ? ` · ${f.lente}` : ''}{f.origem === 'edicao' ? ' · editada' : ''}</span></div>
        <span className="cam-esp" />
      </div>
      <div className="visu-img">
        {f.midia === 'video' ? (url ? <video src={url} controls playsInline /> : null) : (url ? <img src={url} alt="" /> : null)}
        {i > 0 && <button className="visu-nav esq" onClick={() => setI(i - 1)} aria-label="Anterior"><Icone n="esq" cor="#fff" /></button>}
        {i < fotos.length - 1 && <button className="visu-nav dir" onClick={() => setI(i + 1)} aria-label="Próxima"><Icone n="dir" cor="#fff" /></button>}
      </div>
      {f.marcacao && <div className="visu-marca">{nomeCitado(f.marcacao)}</div>}
      {editavel && <div className="visu-acoes">
        {!soApagar && <button onClick={() => setMarcar(true)}><Icone n="etiqueta" cor="#fff" />Marcar</button>}
        {!soApagar && f.midia === 'foto' && <button onClick={() => setEditar(true)}><Icone n="lapis" cor="#fff" />Desenhar</button>}
        {!soApagar && f.midia === 'foto' && url && <button disabled={girando} onClick={async () => { setGirando(true); try { const b = await (await fetch(url)).blob(); const g = await girar(b, 90); await aoEditar(f, g, await miniatura(g)); } finally { setGirando(false); } }}><Icone n="sync" cor="#fff" />{girando ? 'Girando…' : 'Girar'}</button>}
        <button onClick={() => setConfirmar(true)}><Icone n="lixo" cor="#fff" />Apagar</button>
      </div>}
      {marcar && <EscolherMarcacao texto={texto} exigeCantos={exigeCantos} atual={f.marcacao} aoFechar={() => setMarcar(false)}
        aoEscolher={async (m) => { setMarcar(false); await aoMarcar(f, m); }} />}
      {confirmar && <div className="folha-fundo" onClick={() => setConfirmar(false)}><div className="folha" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Apagar esta {f.midia === 'video' ? 'gravação' : 'foto'}?</h3>
        <p className="pq">Ela sai da vistoria. O arquivo continua guardado no aparelho até a vistoria ser enviada.</p>
        <button className="grande vermelho" onClick={async () => { setConfirmar(false); await aoApagar(f); setI((k) => Math.max(0, k - 1)); }}>Apagar</button>
        <button className="grande claro" onClick={() => setConfirmar(false)}>Cancelar</button>
      </div></div>}
      {editar && url && <Editor url={url} aoFechar={() => setEditar(false)} aoSalvar={async (b, m) => { setEditar(false); await aoEditar(f, b, m); }} />}
    </div>
  );
}

// ---------- Editor: risco livre, seta, círculo, retângulo, texto ----------
type Ferr = 'livre' | 'seta' | 'circulo' | 'retangulo' | 'texto';
interface Traco { f: Ferr; cor: string; pts: [number, number][]; texto?: string }
const CORES = ['#E5322B', '#FFB238', '#FFFFFF', '#255EC9'];
const MAX_LADO = 2400;

function desenhar(ctx: CanvasRenderingContext2D, t: Traco, esc: number) {
  ctx.strokeStyle = t.cor; ctx.fillStyle = t.cor; ctx.lineWidth = 8 * esc; ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  ctx.shadowColor = 'rgba(0,0,0,.55)'; ctx.shadowBlur = 4 * esc;
  const [a, b] = [t.pts[0], t.pts[t.pts.length - 1]];
  if (!a) return;
  ctx.beginPath();
  if (t.f === 'livre') { ctx.moveTo(a[0], a[1]); t.pts.forEach((p) => ctx.lineTo(p[0], p[1])); ctx.stroke(); }
  else if (t.f === 'retangulo') { ctx.strokeRect(a[0], a[1], b[0] - a[0], b[1] - a[1]); }
  else if (t.f === 'circulo') { ctx.ellipse((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, Math.abs(b[0] - a[0]) / 2 || 1, Math.abs(b[1] - a[1]) / 2 || 1, 0, 0, Math.PI * 2); ctx.stroke(); }
  else if (t.f === 'seta') {
    ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); ctx.stroke();
    const ang = Math.atan2(b[1] - a[1], b[0] - a[0]); const L = 34 * esc;
    ctx.beginPath(); ctx.moveTo(b[0], b[1]);
    ctx.lineTo(b[0] - L * Math.cos(ang - 0.45), b[1] - L * Math.sin(ang - 0.45));
    ctx.lineTo(b[0] - L * Math.cos(ang + 0.45), b[1] - L * Math.sin(ang + 0.45)); ctx.closePath(); ctx.fill();
  } else if (t.f === 'texto' && t.texto) {
    ctx.font = `700 ${46 * esc}px Poppins, sans-serif`; ctx.textBaseline = 'top'; ctx.fillText(t.texto, a[0], a[1]);
  }
  ctx.shadowBlur = 0;
}

export function Editor({ url, aoFechar, aoSalvar }: { url: string; aoFechar: () => void; aoSalvar: (jpeg: Blob, mini: Blob) => Promise<void> }) {
  const cv = useRef<HTMLCanvasElement>(null);
  const img = useRef<HTMLImageElement | null>(null);
  const [tracos, setTracos] = useState<Traco[]>([]);
  const atual = useRef<Traco | null>(null);
  const [ferr, setFerr] = useState<Ferr>('circulo');
  const [cor, setCor] = useState(CORES[0]);
  const [salvando, setSalvando] = useState(false);
  const esc = useRef(1);

  useEffect(() => {
    const i = new Image(); i.onload = () => {
      img.current = i; const c = cv.current!; const k = Math.min(1, MAX_LADO / Math.max(i.naturalWidth, i.naturalHeight));
      c.width = Math.round(i.naturalWidth * k); c.height = Math.round(i.naturalHeight * k); esc.current = Math.max(c.width, c.height) / 1600; redesenhar([]);
    }; i.src = url;
  }, [url]); // eslint-disable-line react-hooks/exhaustive-deps
  function redesenhar(ts: Traco[], extra?: Traco | null) {
    const c = cv.current; const i = img.current; if (!c || !i) return;
    const ctx = c.getContext('2d')!; ctx.drawImage(i, 0, 0, c.width, c.height);
    [...ts, ...(extra ? [extra] : [])].forEach((t) => desenhar(ctx, t, esc.current));
  }
  const ponto = (e: React.PointerEvent): [number, number] => {
    const c = cv.current!; const r = c.getBoundingClientRect();
    return [((e.clientX - r.left) / r.width) * c.width, ((e.clientY - r.top) / r.height) * c.height];
  };
  function inicio(e: React.PointerEvent) {
    const p = ponto(e);
    if (ferr === 'texto') {
      const t = window.prompt?.('Texto na foto'); // pode não existir em alguns modos: sem texto, nada acontece
      if (t?.trim()) { const n = [...tracos, { f: ferr, cor, pts: [p], texto: t.trim() }]; setTracos(n); redesenhar(n); }
      return;
    }
    (e.target as Element).setPointerCapture(e.pointerId);
    atual.current = { f: ferr, cor, pts: [p] };
  }
  function move(e: React.PointerEvent) {
    const t = atual.current; if (!t) return;
    const p = ponto(e); if (t.f === 'livre') t.pts.push(p); else t.pts = [t.pts[0], p];
    redesenhar(tracos, t);
  }
  function fim() { const t = atual.current; atual.current = null; if (t && t.pts.length > 1) { const n = [...tracos, t]; setTracos(n); redesenhar(n); } }
  async function salvar() {
    if (!tracos.length) { aoFechar(); return; }
    setSalvando(true);
    try {
      redesenhar(tracos);
      const jpeg = await new Promise<Blob>((ok) => cv.current!.toBlob((b) => ok(b!), 'image/jpeg', 0.9));
      await aoSalvar(jpeg, await miniatura(jpeg));
    } finally { setSalvando(false); }
  }
  const FERR: [Ferr, string][] = [['circulo', '◯'], ['seta', '➜'], ['retangulo', '▭'], ['livre', '✎'], ['texto', 'Aa']];
  return (
    <div className="editor">
      <div className="visu-topo">
        <button className="cam-circ" onClick={aoFechar} aria-label="Cancelar">✕</button>
        <div className="cam-tit"><b>Marcar na foto</b><span>A original continua guardada</span></div>
        <button className="cam-circ" disabled={!tracos.length} onClick={() => { const n = tracos.slice(0, -1); setTracos(n); redesenhar(n); }} aria-label="Desfazer">↶</button>
      </div>
      <div className="editor-area"><canvas ref={cv} onPointerDown={inicio} onPointerMove={move} onPointerUp={fim} onPointerCancel={fim} /></div>
      <div className="editor-barra">
        <div className="editor-ferr">{FERR.map(([k, r]) => <button key={k} className={ferr === k ? 'sel' : ''} onClick={() => setFerr(k)}>{r}</button>)}</div>
        <div className="editor-cores">{CORES.map((c) => <button key={c} className={cor === c ? 'sel' : ''} style={{ background: c }} onClick={() => setCor(c)} aria-label={`Cor ${c}`} />)}</div>
        <button className="cam-pronto" disabled={salvando} onClick={salvar}>{salvando ? 'Salvando…' : 'Salvar'}</button>
      </div>
    </div>
  );
}
