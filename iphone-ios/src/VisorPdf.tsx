// Leitor do PDF da vistoria inicial dentro do app: abre direto, funciona sem internet e vai à página do ambiente e do item.
import { useCallback, useEffect, useRef, useState } from 'react';
import { Icone } from './Icone';
import { pegarPdf, salvarPdf } from './pdfEntrada';
import type { Documento } from './leitorPdf';

function Pagina({ doc, n, largura, prop }: { doc: Documento; n: number; largura: number; prop: number }) {
  const caixa = useRef<HTMLDivElement>(null); const [perto, setPerto] = useState(false);
  useEffect(() => { const o = new IntersectionObserver(([e]) => setPerto(e.isIntersecting), { root: caixa.current?.closest('.pdf-rola'), rootMargin: '900px 0px' }); if (caixa.current) o.observe(caixa.current); return () => o.disconnect(); }, []);
  const cv = useRef<HTMLCanvasElement>(null);
  // fora da vista a página é solta: PDF grande não pesa na memória do celular
  useEffect(() => { if (!perto || !cv.current) return; const c = cv.current; let vivo = true; import('./leitorPdf').then((l) => { if (vivo) return l.desenharPagina(doc, n, c, largura); }).catch(() => {}); return () => { vivo = false; c.width = c.height = 0; }; }, [perto, doc, n, largura]);
  return <div className="pdf-pg" data-n={n} ref={caixa} style={{ width: largura, height: Math.round(largura * prop) }}>{perto ? <canvas ref={cv} /> : null}</div>;
}

export function VisorPdf({ agendaId, titulo, nomeArquivo, ambiente, item, aoFechar }: { agendaId: string; titulo: string; nomeArquivo: string; ambiente?: string; item?: string; aoFechar: () => void }) {
  const [doc, setDoc] = useState<Documento | null>(null); const [blob, setBlob] = useState<Blob | null>(null); const [erro, setErro] = useState('');
  const [prop, setProp] = useState(1.414); const [zoom, setZoom] = useState(1); const [pg, setPg] = useState(1); const [aviso, setAviso] = useState('');
  const rola = useRef<HTMLDivElement>(null); const base = Math.min(window.innerWidth, 900) - 16;
  const irPara = useCallback((n: number) => { rola.current?.querySelector(`[data-n="${n}"]`)?.scrollIntoView({ block: 'start' }); }, []);
  useEffect(() => {
    let vivo = true; let d: Documento | null = null;
    (async () => {
      const b = await pegarPdf(agendaId); if (!vivo) return;
      if (!b) return setErro(navigator.onLine ? 'O PDF não está disponível agora. Tente de novo ou avise o escritório.' : 'Sem internet para abrir o PDF. Este ainda não foi baixado para o celular.');
      setBlob(b);
      try {
        const l = await import('./leitorPdf'); d = await l.abrirDocumento(b); if (!vivo) return void d.destroy();
        const p1 = (await d.getPage(1)).getViewport({ scale: 1 }); setProp(p1.height / p1.width); setDoc(d);
        if (ambiente) {
          const t = await l.textos(d); if (!vivo) return;
          const a = l.acharPagina(t, ambiente, item ?? '');
          if (a) { irPara(a.pagina); setAviso(a.exato && item ? `${ambiente} › ${item}: página ${a.pagina}` : `${ambiente}: página ${a.pagina}`); }
          else setAviso(t.every((x) => x.trim().length < 20) ? 'Este PDF é uma imagem: procure o ambiente pelas páginas.' : `"${ambiente}" não aparece com este nome no PDF. Procure pelas páginas.`);
        }
      } catch { if (vivo) setErro('Não foi possível mostrar este PDF aqui. Use Baixar para abrir em outro aplicativo.'); }
    })();
    return () => { vivo = false; void d?.destroy(); };
  }, [agendaId, ambiente, item, irPara]);
  const aoRolar = () => { const r = rola.current; if (!r) return; const meio = r.getBoundingClientRect().top + r.clientHeight / 3; for (const e of r.querySelectorAll<HTMLElement>('.pdf-pg')) { const b = e.getBoundingClientRect(); if (b.bottom > meio) { setPg(Number(e.dataset.n)); break; } } };
  const mudarZoom = (z: number) => { const n = pg; setZoom(Math.max(1, Math.min(4, z))); setTimeout(() => irPara(n), 30); };
  return (
    <div className="pdf-tela" data-sem-arrasto onClick={(e) => e.stopPropagation()}>
      <header><button className="cam-circ" onClick={aoFechar} aria-label="Fechar">✕</button>
        <div className="cam-tit"><b>{titulo}</b><span>{doc ? `página ${pg} de ${doc.numPages}` : erro ? '' : 'Abrindo o PDF…'}</span></div>
        <button className="pdf-baixar" disabled={!blob} onClick={() => blob && salvarPdf(blob, nomeArquivo)}><Icone n="baixar" t={18} />Baixar</button></header>
      {aviso && <button className="pdf-aviso" onClick={() => setAviso('')}>{aviso}</button>}
      {erro && <div className="faixa ruim" style={{ margin: 16 }}>{erro}</div>}
      <div className="pdf-rola" ref={rola} onScroll={aoRolar}>{doc && Array.from({ length: doc.numPages }, (_, i) => <Pagina key={i} doc={doc} n={i + 1} largura={Math.round(base * zoom)} prop={prop} />)}</div>
      {doc && <div className="pdf-zoom"><button onClick={() => mudarZoom(zoom - 0.5)} disabled={zoom <= 1} aria-label="Diminuir">−</button><span>{Math.round(zoom * 100)}%</span><button onClick={() => mudarZoom(zoom + 0.5)} disabled={zoom >= 4} aria-label="Aumentar">+</button></div>}
    </div>
  );
}
