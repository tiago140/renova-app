// Itens só de registro (Tiago, 24/12/2026): "Imóvel › Observação" e "Termo de comparecimento › Termo". Não comparam com a
// entrada, não levam reparo nem responsável e não contam como pendência. A impressão usa a mesma regra
// (Painel-Renova_2027, gestao/api/_laudo/saida_pdf.py, eh_informativo). Mudou aqui, mude lá e no Android.
const limpo = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/\s+\d+$/, '').trim();
export const REGISTROS = { observacao: { ambiente: 'Imóvel', item: 'Observação' }, termo: { ambiente: 'Termo de comparecimento', item: 'Termo' } } as const;
export type TipoRegistro = keyof typeof REGISTROS;
/** Qual registro é este item; null = item comum. Item já marcado com alteração segue como item comum. */
export function registroDoItem(ambiente: string, item: string, situacao?: string | null): TipoRegistro | null {
  if (situacao && situacao !== 'igual') return null;
  const a = limpo(ambiente); const i = limpo(item);
  if (a === 'termo de comparecimento') return 'termo';
  return a === 'imovel' && /^observac(ao|oes)$/.test(i) ? 'observacao' : null;
}
/** Frases prontas do termo, com a data e a hora do momento. */
export function frasesDoTermo(agora: Date): [string, string][] {
  const q = `em ${agora.toLocaleDateString('pt-BR')}, às ${agora.toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' })}`;
  return [['Locatário compareceu', `O locatário compareceu e acompanhou a vistoria ${q}.`],
    ['Representante compareceu', `Um representante do locatário compareceu e acompanhou a vistoria ${q}. Nome: `],
    ['Não compareceu', `O locatário não compareceu à vistoria ${q}.`]];
}
