// PDF da vistoria inicial junto com a vistoria (Tiago, 24/12/2026: "não pode atrapalhar ele"). Meia tela em cima, com o item
// funcionando embaixo; minimizado, vira um botão e volta na mesma página; tela cheia para ler com calma. Fica montado na raiz
// do app: trocar de item não fecha nem recarrega, e o PDF vai sozinho à página do item novo.
import { useCallback, useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Icone } from './Icone';
import { pegarPdf, salvarPdf } from './pdfEntrada';
import type { Documento } from './leitorPdf';
import type { Linha } from './dominio/paginaDoItem';

type Modo = 'meia' | 'cheia' | 'min';
export interface PdfAberto { agendaId: string; titulo: string; nomeArquivo: string; ambiente?: string; item?: string; modo: Modo }
let aberto: PdfAberto | null = null; const ouvintes = new Set<() => void>();
const mudar = (x: PdfAberto | null) => { aberto = x; ouvintes.forEach((f) => f()); };
export const abrirPdf = (x: Omit<PdfAberto, 'modo'>, modo: Modo = 'meia') => mudar({ ...x, modo });
export const fecharPdf = () => { if (aberto) mudar(null); };
/** O item na tela mudou: se o PDF desta vistoria está aberto (ou minimizado), ele acompanha. */
export const pdfAcompanha = (agendaId: string | null | undefined, ambiente: string, item: string) => { if (aberto && aberto.agendaId === agendaId && (aberto.ambiente !== ambiente || aberto.item !== item)) mudar({ ...aberto, ambiente, item }); };
export const usePdfAberto = () => useSyncExternalStore((f) => { ouvintes.add(f); return () => { ouvintes.delete(f); }; }, () => aberto);

function Pagina({ doc, n, largura, prop }: { doc: Documento; n: number; largura: number; prop: number }) {
  const caixa = useRef<HTMLDivElement>(null); const [perto, setPerto] = useState(false);
  useEffect(() => { const o = new IntersectionObserver(([e]) => setPerto(e.isIntersecting), { root: caixa.current?.closest('.pdf-rola'), rootMargin: '900px 0px' }); if (caixa.current) o.observe(caixa.current); return () => o.disconnect(); }, []);
  const cv = useRef<HTMLCanvasElement>(null);
  // fora da vista a página é solta: PDF grande não pesa na memória do celular
  useEffect(() => { if (!perto || !cv.current) return; const c = cv.current; let vivo = true; import('./leitorPdf').then((l) => { if (vivo) return l.desenharPagina(doc, n, c, largura); }).catch(() => {}); return () => { vivo = false; c.width = c.height = 0; }; }, [perto, doc, n, largura]);
  return <div className="pdf-pg" data-n={n} ref={caixa} style={{ width: largura, height: Math.round(largura * prop) }}>{perto ? <canvas ref={cv} /> : null}</div>;
}

/** Colocado uma vez só, na raiz do app. */
export function PdfDaVistoria() { const x = usePdfAberto(); return x ? <Visor key={x.agendaId} x={x} /> : null; }

