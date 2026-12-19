// Qualidade da foto na hora do disparo. Porte de app/lib/dominio: foto_preta.dart, tremida.dart, repetidas.dart
// (mesmos limites). Mede na miniatura, como o Android.
export const mensagemFotoPreta = 'Foto saiu preta: a câmera estava tapada ou no escuro. Tire de novo.';
/** Foto vazia (caso Rua dos Jatobás, 07/12/2026): imagem lisa, sem nada. Mesmo limite do Android (nitidezMaximaFotoVazia). */
export const nitidezMaximaFotoVazia = 0.5;
export const mensagemFotoVazia = 'A foto saiu vazia, sem imagem. Tire de novo.';
// Texto de preenchimento (mesma regra do Android, dominio/trava_conclusao.dart).
const PREENCHIMENTOS = ['sistema', 'teste', 'testes', 'testando', 'texto', 'descricao', 'descrição', 'nada', 'item'];
const soLetras = (t: string) => t.trim().toLowerCase().replace(/[^a-zà-ÿ]/g, '');
/** A descrição é só uma palavra de preenchimento ("Sistema.")? Para avisar na hora, no item. */
export const palavraDePreenchimento = (t: string) => PREENCHIMENTOS.includes(soLetras(t));
/** Texto que não descreve nada ("Sistema.", menos de 5 letras). Vazio não entra aqui. Trava a conclusão. */
export const textoDePreenchimento = (t: string) => { if (!t.trim()) return false; const l = soLetras(t); return l.length < 5 || PREENCHIMENTOS.includes(l); };
export const mensagemFotoTremida = 'Foto tremida: tire de novo com o celular parado.';
const nitidezMinima = 25, nitidezCritica = 8, giroForte = 0.5, giroModerado = 0.25, aceleracaoForte = 2.0;
export const limiteRepetida = 6; const janelaRepetidaMs = 2000; // TRAVA (19/12/2026): só é repetida a foto a MENOS de 2 s da outra; com 2 s ou mais não se agrupa nem se esconde

export interface Medida { preta: boolean; nitidez: number; hash: string }
export async function medir(mini: Blob): Promise<Medida> {
  const img = await createImageBitmap(mini);
  const c = new OffscreenCanvas(img.width, img.height); const ctx = c.getContext('2d', { willReadFrequently: true })!;
  ctx.drawImage(img, 0, 0);
  const d = ctx.getImageData(0, 0, c.width, c.height).data; const n = c.width * c.height;
  const cinza = new Uint8Array(n); const hist = new Uint32Array(256); let soma = 0;
  for (let i = 0; i < n; i++) { const y = Math.min(255, Math.max(0, Math.round(0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2]))); cinza[i] = y; hist[y]++; soma += y; }
  let acc = 0, p95 = 255; for (let v = 0; v < 256; v++) { acc += hist[v]; if (acc >= n * 0.95) { p95 = v; break; } }
  const preta = soma / n < 12 && p95 < 30;
  // nitidez: variância do laplaciano
  let s = 0, s2 = 0, k = 0; const w = c.width, h = c.height;
  for (let y = 1; y < h - 1; y++) for (let x = 1; x < w - 1; x++) { const i = y * w + x; const l = 4 * cinza[i] - cinza[i - 1] - cinza[i + 1] - cinza[i - w] - cinza[i + w]; s += l; s2 += l * l; k++; }
  const nitidez = k ? s2 / k - (s / k) * (s / k) : 0;
  // dHash 9x8 (média por bloco)
  const p = new OffscreenCanvas(9, 8); const pc = p.getContext('2d', { willReadFrequently: true })!; pc.imageSmoothingEnabled = true; pc.imageSmoothingQuality = 'high';
  pc.drawImage(img, 0, 0, 9, 8); const pd = pc.getImageData(0, 0, 9, 8).data;
  const g = (i: number) => 0.299 * pd[i * 4] + 0.587 * pd[i * 4 + 1] + 0.114 * pd[i * 4 + 2];
  let bits = ''; for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) bits += g(y * 9 + x) > g(y * 9 + x + 1) ? '1' : '0';
  return { preta, nitidez, hash: BigInt(`0b${bits}`).toString(16).padStart(16, '0') };
}
export function distancia(a: string, b: string) { let v = BigInt(`0x${a}`) ^ BigInt(`0x${b}`); let n = 0; while (v) { v &= v - 1n; n++; } return n; }
export interface Assinatura { id: string; hash?: string | null; nitidez?: number | null; capturada_em: string; marcacao?: string | null }
/** Teto de fotos escondidas por repetidas (Tiago, 18/12/2026): no máximo metade das fotos do item (10 → 5, 30 → 15). Igual a repetidas.dart. */
export const fracaoMaximaEscondidas = 0.5;
export const maximoEscondidas = (totalFotos: number) => Math.floor(totalFotos * fracaoMaximaEscondidas);
/** Foto de defeito (marcação "Defeito: …") nunca é agrupada nem escondida. */
export const ehFotoDeDefeito = (marcacao?: string | null) => (marcacao ?? '').trim().toLowerCase().startsWith('defeito');
/** A foto existente mais parecida com a nova (mesmo ângulo, a menos de 2 s), ou nulo. */
export function repetidaDe<T extends Assinatura>(nova: Assinatura, existentes: T[]): T | null {
  if (!nova.hash) return null; let melhor: T | null = null; let menor = limiteRepetida + 1;
  for (const e of existentes) {
    if (e.id === nova.id || !e.hash) continue;
    if (Math.abs(Date.parse(nova.capturada_em) - Date.parse(e.capturada_em)) >= janelaRepetidaMs) continue;
    const d = distancia(nova.hash, e.hash); if (d < menor) { menor = d; melhor = e; }
  }
  return melhor;
}
/** Grupos de fotos repetidas do item (cada grupo com 2 ou mais). */
export function gruposRepetidas<T extends Assinatura>(fotos: T[]): T[][] {
  const grupos: T[][] = []; const visto = new Set<string>();
  // Teto: junto, os grupos escondem no máximo metade das fotos do item; defeito nunca entra em grupo.
  let sobra = maximoEscondidas(fotos.length);
  for (const f of fotos) {
    if (visto.has(f.id) || !f.hash || ehFotoDeDefeito(f.marcacao)) continue;
    let g = [f, ...fotos.filter((e) => e.id !== f.id && !visto.has(e.id) && e.hash && !ehFotoDeDefeito(e.marcacao) && Math.abs(Date.parse(f.capturada_em) - Date.parse(e.capturada_em)) < janelaRepetidaMs && distancia(f.hash!, e.hash) <= limiteRepetida)];
    if (g.length < 2 || sobra < 1) continue;
    // Grupo maior que a sobra: escondem-se só as mais fracas; as melhores ficam fora do grupo, visíveis.
    if (g.length - 1 > sobra) { const melhor = representante(g); const fracas = g.filter((x) => x.id !== melhor.id).sort((a, b) => (a.nitidez ?? 0) - (b.nitidez ?? 0)).slice(0, sobra); g = [melhor, ...fracas]; }
    g.forEach((x) => visto.add(x.id)); grupos.push(g); sobra -= g.length - 1;
  }
  return grupos;
}
export const representante = <T extends Assinatura>(g: T[]) => g.reduce((a, b) => {
  const na = a.nitidez ?? 0, nb = b.nitidez ?? 0;
  if (nb > na * 1.05) return b; if (na > nb * 1.05) return a; return Date.parse(a.capturada_em) > Date.parse(b.capturada_em) ? b : a;
});

