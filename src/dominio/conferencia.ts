// Porte de app/lib/dominio/conferencia.dart: fotos do item × texto.
export const cantosPorItem = 4;
export const marcacaoCanto = (n: number) => `Canto ${n}`;
export const ehCanto = (m?: string | null) => !!m && m.startsWith('Canto ');
const PD = 'Defeito: ';
export const ehDefeito = (m: string) => m.startsWith(PD);
export const nomeCitado = (c: string) => (ehDefeito(c) ? c.slice(PD.length).trim() : c);

const COMP: Record<string, string> = {
  'Tomada': 'tomadas?', 'Interruptor': 'interruptor(es)?', 'Luminária/lâmpada': '(lumin[aá]rias?|l[aâ]mpadas?|spots?|plafons?|pendentes?|arandelas?)',
  'Ventilador': 'ventiladore?s?', 'Ar-condicionado': 'ar[- ]condicionados?', 'Torneira': 'torneiras?', 'Registro': 'registros?', 'Ralo': 'ralos?',
  'Rodapé': 'rodap[eé]s?', 'Maçaneta/fechadura': '(ma[cç]anetas?|fechaduras?|trincos?)', 'Vidro': 'vidros?',
  'Quadro de disjuntores': '(disjuntor(es)?|quadro de luz|quadro el[eé]trico)', 'Chuveiro': 'chuveiros?', 'Descarga': '(descargas?|v[aá]lvulas? de descarga)',
};
const DEF: Record<string, string> = {
  'mancha': 'manchas?|manchad[oa]s?', 'furo': 'furos?|furad[oa]s?|buracos?', 'trinca': 'trincas?|trincad[oa]s?|rachaduras?|rachad[oa]s?|fissuras?',
  'descascado': 'descascad[oa]s?|descascando|bolhas?', 'umidade': 'umidade|infiltra[cç](ão|ões)|mofo|bolor',
  'quebrado': 'quebrad[oa]s?|danificad[oa]s?|lascad[oa]s?', 'risco': 'riscos?|riscad[oa]s?|arranh(ão|ões|ad[oa]s?)',
  'sujeira': 'sujeiras?|suj[oa]s?|encardid[oa]s?', 'vazamento': 'vazamentos?|vazando|goteira', 'desgaste': 'desgastes?|desgastad[oa]s?',
  'não funciona': 'não funciona|não acende|não aquece|queimad[oa]s?',
};
export const marcacoesDeComponente = Object.keys(COMP);
export const marcacoesDeDefeito = Object.keys(DEF).map((d) => PD + d);
const re = (p: string, g = '') => new RegExp(`(?<![a-zà-ú])(${p})(?![a-zà-ú])`, `u${g}`);
const LIGA = new Set(['nem', 'ou', 'e', 'nenhum', 'nenhuma', 'nenhuns', 'nenhumas', 'qualquer']);
const TODOS_DEF = new RegExp(`^(${Object.values(DEF).join('|')})$`, 'iu');
function negadoEm(t: string, pos: number) {
  const ps = t.slice(0, pos).match(/[a-zà-ú]+|[,;.]/gu) ?? [];
  for (let i = ps.length - 1; i >= 0; i--) { const w = ps[i]; if (w === 'sem') return true; if (LIGA.has(w) || TODOS_DEF.test(w)) continue; return false; }
  return false;
}
const negado = (t: string, p: string) => [...t.matchAll(re(p, 'g'))].every((m) => negadoEm(t, m.index ?? 0));
export function citadosNoTexto(texto: string): string[] {
  const t = texto.toLowerCase(); const out: string[] = [];
  for (const [k, p] of Object.entries(COMP)) if (re(p).test(t)) out.push(k);
  for (const [k, p] of Object.entries(DEF)) if (re(p).test(t) && !negado(t, p)) out.push(PD + k);
  return out;
}
export const defeitosNoTexto = (t: string) => citadosNoTexto(t).filter(ehDefeito).map((c) => c.slice(PD.length));
export function trechoDoDefeito(texto: string, defeito: string) {
  const p = DEF[defeito]; if (!p) return defeito;
  const m = re(p, 'i').exec(texto); if (!m) return defeito;
  const antes = texto.slice(0, m.index); const k = Math.max(antes.lastIndexOf(','), antes.lastIndexOf(';'), antes.lastIndexOf('.'));
  const resto = texto.slice(m.index + m[0].length); const f = resto.search(/[,;.]/);
  const t = texto.slice(k < 0 ? 0 : k + 1, f < 0 ? texto.length : m.index + m[0].length + f).trim();
  return t || defeito;
}
export interface Conferencia { faltamFotos: string[]; faltaNoTexto: string[]; cantosFeitos: number; exigeCantos: boolean; totalFotos: number }
export function conferir(texto: string, marcacoes: (string | null)[], exigeCantos: boolean): Conferencia {
  const cit = citadosNoTexto(texto);
  const marc = new Set(marcacoes.filter((m): m is string => !!m && !ehCanto(m)));
  const cantos = new Set(marcacoes.filter(ehCanto)).size;
  return { faltamFotos: cit.filter((c) => !marc.has(c)), faltaNoTexto: [...marc].filter((m) => !cit.includes(m)),
    cantosFeitos: Math.min(cantos, cantosPorItem), exigeCantos, totalFotos: marcacoes.length };
}
export const bate = (c: Conferencia) => !c.faltamFotos.length && !c.faltaNoTexto.length;
export function proximoCanto(c: Conferencia, marcacoes: (string | null)[]) {
  if (!c.exigeCantos) return null; const f = new Set(marcacoes.filter(ehCanto));
  for (let n = 1; n <= cantosPorItem; n++) if (!f.has(marcacaoCanto(n))) return n; return null;
}
export function proximaMarcacao(c: Conferencia, marcacoes: (string | null)[]) {
  const k = proximoCanto(c, marcacoes); if (k != null) return marcacaoCanto(k);
  return c.faltamFotos[0] ?? null;
}
