// Fala livre: separa o que foi falado pelos nomes dos itens. Mesma regra de lib/dominio/fala_ambiente.dart
// (os dois mudam juntos). Só recorta: nada é inventado; o que não tem item volta como sobra.
export interface Separado { porItem: Record<number, string>; sobra: string; novos: string[] }

const semAcento = (t: string) => [...t].map((c) => { const m = c.toLowerCase(); const b = m.normalize('NFD')[0]; return b.length === c.length ? b : c; }).join('');
const escapar = (p: string) => p.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** Estrutura do Tiago (02/01/2027): peça pequena fica no texto do item a que pertence. */
const PARTES: Record<string, [string, string[]]> = {
  'teto': ['Teto', ['plafon', 'lustre', 'luminaria', 'lampada', 'plafonier', 'spot', 'pendente', 'ventilador', 'claraboia', 'forro', 'sanca', 'moldura']],
  'parede': ['Paredes', ['registro', 'tomada', 'interruptor', 'quadro de luz', 'quadro de disjuntor', 'arandela', 'quadro de energia', 'interfone', 'campainha', 'azulejo', 'revestimento', 'suporte']],
  'porta': ['Porta', ['trinco', 'olho magico', 'chave', 'fechadura', 'macaneta', 'batente', 'dobradica', 'guarnicao']],
  'janela': ['Janela', ['persiana', 'cortina', 'trinco', 'vidro', 'trilho', 'veneziana', 'tela', 'varao']],
  'piso': ['Piso', ['ralo', 'soleira', 'rodape']],
};
/** Móveis, louças e aparelhos têm item próprio: se o ambiente não tiver, é criado como subitem de Paredes ou Piso, como a equipe já monta. */
const PROPRIOS: [string, string[], string][] = [
  ['Armário planejado', ['armario planejado', 'movel planejado', 'planejado'], 'parede'],
  ['Armário embutido', ['armario embutido'], 'parede'],
  ['Armário aéreo', ['armario aereo'], 'parede'],
  ['Armário inferior', ['armario inferior'], 'parede'],
  ['Armário', ['armario'], 'parede'],
  ['Guarda-roupa', ['guarda-roupa', 'guarda roupa'], 'parede'],
  ['Pia e gabinete', ['pia gabinete', 'pia', 'gabinete'], 'parede'],
  ['Tanque', ['tanque'], 'parede'],
  ['Chuveiro', ['chuveiro'], 'parede'],
  ['Ducha higiênica', ['ducha higienica', 'ducha'], 'parede'],
  ['Painel de TV', ['painel de tv', 'painel tv'], 'parede'],
  ['Ar-condicionado', ['ar condicionado', 'ar-condicionado'], 'parede'],
  ['Coifa', ['coifa', 'exaustor', 'depurador'], 'parede'],
  ['Cooktop', ['cooktop'], 'parede'],
  ['Forno', ['forno'], 'parede'],
  ['Fogão', ['fogao', 'fogoes'], 'parede'],
  ['Micro-ondas', ['micro-ondas', 'microondas'], 'parede'],
  ['Bancada', ['bancada'], 'parede'],
  ['Churrasqueira', ['churrasqueira'], 'parede'],
  ['Espelheira', ['espelheira'], 'parede'],
  ['Espelho', ['espelho'], 'parede'],
  ['Aquecedor', ['aquecedor'], 'parede'],
  ['Cabeceira', ['cabeceira'], 'parede'],
  ['Vaso sanitário', ['vaso sanitario', 'bacia sanitaria', 'vaso', 'privada'], 'piso'],
  ['Bidê', ['bide'], 'piso'],
  ['Box', ['box'], 'piso'],
  ['Banheira', ['banheira'], 'piso'],
  ['Mesa', ['mesa'], 'piso'],
  ['Cadeira', ['cadeira'], 'piso'],
  ['Cama', ['cama'], 'piso'],
  ['Sofá', ['sofa'], 'piso'],
  ['Geladeira', ['geladeira', 'refrigerador'], 'piso'],
  ['Máquina de lavar', ['maquina de lavar', 'lavadora'], 'piso'],
  ['Gaveteiro', ['gaveteiro'], 'piso'],
];
const palavra = (nome: string) => new RegExp(`(?<![a-z0-9])${nome.split(/\s+/).filter(Boolean).map((p) => `${escapar(p)}(?:es|s)?`).join('\\s+')}(?![a-z0-9])`, 'g');
const tem = (nome: string, termo: string) => palavra(termo).test(semAcento(nome));
const categoria = (nome: string) => Object.keys(PARTES).find((c) => new RegExp(`^${c}s?(?![a-z0-9])`).test(semAcento(nome)));
const comecaFrase = (antes: string) => /(?:^|[.,;!?]|(?:^|\s)e)\s*$/.test(antes);