// ---------- movimento do celular (giroscópio) ----------
const leituras: { t: number; giro: number; acel: number }[] = [];
let ouvindo = false;
let grav: { x: number; y: number; t: number } | null = null;
const IOS = typeof navigator !== 'undefined' && /iPhone|iPad|iPod/.test(navigator.userAgent);
/** Como o celular estava na hora da foto: 0 = em pé; -90 = deitado com o topo para a esquerda; 90 = topo para a direita; 180 = de ponta-cabeça.
 *  É quanto a foto precisa girar (sentido horário) para ficar em pé. Nulo = sem sensor. */
export function giroDaFoto(): 0 | 90 | -90 | 180 | null {
  if (!grav || Date.now() - grav.t > 1500) return null;
  // o iPhone informa a gravidade com o sinal trocado em relação ao padrão
  const x = IOS ? -grav.x : grav.x, y = IOS ? -grav.y : grav.y;
  if (Math.abs(x) < 5.5 && Math.abs(y) < 5.5) return null; // celular apontado para o teto ou o piso: não dá para saber
  if (Math.abs(x) > Math.abs(y)) return x > 0 ? -90 : 90;
  return y > 0 ? 0 : 180;
}
function aoMover(e: DeviceMotionEvent) {
  const g = e.accelerationIncludingGravity; if (g && g.x != null && g.y != null) grav = { x: g.x, y: g.y, t: Date.now() };
  const r = e.rotationRate; const a = e.acceleration; const rad = Math.PI / 180;
  leituras.push({ t: Date.now(), giro: r ? Math.hypot((r.alpha ?? 0) * rad, (r.beta ?? 0) * rad, (r.gamma ?? 0) * rad) : NaN, acel: a ? Math.hypot(a.x ?? 0, a.y ?? 0, a.z ?? 0) : NaN });
  while (leituras.length && leituras[0].t < Date.now() - 3000) leituras.shift();
}
/** Liga os sensores (no iPhone precisa de um toque do usuário para pedir a permissão). */
export async function ligarSensores() {
  if (ouvindo || typeof DeviceMotionEvent === 'undefined') return ouvindo;
  try {
    const pedir = (DeviceMotionEvent as unknown as { requestPermission?: () => Promise<string> }).requestPermission;
    if (pedir && (await pedir()) !== 'granted') return false;
    window.addEventListener('devicemotion', aoMover); ouvindo = true;
  } catch { /* sem sensor */ }
  return ouvindo;
}
function movimentoNoDisparo(disparo: number): { giro: number | null; acel: number | null } | null {
  const j = leituras.filter((l) => l.t >= disparo - 100 && l.t <= disparo + 200);
  if (!j.length) return null;
  const media = (xs: number[]) => { const v = xs.filter((x) => !Number.isNaN(x)); return v.length ? v.reduce((a, b) => a + b, 0) / v.length : null; };
  const giro = media(j.map((l) => l.giro)), acel = media(j.map((l) => l.acel));
  return giro == null && acel == null ? null : { giro, acel };
}
export type Decisao = 'aceitar' | 'avisar' | 'refazer' | 'perguntar';
export function decidirTremida(nitidez: number, disparo: number, recusadasSeguidas: number): Decisao {
  if (!(nitidez > 0 && nitidez < nitidezMinima)) return 'aceitar';
  const m = movimentoNoDisparo(disparo); if (!m) return 'avisar';
  const forte = (m.giro ?? 0) >= giroForte || (m.acel ?? 0) >= aceleracaoForte; const mexeu = forte || (m.giro ?? 0) >= giroModerado;
  if (forte || (mexeu && nitidez < nitidezCritica)) return recusadasSeguidas >= 1 ? 'perguntar' : 'refazer';
  return mexeu ? 'avisar' : 'aceitar';
}
