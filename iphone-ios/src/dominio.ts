// As regras do app Android (app/lib/dominio), compiladas para JavaScript (public/dominio.js, gerado pelo workflow
// "Domínio para o webapp"). Aqui só a chamada: nenhuma regra é reescrita no webapp.
type Fn = (op: string, args: string) => string;
let pronto: Promise<Fn> | null = null;

function carregar(): Promise<Fn> {
  if (pronto) return pronto;
  pronto = (async () => {
    const base = import.meta.env.BASE_URL;
    await new Promise<void>((ok, erro) => {
      const s = document.createElement('script'); s.src = `${base}dominio.js`; s.onload = () => ok(); s.onerror = () => erro(new Error('Não carregou as regras do app.'));
      document.head.appendChild(s);
    });
    const fn = (globalThis as unknown as { rvDominio?: Fn }).rvDominio;
    if (!fn) throw new Error('Regras do app indisponíveis.');
    const [fichas, marcas, modelos] = await Promise.all([fetch(`${base}fichas_itens.json`).then((r) => r.text()), fetch(`${base}marcas.json`).then((r) => r.text()).catch(() => ''), fetch(`${base}modelos_painel.json`).then((r) => r.text()).catch(() => '')]);
    const r = JSON.parse(fn('init', JSON.stringify({ fichas, marcas, modelos })));
    if (r.erro) throw new Error(r.erro);
    return fn;
  })();
  pronto.catch(() => { pronto = null; });
  return pronto;
}
export async function dominio<T = unknown>(op: string, args: Record<string, unknown> = {}): Promise<T> {
  const fn = await carregar();
  const r = JSON.parse(fn(op, JSON.stringify(args)));
  if (r.erro) throw new Error(`${op}: ${r.erro}`);
  return r.ok as T;
}
export const aquecerDominio = () => { carregar().catch(() => {}); };

export interface OpcaoF { valor: string; negativo?: boolean; dica?: string | null }
export interface CampoF {
  id: string; rotulo: string; ajuda: string | null; tipo: 'escolha' | 'multi' | 'cor' | 'contagem' | 'simnao' | 'texto' | 'numero';
  outro: boolean; semTeste: boolean; defeito: boolean; unidade: string | null; valor: unknown; opcoes?: OpcaoF[]; conhecidas?: string[];
  comMarcas?: boolean; paletas?: Record<string, { nome: string; hex: string }[]>; marcas?: boolean;
}
export interface Componente {
  nome: string; quantidade: number; material?: string; estado?: string; completude?: string; funcionamento?: string; lampada?: string; lampadas?: number;
  queimadas?: number; tipo?: string; marca?: string; por_tipo?: Record<string, number>; variante?: string; obs?: string; excecoes?: { quantidade: number; problema: string }[];
}
export interface FichaVM {
  fichaId: string; fichaNome: string; usaFicha: boolean; ficha: string; respostas: Record<string, unknown>; campos: CampoF[]; frase: string;
  componentes: Componente[]; fraseComponentes: string; sugestoesComponentes: string[]; defeitos: string[]; coerencia: string[];
}
export interface PerfilPeca {
  rotuloTipo: string; tipos: string[]; materiais: string[]; marcas: string[]; completo: boolean; funciona: boolean; rotuloVariante: string; variantes: string[];
  conservacoes: string[]; completudes: string[]; funcionamentos: string[]; problemas: string[]; iluminacao: boolean; estruturaFixa: boolean;
  lampadas: string[]; semLampada: string; lugares: string[];
}
export interface Pendencia { ambiente_id: string; item_id: string | null; falta: string; detalhe: string; descricao: string; importante: boolean }
export interface ReparoL { numero: string; ambiente_id: string; ambiente: string; item_id: string; item: string; defeito: string; reparo: string; origem: string; chave: string; reparoSugerido: string; removido: boolean; editado: boolean }