/** "tomada da parede": a parede ali é parte da frase da tomada. "Na parede, …" no começo de uma frase começa. */
function dentroDeOutro(antes: string, depois = '') {
  if (/(?:^|\s)(?:de|da|do|das|dos|com)(?:\s+(?:o|a|os|as|um|uma|\d+|dois|duas|tres|quatro|cinco|seis|sete|oito|nove|dez))?\s+$/.test(antes)) return true;
  const em = /(?:^|\s)(?:na|no|nas|nos)\s+$/.exec(antes);
  // Ditado sem pontuação: "na janela a persiana…" abre a frase da janela.
  return !!em && !comecaFrase(antes.slice(0, em.index)) && !/^\s+(?:a|o|as|os|um|uma)\s/.test(depois);
}
const comArtigo = (plano: string, ini: number) => /(?<![a-z0-9])(?:e\s+)?(?:(?:tem|a|o|as|os|um|uma|na|no|nas|nos|\d+|dois|duas|tres|quatro|cinco|seis|sete|oito|nove|dez|onze|doze)\s+)+$/.exec(plano.slice(0, ini))?.index ?? ini;
function frase(t: string) {
  let s = t.trim().replace(/^(?:[.,;]\s*|e\s+)+/i, '').replace(/[\s,;]+(?:e)?$/, '').trim();
  if (!s) return '';
  s = s[0].toUpperCase() + s.slice(1);
  return /[.!?]$/.test(s) ? s : `${s}.`;
}

export function distribuirFala(fala: string, itens: string[]): Separado {
  const plano = semAcento(fala);
  const nomes = [...itens];
  const achados: { ini: number; fim: number; item: number }[] = [];
  const indiceDe = (nome: string) => { const i = nomes.indexOf(nome); return i >= 0 ? i : nomes.push(nome) - 1; };
  const ocupado = (ini: number, fim: number) => achados.some((a) => ini < a.fim && fim > a.ini) || dentroDeOutro(plano.slice(0, ini), plano.slice(fim));
  const procurar = (termo: string, item: () => number) => {
    for (const m of plano.matchAll(palavra(termo))) {
      const ini = m.index!, fim = ini + m[0].length;
      if (!ocupado(ini, fim)) achados.push({ ini: comArtigo(plano, ini), fim, item: item() });
    }
  };
  // Nome mais comprido primeiro: "porta de entrada" ganha de "porta".
  for (const i of itens.map((_, i) => i).sort((a, b) => itens[b].length - itens[a].length)) if (itens[i].trim()) procurar(semAcento(itens[i]), () => i);
  for (const [nome, termos] of PROPRIOS) {
    // "Gabinete" ou "Armários" que já existem no ambiente recebem o texto.
    const ja = itens.findIndex((x) => termos.some((t) => tem(x, t)));
    for (const t of termos) procurar(t, () => (ja >= 0 ? ja : indiceDe(nome)));
  }
  // Peças, na ordem em que foram faladas.
  const pecas = [...new Set(Object.values(PARTES).flatMap(([, l]) => l))].flatMap((t) => {
    const donos = Object.keys(PARTES).filter((c) => PARTES[c][1].includes(t));
    return [...plano.matchAll(palavra(t))].map((m) => ({ ini: m.index!, fim: m.index! + m[0].length, donos }));
  }).sort((a, b) => a.ini - b.ini);
  for (const p of pecas) {
    if (ocupado(p.ini, p.fim)) continue;
    const ini = comArtigo(plano, p.ini);
    const antes = achados.filter((a) => a.ini <= ini).sort((a, b) => b.ini - a.ini)[0];
    if (antes) {
      const cat = categoria(nomes[antes.item]);
      if (cat && p.donos.includes(cat)) continue;
      // Dentro da frase de um móvel ou aparelho, a peça é dele ("o armário tem a dobradiça solta").
      if (!cat && !comecaFrase(plano.slice(0, ini))) continue;
    }
    const ja = nomes.findIndex((n) => categoria(n) === p.donos[0]);
    achados.push({ ini, fim: p.fim, item: ja >= 0 ? ja : indiceDe(PARTES[p.donos[0]][0]) });
  }
  achados.sort((a, b) => a.ini - b.ini);
  const porItem: Record<number, string> = {}; const novos: string[] = []; const novoIndice = new Map<number, number>();
  achados.forEach((a, n) => {
    const t = frase(fala.slice(a.ini, achados[n + 1]?.ini ?? fala.length));
    let k = a.item;
    if (k >= itens.length) {
      if (!novoIndice.has(k)) novoIndice.set(k, itens.length + novos.push(nomes[k]) - 1);
      k = novoIndice.get(a.item)!;
    }
    porItem[k] = porItem[k] ? `${porItem[k]} ${t}` : t;
  });
  return { porItem, sobra: frase(fala.slice(0, achados[0]?.ini ?? fala.length)), novos };
}

/** Item criado pela fala: em qual item de `nomes` ele entra como subitem (-1 = item solto). */
export function paiDoNovo(nome: string, nomes: string[]): number {
  const pai = (PROPRIOS.find((p) => p[0] === nome) ?? PROPRIOS.find((p) => p[1].some((t) => tem(nome, t))))?.[2];
  return pai ? nomes.findIndex((n) => categoria(n) === pai) : -1;
}
