// Leitor de PDF (pdf.js, versão compatível com iPhone antigo). Carregado só quando precisa.
import * as pdfjs from 'pdfjs-dist/legacy/build/pdf.mjs';
import trabalhador from 'pdfjs-dist/legacy/build/pdf.worker.min.mjs?url';
import { acharPagina } from './dominio/paginaDoItem';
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
export async function textos(doc: Documento): Promise<string[]> {
  const l: string[] = [];
  for (let n = 1; n <= doc.numPages; n++) { const t = await (await doc.getPage(n)).getTextContent(); l.push(t.items.map((i) => ('str' in i ? i.str : '')).join(' ')); }
  return l;
}
export { acharPagina };
