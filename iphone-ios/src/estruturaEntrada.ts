// A saída segue a estrutura da entrada (Tiago, 16/12/2026): o vistoriador não inventa, não renomeia e não apaga item da
// entrada. Quando a entrada é o arquivo que o escritório sobe (ZIP + JSON + PDF), o painel guarda o índice dela
// (ambiente → item → texto e fotos) no agendamento; aqui o app monta a saída com esse índice, igualzinho, e depois
// só deixa marcar, descrever e fotografar. Ambiente novo (alteração feita na locação) pode; reparo nele, não.
// O casamento por nome é o mesmo do laudo e do painel (snapshot_para_laudo._casar_ambientes / painel zipEntrada.ts).

import type { LaudoLido } from './servidor';
import { uuid, type Ambiente, type Item, type Registro } from './banco';

export interface FotoIndice { caminho?: string; url?: string; data?: string }
export interface ItemIndice { numero: string; nome: string; texto?: string; fotos?: FotoIndice[] }
export interface AmbienteIndice { numero: number | string; nome: string; itens: ItemIndice[] }
export interface IndiceEntrada { tem?: boolean; ambientes: AmbienteIndice[] }

const PARADAS = new Set(['E', 'DE', 'DA', 'DO', 'DAS', 'DOS', 'COM', 'A', 'O', 'AS', 'OS', 'EM', 'NA', 'NO']);
// nomes que o vistoriador e o arquivo da entrada usam para a mesma coisa
const SINONIMOS: Record<string, string> = { COBERTURA: 'TETO', FORRO: 'TETO', PORTAO: 'PORTA', CALCADA: 'PISO', FACHADA: 'FRENTE', QUARTO: 'DORMITORIO' };

function normalPalavra(w: string): string {
  if (/^\d+$/.test(w)) return w.replace(/^0+/, '') || '0';
  return w.length > 3 && w.endsWith('S') ? w.slice(0, -1) : w;
}
export function fichasDoNome(s: string): Set<string> {
  return new Set(s.normalize('NFD').replace(/[̀-ͯ]/g, '').toUpperCase().replace(/[^A-Z0-9]+/g, ' ')
    .replace('GUARDA ROUPA', 'ARMARIO')
    .split(' ').filter((w) => w).map(normalPalavra).filter((w) => !PARADAS.has(w)).map((w) => SINONIMOS[w] ?? w));
}
const contem = (a: Set<string>, b: Set<string>) => [...b].every((x) => a.has(x));
const ehChaves = (nome: string) => { const f = fichasDoNome(nome); return f.size === 1 && f.has('CHAVE'); };

function casarPeloNome<T extends { nome: string }>(nome: string, cands: T[]): T | null {
  const alvo = fichasDoNome(nome);
  if (!alvo.size) return null;
  const iguais = cands.filter((c) => { const f = fichasDoNome(c.nome); return f.size === alvo.size && contem(f, alvo); });
  if (iguais.length) return iguais[0];
  const parecidos = cands.filter((c) => { const f = fichasDoNome(c.nome); return f.size > 0 && (contem(alvo, f) || contem(f, alvo)); });
  return parecidos[0] ?? null;
}

/** Um ambiente do índice para cada ambiente da saída, sem repetir: nome igual; listas alinhadas pela posição; nome
 *  parecido (se sobra um só); mesma posição quando metade dos itens tem par pelo nome. */
export function casarAmbientes(saida: { nome: string; itens: { nome: string }[] }[], zamb: AmbienteIndice[]): (AmbienteIndice | null)[] {
  const nomes = saida.map((a) => a.nome.replace(/\s+–\s+.*$/, ''));
  const pares: (AmbienteIndice | null)[] = nomes.map(() => null);
  const livres = [...zamb];
  const tomar = (i: number, z: AmbienteIndice) => { pares[i] = z; livres.splice(livres.indexOf(z), 1); };
  const zcorpo = zamb.filter((z) => !ehChaves(z.nome));
  if (nomes.length && zcorpo.length === nomes.length) {
    const semNum = (t: string) => new Set([...fichasDoNome(t)].filter((w) => !/^\d+$/.test(w)));
    const compat = (a: string, b: string) => { const fa = semNum(a), fb = semNum(b); return fa.size > 0 && fb.size > 0 && (contem(fb, fa) || contem(fa, fb)); };
    if (nomes.filter((n, i) => compat(n, zcorpo[i].nome)).length * 5 >= nomes.length * 3) {
      zcorpo.forEach((z, i) => { if (compat(nomes[i], z.nome) && livres.includes(z)) tomar(i, z); });
    }
  }
  nomes.forEach((n, i) => {
    const alvo = fichasDoNome(n);
    if (pares[i] || !alvo.size) return;
    const z = livres.find((x) => { const f = fichasDoNome(x.nome); return f.size === alvo.size && contem(f, alvo); });
    if (z) tomar(i, z);
  });
  nomes.forEach((n, i) => {
    if (pares[i]) return;
    const alvo = fichasDoNome(n);
    if (!alvo.size) return;
    const cand = livres.filter((x) => { const f = fichasDoNome(x.nome); return f.size > 0 && (contem(alvo, f) || contem(f, alvo)); });
    if (cand.length === 1) tomar(i, cand[0]);
  });
  saida.forEach((a, i) => {
    if (pares[i]) return;
    const z = livres.find((x) => String(x.numero) === String(i + 1));
    if (!z || !a.itens.length) return;
    const tem = a.itens.filter((it) => casarPeloNome(it.nome, z.itens)).length;
    if (tem * 2 >= a.itens.length) tomar(i, z);
  });
  return pares;
}

