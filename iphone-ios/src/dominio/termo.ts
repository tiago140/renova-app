// Termo de comparecimento (Tiago, 24/12/2026). O texto e os dados ficam fechados num JSON com o SHA-256 dele; a impressão
// confere o hash e mostra o CPF mascarado (Painel-Renova_2027, gestao/api/_laudo/snapshot_para_laudo.py, termo_comparecimento).
export type SituacaoTermo = 'compareceu' | 'recusou' | 'ausente';
export interface DadosTermo {
  versao: 1; situacao: SituacaoTermo; papel: 'locatario' | 'representante'; nome: string; cpf: string; em_nome_de: string;
  declaracao: string; tracos: number[][][] | null; endereco: string; tipo_vistoria: string; em: string;
  lat: number | null; lng: number | null; precisao: number | null; aparelho: string; vistoriador: string;
}
export interface Termo { dados: string; hash: string }
export const soDigitos = (t: string) => t.replace(/\D/g, '').slice(0, 11);
export const formatarCpf = (t: string) => { const d = soDigitos(t); return d.replace(/^(\d{3})(\d)/, '$1.$2').replace(/^(\d{3})\.(\d{3})(\d)/, '$1.$2.$3').replace(/\.(\d{3})(\d{1,2})$/, '.$1-$2'); };
/** Dígitos verificadores do CPF; sequências iguais (111.111.111-11) não valem. */
export function cpfValido(t: string): boolean {
  const d = soDigitos(t); if (d.length !== 11 || /^(\d)\1{10}$/.test(d)) return false;
  const dv = (n: number) => { let s = 0; for (let i = 0; i < n; i++) s += Number(d[i]) * (n + 1 - i); const r = (s * 10) % 11; return r === 10 ? 0 : r; };
  return dv(9) === Number(d[9]) && dv(10) === Number(d[10]);
}
export const mascararCpf = (t: string) => { const d = soDigitos(t); return d.length === 11 ? `***.${d.slice(3, 6)}.${d.slice(6, 9)}-**` : ''; };
export function declaracao(tipo: string, endereco: string, papel: DadosTermo['papel'], emNomeDe: string): string {
  const vist = tipo === 'revistoria' ? 'à revistoria' : 'à vistoria de saída';
  const quem = papel === 'representante' ? `representante do locatário${emNomeDe.trim() ? ` ${emNomeDe.trim()}` : ''}` : 'locatário';
  return `Declaro que compareci ${vist} do imóvel situado em ${endereco}, na data e hora registradas neste termo, e acompanhei a sua realização, na condição de ${quem}. `
    + 'Este termo registra exclusivamente o meu comparecimento. Estou ciente de que a vistoria será encaminhada posteriormente, acompanhada das pendências, se cabíveis. Aceito assinar este termo por meio eletrônico, na tela do aparelho do vistoriador.';
}
/** O que falta para assinar, em ordem; vazio = pode. */
export function faltaNoTermo(p: { nome: string; cpf: string; pontos: number }): string {
  if (p.nome.trim().split(/\s+/).filter((x) => x.length > 1).length < 2) return 'Escreva o nome completo';
  if (soDigitos(p.cpf).length < 11) return 'Complete o CPF';
  if (!cpfValido(p.cpf)) return 'CPF inválido: confira os números';
  return p.pontos < 10 ? 'Falta a assinatura' : '';
}
export const lerTermo = (t?: Termo | null): DadosTermo | null => { try { const d = t ? (JSON.parse(t.dados) as DadosTermo) : null; return d && d.situacao ? d : null; } catch { return null; } };
export function resumoDoTermo(t?: Termo | null): string {
  const d = lerTermo(t); if (!d) return '';
  const h = new Date(d.em).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }).replace(',', ' às');
  return d.situacao === 'compareceu' ? `assinado por ${d.nome} · ${h}` : d.situacao === 'recusou' ? `recusou-se a assinar · ${h}` : `locatário não compareceu · ${h}`;
}
