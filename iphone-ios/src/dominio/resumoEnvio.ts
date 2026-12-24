// Textos da aba Envio. Mesma regra de lib/dominio/resumo_envio.dart (Android). Mudou lá, mude aqui.
export type SituacaoEnvio = 'vazio' | 'enviando' | 'semInternet' | 'semLogin' | 'falha' | 'completo';
const fotos = (n: number) => (n === 1 ? '1 foto' : `${n} fotos`);

/** Minutos que faltam pela velocidade do momento; null = sem velocidade medida ou longe demais para estimar. */
export function minutosQueFaltam(bytes: number, bytesPorSegundo: number): number | null {
  if (bytes <= 0 || bytesPorSegundo < 1024) return null;
  const m = Math.ceil(bytes / bytesPorSegundo / 60);
  return m > 180 ? null : Math.max(1, m);
}

export function resumoEnvio(s: SituacaoEnvio, p: { total: number; ok: number; minutos: number | null; desde: string | null }): { titulo: string; linhas: string[]; apoio: string } {
  const conta = p.total ? `${p.ok} de ${fotos(p.total)}` : 'Só os textos';
  switch (s) {
    case 'vazio': return { titulo: 'Nada para enviar', linhas: [], apoio: '' };
    case 'completo': return { titulo: 'Tudo no sistema', linhas: [p.total ? `${fotos(p.total)} e todos os textos` : 'Todos os textos'], apoio: '' };
    case 'semInternet': return { titulo: 'Envio parado', linhas: [conta, `Sem internet${p.desde ? ` desde ${p.desde}` : ''}`], apoio: 'Guardado no celular. Continua quando o sinal voltar.' };
    case 'semLogin': return { titulo: 'Envio parado', linhas: [conta, 'O app está sem login'], apoio: 'Guardado no celular. Entre para continuar.' };
    case 'falha': return { titulo: 'Envio com falha', linhas: [conta], apoio: 'Nada foi perdido. O app tenta de novo sozinho.' };
    default: return { titulo: 'Enviando agora', linhas: [conta, ...(p.minutos ? [`Faltam cerca de ${p.minutos} min`] : [])], apoio: '' };
  }
}