/** Um item do índice para cada item da saída, sem repetir: nome igual, depois nome parecido. */
export function casarItens<T extends { nome: string; numero?: string }>(itens: T[], zitens: ItemIndice[]): (ItemIndice | null)[] {
  const pares: (ItemIndice | null)[] = itens.map(() => null);
  const livres = [...zitens];
  for (const modo of ['igual', 'parecido'] as const) {
    itens.forEach((it, i) => {
      if (pares[i]) return;
      const alvo = fichasDoNome(it.nome);
      if (!alvo.size) return;
      let cand = livres.filter((z) => {
        const f = fichasDoNome(z.nome);
        if (!f.size) return false;
        return modo === 'igual' ? f.size === alvo.size && contem(f, alvo) : contem(f, alvo) || contem(alvo, f);
      });
      if (modo === 'parecido' && cand.length > 1) cand = cand.filter((z) => z.numero === it.numero).concat(cand).slice(0, 1);
      if (cand.length) { pares[i] = cand[0]; livres.splice(livres.indexOf(cand[0]), 1); }
    });
  }
  return pares;
}

const idEntrada = (agendaId: string, z: ItemIndice) => `zip-${agendaId}-${z.numero}`;
// link direto (vale 24 h) quando o servidor deu; senão o caminho no armazenamento
const urlsDe = (z: ItemIndice) => (z.fotos ?? []).map((f) => f.url || f.caminho || '').filter(Boolean);

/** Saída ainda sem ambientes: monta com os ambientes, itens e subitens do índice (nome, número, ordem e texto iguais).
 *  O ambiente CHAVES fica de fora: as chaves têm tela própria. */
export function montarDoIndice(r: Registro, indice: IndiceEntrada, agendaId: string): number {
  const id = r.vistoria.id;
  r.entrada_fotos = r.entrada_fotos ?? {};
  let ordemAmb = 0;
  for (const za of indice.ambientes) {
    if (ehChaves(za.nome)) continue;
    const am: Ambiente = { id: uuid(), vistoria_id: id, nome: za.nome, ordem: ordemAmb++, observacao: '', complemento: '', faxina: null, faxina_texto: '' };
    r.ambientes.push(am);
    const porNumero = new Map<string, Item>();
    za.itens.forEach((zi, k) => {
      const partes = String(zi.numero).split('.');
      const pai = partes.length > 2 ? porNumero.get(partes.slice(0, -1).join('.')) ?? null : null;
      const it: Item = {
        id: uuid(), ambiente_id: am.id, nome: zi.nome, ordem: k, descricao: '', estado: '', material: '', cor: '', pintura: '', situacao: '', reparo: '',
        classificacao: '', quantidade: 1, cantos: 0, subitem: pai ? 1 : 0, pai_id: pai?.id ?? null, ficha: '{}', copiloto: '{}',
        entrada_texto: (zi.texto ?? '').trim(), entrada_item_id: idEntrada(agendaId, zi),
      };
      porNumero.set(String(zi.numero), it);
      r.itens.push(it);
      r.entrada_fotos![it.entrada_item_id!] = urlsDe(zi);
    });
  }
  r.entrada_zip = true;
  return r.ambientes.length;
}

/** Saída nova a partir da vistoria de entrada lida do PDF (padrão da Renova): ambientes, itens e subitens com o texto da
 *  entrada. Não há fotos nem vínculo com itens do sistema. O ambiente CHAVES fica de fora: as chaves têm tela própria. */
