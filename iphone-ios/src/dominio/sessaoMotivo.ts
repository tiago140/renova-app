// Por que o app ficou sem acesso agora (Tiago, 21/12/2026, depois de o Victor ver
// "Sem login." na Agenda com a sessão viva no servidor).
// As MESMAS regras e os MESMOS textos do app Android (lib/dominio/sessao_motivo.dart):
// mudou lá, muda aqui.

export type MotivoSemToken =
  /** Não há sessão nenhuma salva no aparelho (ninguém entrou, ou saiu da conta). */
  | 'sem_sessao'
  /** A sessão existe, o token venceu e a renovação não chegou ao servidor. NÃO perdeu o acesso. */
  | 'rede'
  /** O servidor recusou o refresh token (inválido, revogado ou já usado). */
  | 'recusado';

/** O token de acesso dura 1 hora: a renovação é tentada 3 vezes antes de desistir. */
export const TENTATIVAS_DO_REFRESH = 3;

/** Espera (ms) antes da 2ª e da 3ª tentativa (a 1ª é imediata). */
export const ESPERAS_DO_REFRESH = [1000, 3000];

/** Espera (ms) antes da tentativa de número `tentativa` (0 = a primeira, sem espera). */
export function esperaDoRefresh(tentativa: number): number {
  if (tentativa <= 0) return 0;
  const i = tentativa - 1;
  return i < ESPERAS_DO_REFRESH.length ? ESPERAS_DO_REFRESH[i] : ESPERAS_DO_REFRESH[ESPERAS_DO_REFRESH.length - 1];
}

/** Repetir a renovação só adianta quando foi a rede que faltou. */
export const vaiTentarDeNovo = (motivo: MotivoSemToken) => motivo === 'rede';

/** Falta de rede é temporária: a tela diz "tentando de novo" em vez de mandar entrar de novo. */
export const semTokenEhTemporario = (motivo: MotivoSemToken) => motivo === 'rede';

/** Só a recusa do servidor leva à tela de entrar de novo. */
export const precisaEntrarDeNovo = (motivo: MotivoSemToken) => motivo === 'recusado';

/** O que o vistoriador lê na tela em cada caso. */
export function mensagemSemToken(motivo: MotivoSemToken): string {
  if (motivo === 'rede') return 'Sem internet para renovar o acesso. Tentando de novo.';
  if (motivo === 'recusado') return 'Sua sessão expirou. Entre de novo com seu usuário e senha.';
  return 'Sem login.';
}

/** Como o caso vai para app_erros (sem token, sem senha e sem dado de cliente). */
export function motivoParaRegistro(motivo: MotivoSemToken): string {
  if (motivo === 'rede') return 'rede';
  if (motivo === 'recusado') return 'recusado';
  return 'sem sessão';
}

/**
 * Classifica o erro que o supabase-js devolveu ao renovar a sessão.
 * Erro desconhecido conta como rede de propósito: é melhor tentar de novo do que
 * mandar o vistoriador entrar de novo sem precisar.
 */
export function motivoDoErroDeRefresh(erro: unknown): MotivoSemToken {
  const e = erro as { name?: string; message?: string; code?: string; status?: number } | null;
  if (!e) return 'rede';
  const texto = `${e.name ?? ''} ${e.message ?? ''} ${e.code ?? ''}`.toLowerCase();
  // Equivalente do AuthRetryableFetchException do pacote Dart: o supabase-js marca
  // a falha de fetch como "retryable" e não devolve status de servidor.
  if (e.name === 'AuthRetryableFetchException' || texto.includes('failed to fetch') || texto.includes('network') ||
      texto.includes('timeout') || texto.includes('load failed') || texto.includes('connection')) {
    return 'rede';
  }
  if (texto.includes('refresh token') || texto.includes('invalid') || texto.includes('revoked') ||
      texto.includes('already used') || e.status === 400 || e.status === 401) {
    return 'recusado';
  }
  return 'rede';
}

/** Só estas respostas derrubam o login: o servidor disse que o acesso salvo não vale mais. O resto é rede (igual a `recusaDefinitiva` do Android). */
export const recusaDefinitiva = (status: number, corpo: string) => [400, 401, 403, 404].includes(status)
  && /refresh_token_not_found|refresh_token_already_used|session_not_found|session_expired|user_not_found|user_banned|invalid_grant|Invalid Refresh Token/.test(corpo);
