// Mesma regra e mesmos textos de lib/dominio/faixa_envio.dart (Android). Mudou lá, mude aqui.
// Diferença do iPhone: o envio só anda com o app aberto, e não existe "só no Wi-Fi".
export type TomFaixa = 'subindo' | 'noSistema' | 'parado' | 'semLogin';
export interface Faixa { tom: TomFaixa; titulo: string; apoio: string; acao: 'nenhuma' | 'entrar' | 'tentar'; fracao: number | null }
const fotos = (n: number) => (n === 1 ? '1 foto' : `${n} fotos`);

export function faixaEnvio(p: { logado: boolean; registrada: boolean; total: number; confirmadas: number; textosNoSistema: boolean; completo: boolean; semRede?: boolean; falhou?: boolean }): Faixa | null {
  const faltam = Math.max(0, p.total - p.confirmadas); const fracao = p.total ? Math.min(1, Math.max(0, p.confirmadas / p.total)) : null;
  if (!p.logado) return { tom: 'semLogin', titulo: 'NÃO ESTÁ SUBINDO: app sem login', apoio: 'Toque aqui para entrar. O que você fez está guardado no celular.', acao: 'entrar', fracao: null };
  if (!p.registrada) return null;
  if (p.completo) return { tom: 'noSistema', titulo: 'Tudo no sistema', apoio: p.total ? `${fotos(p.total)} e os textos enviados` : 'Textos enviados', acao: 'nenhuma', fracao: 1 };
  const espera = faltam ? `${fotos(faltam)} esperando` : 'textos esperando';
  if (p.semRede) return { tom: 'parado', titulo: `SEM INTERNET: ${espera}`, apoio: 'Guardado no celular. Sobe sozinho quando o sinal voltar. Toque para tentar já.', acao: 'tentar', fracao };
  if (p.falhou) return { tom: 'parado', titulo: `ENVIO COM FALHA: ${espera}`, apoio: 'Nada foi perdido. O app tenta de novo sozinho. Toque para tentar já.', acao: 'tentar', fracao };
  if (faltam) return { tom: 'subindo', titulo: `Subindo: ${p.confirmadas} de ${fotos(p.total)}`, apoio: 'Mantenha o app aberto na tela até terminar.', acao: 'tentar', fracao };
  return { tom: 'subindo', titulo: 'Subindo os textos', apoio: p.total ? `${fotos(p.total)} já no sistema.` : 'Mantenha o app aberto.', acao: 'tentar', fracao };
}
