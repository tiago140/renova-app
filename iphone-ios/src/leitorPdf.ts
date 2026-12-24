// Leitor de PDF (pdf.js, versão compatível com iPhone antigo). Carregado só quando precisa.
import * as pdfjs from 'pdfjs-dist/legacy/build/pdf.mjs';
import trabalhador from 'pdfjs-dist/legacy/build/pdf.worker.min.mjs?url';
import { acharPagina, acharPonto, type Linha } from './dominio/paginaDoItem';
pdfjs.GlobalWorkerOptions.workerSrc = trabalhador;
void fetch(trabalhador).catch(() => {});   // deixa o arquivo guardado para abrir sem internet
export type Documento = pdfjs.PDFDocumentProxy;
export const abrirDocumento = async (b: Blob): Promise<Documento> => pdfjs.getDocument({ data: new Uint8Array(await b.arrayBuffer()), isEvalSupported: false, useSystemFonts: true }).promise;
export async function desenharPagina(doc: Documento, n: number, canvas: HTMLCanvasElement, largura: number): Promise<void> {
  const pg = await doc.getPage(n); const base = pg.getViewport({ scale: 1 });
  // o iPhone limita o tamanho da imagem: no máximo ~16 milhões de pontos por página
  const esc = Math.min((largura * Math.min(window.devicePixelRatio || 1, 2)) / base.width, Math.sqrt(16e6 / (base.width * base.height)));
  const vp = pg.getViewport({ scale: esc }); canvas.width = Math.floor(vp.width); canvas.height = Math.floor(vp.height);
  await pg.render({ canvasContext: canvas.getContext('2d')!, viewport: vp }).promise; pg.cleanup();
}
/** Linhas do PDF, de cima para baixo, com a altura de cada uma na página. */
export async function linhasDoPdf(doc: Documento): Promise<Linha[]> {
  const todas: Linha[] = [];
  for (let n = 1; n <= doc.numPages; n++) {
    const pg = await doc.getPage(n); const vp = pg.getViewport({ scale: 1 }); const t = await pg.getTextContent();
    const l: { y: number; ps: [number, string][] }[] = [];
    for (const i of t.items) {
      if (!('str' in i) || !i.str.trim()) continue;
      const [x, y] = vp.convertToViewportPoint(i.transform[4], i.transform[5] + (i.height || 0)); const perto = l.find((q) => Math.abs(q.y - y) < 4);
      if (perto) perto.ps.push([x, i.str]); else l.push({ y, ps: [[x, i.str]] });
    }
    for (const q of l.sort((a, b) => a.y - b.y)) todas.push({ p: n, y: Math.max(0, Math.min(1, q.y / vp.height)), t: q.ps.sort((a, b) => a[0] - b[0]).map((z) => z[1].trim()).join(' ').replace(/^[•●▪◦\uf0b7]\s*/, '• ') });
  }
  return todas;
}
/** Texto de cada página, para quando o ambiente não tem um título próprio. */
export const textosDasPaginas = (doc: Documento, l: Linha[]) => Array.from({ length: doc.numPages }, (_, k) => l.filter((x) => x.p === k + 1).map((x) => x.t).join(' '));
export { acharPagina, acharPonto };
