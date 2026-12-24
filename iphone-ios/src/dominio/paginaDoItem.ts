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
