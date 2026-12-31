// Fala livre: separa o que foi falado pelos nomes dos itens. Mesma regra de lib/dominio/fala_ambiente.dart
// (os dois mudam juntos). Só recorta: nada é inventado; o que não tem item volta como sobra.
export interface Separado { porItem: Record<number, string>; sobra: string }

const semAcento = (t: string) => [...t].map((c) => { const m = c.toLowerCase(); const b = m.normalize('NFD')[0]; return b.length === c.length ? b : c; }).join('');
const escapar = (p: string) => p.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** "tomada da parede": a parede ali é parte da frase da tomada. "Na parede, …" no começo de uma frase começa. */
function dentroDeOutro(antes: string) {
  if (/(?:^|\s)(?:de|da|do|das|dos|com)\s+$/.test(antes)) return true;
  const em = /(?:^|\s)(?:na|no|nas|nos)\s+$/.exec(antes);
  return !!em && !/(?:^|[.,;!?]|(?:^|\s)e)\s*$/.test(antes.slice(0, em.index));
}
const comArtigo = (plano: string, ini: number) => /(?<![a-z0-9])(?:e\s+)?(?:a|o|as|os|na|no|nas|nos)\s+$/.exec(plano.slice(0, ini))?.index ?? ini;
function frase(t: string) {
  let s = t.trim().replace(/^(?:[.,;]\s*|e\s+)+/i, '').replace(/[\s,;]+(?:e)?$/, '').trim();
  if (!s) return '';
  s = s[0].toUpperCase() + s.slice(1);
  return /[.!?]$/.test(s) ? s : `${s}.`;
}

export function distribuirFala(fala: string, itens: string[]): Separado {
  const plano = semAcento(fala);
  const achados: { ini: number; fim: number; item: number }[] = [];
  // Nome mais comprido primeiro: "porta de entrada" ganha de "porta".
  for (const i of itens.map((_, i) => i).sort((a, b) => itens[b].length - itens[a].length)) {
    const palavras = semAcento(itens[i]).split(/\s+/).filter(Boolean);
    if (!palavras.length) continue;
    const re = new RegExp(`(?<![a-z0-9])${palavras.map((p) => `${escapar(p)}(?:es|s)?`).join('\\s+')}(?![a-z0-9])`, 'g');
    for (const m of plano.matchAll(re)) {
      const ini = m.index!, fim = ini + m[0].length;
      if (achados.some((a) => ini < a.fim && fim > a.ini) || dentroDeOutro(plano.slice(0, ini))) continue;
      achados.push({ ini: comArtigo(plano, ini), fim, item: i });
    }
  }
  achados.sort((a, b) => a.ini - b.ini);
  const porItem: Record<number, string> = {};
  achados.forEach((a, n) => {
    const t = frase(fala.slice(a.ini, achados[n + 1]?.ini ?? fala.length));
    porItem[a.item] = porItem[a.item] ? `${porItem[a.item]} ${t}` : t;
  });
  return { porItem, sobra: frase(fala.slice(0, achados[0]?.ini ?? fala.length)) };
}
