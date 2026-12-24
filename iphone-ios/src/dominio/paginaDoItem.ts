// Acha no PDF da entrada a página do ambiente e do item. Mesma regra de lib/dominio/pagina_do_item.dart (Android).
const limpar = (t: string) => ` ${t.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim()} `;
/** Nome sem plural simples: "paredes" acha "parede". */
const raiz = (t: string) => limpar(t).trim().split(' ').filter((p) => !/^\d+$/.test(p) || p.length < 2).map((p) => (p.length > 4 ? p.replace(/s$/, '') : p));
const tem = (pagina: string, nome: string[]) => nome.length > 0 && nome.every((p) => pagina.includes(` ${p}`));
export interface Achado { pagina: number; exato: boolean }
/** `exato`: a página fala do ambiente e do item. Sem o item, vai para o ambiente; sem nenhum dos dois, null. */
export function acharPagina(paginas: string[], ambiente: string, item: string): Achado | null {
  const p = paginas.map(limpar); const a = raiz(ambiente); const i = raiz(item);
  const doAmb = p.map((t, k) => (tem(t, a) ? k : -1)).filter((k) => k >= 0);
  const dois = doAmb.find((k) => tem(p[k], i)); if (dois != null) return { pagina: dois + 1, exato: true };
  // o ambiente começa numa página e o item vem na seguinte
  const segue = doAmb.find((k) => p[k + 1] && tem(p[k + 1], i)); if (segue != null) return { pagina: segue + 2, exato: true };
  return doAmb.length ? { pagina: doAmb[0] + 1, exato: false } : null;
}

// ---------- Ponto exato (Tiago, 24/12/2026): a linha do item dentro do ambiente, e não só a página ----------
/** Linha do PDF: página (1…), altura na página (0 = topo, 1 = fim) e texto. */
export interface Linha { p: number; y: number; t: string }
export interface Ponto { pagina: number; y: number; exato: boolean }
const SINONIMOS: Record<string, string> = { wc: 'banheiro', bwc: 'banheiro', toalete: 'banheiro', sanitario: 'banheiro', quarto: 'dormitorio', dorm: 'dormitorio' };
const palavras = (t: string) => limpar(t).trim().split(' ').filter(Boolean).map((w) => SINONIMOS[w] ?? w);
const LIGACAO = new Set(['de', 'do', 'da', 'e', 'com', 'o', 'a']);
const chave = (t: string) => palavras(t).filter((w) => !LIGACAO.has(w)).map((w) => (/^\d+$/.test(w) ? String(Number(w)) : w.length > 6 ? w.replace(/(es|s)$/, '') : w.length > 4 ? w.replace(/s$/, '') : w));
const contem = (l: string[], n: string[]) => n.length > 0 && n.every((x) => (/^\d+$/.test(x) ? l.includes(x) : l.some((w) => w.startsWith(x))));
/** Título de ambiente: linha curta, sem ponto final. A numeração da frente ("3.", "3 -") não conta. */
const semNumero = (t: string) => t.replace(/^\s*\d+(\.\d+)*\s*[.)\-–:]?\s+(?=\D)/, '').trim();
const pareceTitulo = (t: string) => { const x = semNumero(t); return x.length >= 2 && x.length <= 48 && !/^[•\-–*·]/.test(x) && !/[.;,]$/.test(x) && x.split(/\s+/).length <= 6; };
/** Palavras que abrem um ambiente: é onde termina a procura do item. */
const AMBIENTE = /^(sala|cozinha|banheiro|lavabo|dormitorio|suite|sacada|varanda|terraco|hall|corredor|circulacao|lavanderia|area|garagem|quintal|jardim|fachada|closet|escritorio|escada|escadaria|despensa|copa|edicula|deposito|churrasqueira|piscina|loja|recepcao|mezanino|chave|medidor|frente|fundo)/;
export function acharPonto(linhas: Linha[], ambiente: string, item: string): Ponto | null {
  const a = chave(ambiente); const i = chave(item); if (!a.length) return null;
  const titulos = linhas.map((l, k) => ({ k, c: pareceTitulo(l.t) ? chave(semNumero(l.t)) : [] })).filter((x) => contem(x.c, a));
  if (!titulos.length) return null;
  const sobra = Math.min(...titulos.map((x) => x.c.length)); const melhores = titulos.filter((x) => x.c.length === sobra);
  let so: Ponto | null = null;
  for (const { k } of melhores) {
    so ??= { pagina: linhas[k].p, y: linhas[k].y, exato: false };
    if (!i.length) return so;
    let depois: Linha | null = null;
    for (let j = k + 1; j < linhas.length && linhas[j].p <= linhas[k].p + 3; j++) {
      const l = linhas[j]; const c = chave(semNumero(l.t).replace(/^\S(?=\s)/, '')); if (pareceTitulo(l.t) && AMBIENTE.test(c[0] ?? '') && !contem(c, i)) break; // começou outro ambiente
      if (contem(c.slice(0, i.length + 1), i)) return { pagina: l.p, y: l.y, exato: true }; // a linha começa pelo item
      if (!depois && contem(c, i)) depois = l;
    }
    if (depois) return { pagina: depois.p, y: depois.y, exato: true };
  }
  return so;
}