function Visor({ x }: { x: PdfAberto }) {
  const { agendaId, ambiente, item, modo } = x;
  const [doc, setDoc] = useState<Documento | null>(null); const [blob, setBlob] = useState<Blob | null>(null); const [erro, setErro] = useState(''); const [txts, setTxts] = useState<{ linhas: Linha[]; paginas: string[] } | null>(null);
  const [prop, setProp] = useState(1.414); const [zoom, setZoom] = useState(1); const [pg, setPg] = useState(1); const [aviso, setAviso] = useState('');
  const [digitando, setDigitando] = useState(false);
  const rola = useRef<HTMLDivElement>(null); const base = Math.min(window.innerWidth, 900) - 16; const pos = useRef(0); const jaFoi = useRef(false);
  /** `y` = altura do item na página: a linha fica um pouco abaixo do topo, com o título do ambiente à vista quando couber. */
const alt = useRef(0); alt.current = Math.round(Math.round(base * zoom) * prop);
  const irPara = useCallback((n: number, y = 0, suave = false) => {
    const r = rola.current; if (!r) return; const h = alt.current; const visivel = r.clientHeight > 0;   // minimizado não tem altura: guarda o ponto para a volta
    let alvo = (n - 1) * (h + 8) + (y ? Math.max(0, y * h - 56) : 0); if (visivel) alvo = Math.max(0, Math.min(r.scrollHeight - r.clientHeight, alvo));
    // item vizinho: desliza até ele; longe ou escondido, vai direto
    if (visivel) { if (suave && Math.abs(alvo - r.scrollTop) < r.clientHeight * 3 && !matchMedia('(prefers-reduced-motion: reduce)').matches) r.scrollTo({ top: alvo, behavior: 'smooth' }); else r.scrollTop = alvo; }
    pos.current = alvo; setPg(n);
  }, []);
  const trocar = (m: Modo) => mudar({ ...x, modo: m });
  const escondido = modo === 'min' || (modo === 'meia' && digitando);
  useEffect(() => {
    let vivo = true; let d: Documento | null = null;
    (async () => {
      const b = await pegarPdf(agendaId); if (!vivo) return;
      if (!b) return setErro(navigator.onLine ? 'O PDF não está disponível agora. Tente de novo ou avise o escritório.' : 'Sem internet para abrir o PDF. Este ainda não foi baixado para o celular.');
      setBlob(b);
      try {
        const l = await import('./leitorPdf'); d = await l.abrirDocumento(b); if (!vivo) return void d.destroy();
        const p1 = (await d.getPage(1)).getViewport({ scale: 1 }); setProp(p1.height / p1.width); setDoc(d);
        const t = await l.linhasDoPdf(d); if (vivo) setTxts({ linhas: t, paginas: l.textosDasPaginas(d, t) });
      } catch { if (vivo) setErro('Não foi possível mostrar este PDF aqui. Use Baixar para abrir em outro aplicativo.'); }
    })();
    return () => { vivo = false; void d?.destroy(); };
  }, [agendaId]);
  // vai à página do ambiente e do item, ao abrir e a cada item novo; sem achar, fica onde está
  useEffect(() => {
    if (!txts || !ambiente) return;
    import('./leitorPdf').then((l) => {
      const ponto = l.acharPonto(txts.linhas, ambiente, item ?? ''); const a = ponto ?? l.acharPagina(txts.paginas, ambiente, item ?? '');
      if (a) { irPara(a.pagina, ponto?.y ?? 0, jaFoi.current); jaFoi.current = true; setAviso(`${ambiente}${a.exato && item ? ` › ${item}` : ''}: página ${a.pagina}`); }
      else setAviso(txts.paginas.every((t) => t.trim().length < 20) ? 'Este PDF é uma imagem: procure pelas páginas.' : `"${ambiente}" não aparece com este nome no PDF.`);
    }).catch(() => {});
  }, [txts, ambiente, item, irPara]);
  useEffect(() => { if (!aviso) return; const t = setTimeout(() => setAviso(''), 4000); return () => clearTimeout(t); }, [aviso]);
  // com o teclado aberto o PDF sai da frente; ao terminar de digitar, volta sozinho
  useEffect(() => {
    const ent = (e: FocusEvent) => { if ((e.target as HTMLElement)?.matches?.('textarea, input:not([type=checkbox])')) setDigitando(true); }; const sai = () => setDigitando(false);
    document.addEventListener('focusin', ent); document.addEventListener('focusout', sai); return () => { document.removeEventListener('focusin', ent); document.removeEventListener('focusout', sai); };
  }, []);
  useEffect(() => { const h = document.documentElement; h.dataset.pdf = escondido ? '' : modo; return () => { delete h.dataset.pdf; }; }, [escondido, modo]);
  useEffect(() => { if (!escondido && rola.current) rola.current.scrollTop = pos.current; }, [escondido, modo, doc]);
  const aoRolar = () => { const r = rola.current; if (!r || escondido || !r.clientHeight) return; pos.current = r.scrollTop; const m = r.scrollTop + r.clientHeight / 3; for (const e of r.querySelectorAll<HTMLElement>('.pdf-pg')) if (e.offsetTop + e.offsetHeight > m) { setPg(Number(e.dataset.n)); break; } };
  const mudarZoom = (z: number) => { const n = pg; setZoom(Math.max(1, Math.min(4, z))); setTimeout(() => irPara(n), 40); };
  return (<>
    {modo === 'min' && <button className="pdf-bolha" onClick={() => trocar('meia')} aria-label="Voltar ao PDF"><Icone n="documento" t={20} cor="#fff" />PDF · pág. {pg}</button>}
    <div className={`pdf-tela ${modo === 'cheia' ? 'cheia' : 'meia'}`} hidden={escondido} data-sem-arrasto>
      <header><button className="pdf-ic" onClick={() => trocar('min')} aria-label="Minimizar o PDF"><Icone n="menos" cor="#fff" /></button>
        <div className="pdf-tit"><b>{aviso || x.titulo}</b><span>{doc ? `página ${pg} de ${doc.numPages}` : erro ? '' : 'Abrindo o PDF…'}</span></div>
        {modo === 'cheia' && <button className="pdf-baixar" disabled={!blob} onClick={() => blob && salvarPdf(blob, x.nomeArquivo)}><Icone n="baixar" t={18} />Baixar</button>}
        <button className="pdf-ic" onClick={() => trocar(modo === 'cheia' ? 'meia' : 'cheia')} aria-label={modo === 'cheia' ? 'Meia tela' : 'Tela cheia'}><Icone n={modo === 'cheia' ? 'reduzir' : 'ampliar'} cor="#fff" /></button>
        <button className="pdf-ic" onClick={fecharPdf} aria-label="Fechar o PDF"><Icone n="fechar" cor="#fff" /></button></header>
      {erro && <div className="faixa ruim" style={{ margin: 12 }}>{erro}{blob && <button className="lnk" onClick={() => salvarPdf(blob, x.nomeArquivo)}>Baixar</button>}</div>}
      <div className="pdf-rola" ref={rola} onScroll={aoRolar}>{doc && Array.from({ length: doc.numPages }, (_, i) => <Pagina key={i} doc={doc} n={i + 1} largura={Math.round(base * zoom)} prop={prop} />)}</div>
      {doc && <div className="pdf-zoom"><button onClick={() => mudarZoom(zoom - 0.5)} disabled={zoom <= 1} aria-label="Diminuir">−</button><span>{Math.round(zoom * 100)}%</span><button onClick={() => mudarZoom(zoom + 0.5)} disabled={zoom >= 4} aria-label="Aumentar">+</button></div>}
    </div>
  </>);
}