export function montarDoLaudo(r: Registro, laudo: LaudoLido): number {
  const id = r.vistoria.id; let ordem = 0;
  for (const la of laudo.ambientes ?? []) {
    const nome = String(la.nome ?? '').trim();
    if (!nome || ehChaves(nome) || !Array.isArray(la.itens) || !la.itens.length) continue;
    const am: Ambiente = { id: uuid(), vistoria_id: id, nome, ordem: ordem++, observacao: '', complemento: '', faxina: null, faxina_texto: '' };
    r.ambientes.push(am);
    let ultimo: Item | null = null;
    la.itens.forEach((li, k) => {
      const n = String(li.nome ?? '').trim(); if (!n) return;
      const pai: Item | null = li.subitem === true ? ultimo : null;
      const it: Item = {
        id: uuid(), ambiente_id: am.id, nome: n, ordem: k, descricao: '', estado: '', material: '', cor: '', pintura: '', situacao: '', reparo: '',
        classificacao: '', quantidade: 1, cantos: 0, subitem: pai ? 1 : 0, pai_id: pai?.id ?? null, ficha: '{}', copiloto: '{}',
        entrada_texto: String(li.texto ?? '').trim(), entrada_item_id: null,
      };
      if (!pai) ultimo = it;
      r.itens.push(it);
    });
  }
  return r.ambientes.length;
}

/** Saída já começada: liga cada item ao da entrada (texto, fotos e vínculo) SEM renomear, apagar ou mover nada.
 *  O que não tem par fica como está. Devolve quantos itens ficaram sem correspondência. */
export function adaptarEmAndamento(r: Registro, indice: IndiceEntrada, agendaId: string): { ligados: number; semPar: number } {
  r.entrada_fotos = r.entrada_fotos ?? {};
  const ambs = [...r.ambientes].sort((a, b) => a.ordem - b.ordem);
  const saida = ambs.map((a) => ({ nome: a.nome, itens: r.itens.filter((i) => i.ambiente_id === a.id).sort((x, y) => x.ordem - y.ordem) }));
  const pares = casarAmbientes(saida, indice.ambientes);
  let ligados = 0, semPar = 0;
  saida.forEach((a, k) => {
    const za = pares[k];
    if (!za) { semPar += a.itens.filter((i) => !i.entrada_item_id).length; return; }
    const zp = casarItens(a.itens, za.itens);
    a.itens.forEach((it, j) => {
      const zi = zp[j];
      if (it.entrada_item_id && !it.entrada_item_id.startsWith('zip-')) return; // já tem entrada do sistema
      if (!zi) { if (!it.entrada_item_id) semPar++; return; }
      it.entrada_item_id = idEntrada(agendaId, zi);
      if (!it.entrada_texto.trim()) it.entrada_texto = (zi.texto ?? '').trim();
      const u = urlsDe(zi);
      if (u.length) r.entrada_fotos![it.entrada_item_id] = u;
      ligados++;
    });
  });
  r.entrada_zip = true;
  return { ligados, semPar };
}

// ------------------------------------------------------------ travas

/** A saída tem estrutura vinda da entrada (do sistema ou do arquivo)? Então a estrutura é da entrada. */
export const estruturaTravada = (r: Registro) => r.vistoria.tipo === 'saida' && (!!r.vistoria.entrada_id || !!r.entrada_zip);
/** Saída livre: entrada de terceiros, sem entrada nossa. O vistoriador faz do zero, sem marcar item nem comparar.
    Nunca vale se a saída já tem a estrutura da entrada. Revistoria e saída nossa seguem a regra de sempre. */
export const saidaLivre = (r: Registro) => r.vistoria.tipo === 'saida' && !!r.vistoria.livre && !estruturaTravada(r) && !r.itens.some((i) => !!i.entrada_item_id);
/** O tipo para as regras de marcação e comparação: a saída livre age como entrada. */
export const tipoEf = (r: Registro) => (saidaLivre(r) ? 'entrada' : r.vistoria.tipo);
/** Item que veio da entrada: não renomeia, não apaga, não se cria subitem dele. */
export const itemDaEntrada = (r: Registro, it: Item) => estruturaTravada(r) && !!it.entrada_item_id;
/** Ambiente que veio da entrada: não renomeia, não apaga, não duplica, não muda de ordem e não ganha item. */
export const ambienteDaEntrada = (r: Registro, am: Ambiente) => estruturaTravada(r) && r.itens.some((i) => i.ambiente_id === am.id && !!i.entrada_item_id);
/** Ambiente criado na saída para descrever uma alteração: pode, mas sem reparo. */
export const ambienteNovoSemReparo = (r: Registro, am: Ambiente) => estruturaTravada(r) && am.extra === 1;
