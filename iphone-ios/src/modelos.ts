// Ambientes e itens padrão (mesmo arquivo do app Android: assets/modelos_painel.json).
export const AMBIENTES = [
  'Fachada', 'Sala', 'Sala de jantar', 'Cozinha', 'Área de serviço', 'Lavanderia', 'Banheiro', 'Lavabo', 'Dormitório', 'Suíte', 'Closet',
  'Escritório', 'Corredor', 'Hall de entrada', 'Varanda', 'Sacada', 'Área gourmet', 'Garagem', 'Quintal', 'Jardim', 'Piscina', 'Edícula',
  'Depósito', 'Escada', 'Área externa', 'Telhado/Cobertura', 'Copa', 'Despensa', 'Home office', 'Quarto de serviço', 'Terraço',
  'Salão de festas', 'Academia', 'Playground', 'Sala comercial', 'Loja', 'Recepção', 'Sala de reunião', 'Estoque', 'Área de produção',
  'Doca', 'Mezanino', 'Pátio', 'Guarita', 'Vestiário', 'Refeitório', 'Banheiro PCD',
];
const MODELO_DO = { 'Hall de entrada': 'Hall', Escada: 'Escadaria' } as Record<string, string>;

interface ItemM { nome: string; cantos?: boolean }
interface Modelos { itens_padrao: ItemM[]; subitens_opcionais_padrao: string[]; ambientes: Record<string, { itens?: ItemM[]; subitens?: string[]; subitens_opcionais?: string[] }> }
let cache: Modelos | null = null;
export async function modelos(): Promise<Modelos> {
  if (cache) return cache;
  const r = await fetch(`${import.meta.env.BASE_URL}modelos_painel.json`);
  cache = (await r.json()) as Modelos;
  return cache;
}
const base = (nome: string) => nome.replace(/\s+\d+$/, '');
export async function itensDoAmbiente(nome: string): Promise<{ itens: ItemM[]; subitens: string[] }> {
  const m = await modelos();
  const a = m.ambientes[MODELO_DO[base(nome)] ?? base(nome)];
  return { itens: a?.itens ?? m.itens_padrao, subitens: [...(a?.subitens ?? []), ...(a?.subitens_opcionais ?? m.subitens_opcionais_padrao)] };
}
export function nomeNumerado(tipo: string, existentes: string[]) {
  if (!existentes.includes(tipo)) return tipo;
  let n = 2; while (existentes.includes(`${tipo} ${n}`)) n++;
  return `${tipo} ${n}`;
}
export const ESTADOS = ['novo', 'em bom estado', 'com desgastes', 'danificado'];
export const PINTURA = ['nova', 'em bom estado', 'velha'];
export const REPAROS = ['Fazer pintura', 'Fazer reparo', 'Fazer faxina', 'Fazer substituição', 'Trocar a lâmpada', 'Trocar torneira', 'Fazer ajuste', 'Retornar conforme a entrada'];
export const CLASSIFICACOES: [string, string][] = [['dano', 'Dano · cobrar'], ['desgaste', 'Desgaste natural · não cobrável do locatário'],
  ['alteracao', 'Alteração do locatário · verificar'], ['manutencao', 'A cargo do locador · estrutura'], ['faxina', 'Faxina']];
export const usaPintura = (n: string) => /teto|parede|porta|janela|portão/i.test(n);
