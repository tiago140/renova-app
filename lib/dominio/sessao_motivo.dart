/// Por que o app ficou sem token de acesso agora (Tiago, 21/12/2026, depois de o
/// Victor ver "Sem login." na Agenda com a sessão viva no servidor).
///
/// Regra pura, sem Flutter e sem Supabase: quem classifica a exceção é
/// `lib/dados/sessao.dart`; aqui só ficam os três casos, as mensagens, o que é
/// temporário e quantas vezes vale tentar de novo. O iPhone usa as MESMAS regras
/// em `iphone-ios/src/dominio/sessaoMotivo.ts`.
library;

enum MotivoSemToken {
  /// Não há sessão nenhuma salva no aparelho (ninguém entrou, ou saiu da conta).
  semSessao,

  /// A sessão existe, o token venceu e a renovação não chegou ao servidor
  /// (sem internet, tempo esgotado, servidor fora). NÃO perdeu o acesso.
  rede,

  /// O servidor recusou o refresh token (inválido, revogado ou já usado):
  /// aí sim o vistoriador precisa entrar de novo.
  recusado,
}

/// O token de acesso dura 1 hora: uma hora de rede ruim em campo basta para a
/// renovação falhar. Então a renovação é tentada 3 vezes antes de desistir.
const tentativasDoRefresh = 3;

/// Espera antes da 2ª e da 3ª tentativa (a 1ª é imediata).
const esperasDoRefresh = [Duration(seconds: 1), Duration(seconds: 3)];

/// Espera antes da tentativa de número [tentativa] (0 = a primeira, sem espera).
Duration esperaDoRefresh(int tentativa) {
  if (tentativa <= 0) return Duration.zero;
  final i = tentativa - 1;
  return i < esperasDoRefresh.length ? esperasDoRefresh[i] : esperasDoRefresh.last;
}

/// Repetir a renovação só adianta quando foi a rede que faltou. Se o servidor
/// recusou o refresh token, repetir é inútil e só atrasa o vistoriador.
bool vaiTentarDeNovo(MotivoSemToken motivo) => motivo == MotivoSemToken.rede;

/// Falta de rede é temporária: a tela mostra "tentando de novo" em vez de
/// mandar o vistoriador entrar de novo, e a resposta fica na fila do aparelho.
bool semTokenEhTemporario(MotivoSemToken motivo) => motivo == MotivoSemToken.rede;

/// Só estas respostas derrubam o login: o servidor disse que o acesso salvo não vale mais. Qualquer outra
/// (sinal fraco, página do roteador ou da operadora, 429, corpo vazio) é rede: a sessão continua no celular
/// (Tiago, 28/12/2026: "logou uma vez, não pode cair toda hora").
bool recusaDefinitiva(int status, String corpo) =>
    (status == 400 || status == 401 || status == 403 || status == 404) &&
    RegExp('refresh_token_not_found|refresh_token_already_used|session_not_found|session_expired|'
            'user_not_found|user_banned|invalid_grant|Invalid Refresh Token')
        .hasMatch(corpo);

/// O que o vistoriador lê na tela em cada caso.
String mensagemSemToken(MotivoSemToken motivo) => switch (motivo) {
      MotivoSemToken.rede => 'Sem internet para renovar o acesso. Tentando de novo.',
      MotivoSemToken.recusado => 'Sua sessão expirou. Entre de novo com seu usuário e senha.',
      MotivoSemToken.semSessao => 'Sem login.',
    };

/// Só a recusa do servidor leva à tela de entrar de novo. Falta de rede nunca
/// desloga nem apaga nada do que está guardado no celular.
bool precisaEntrarDeNovo(MotivoSemToken motivo) => motivo == MotivoSemToken.recusado;

/// Como o caso vai para `app_erros` (sem token, sem senha e sem dado de cliente).
String motivoParaRegistro(MotivoSemToken motivo) => switch (motivo) {
      MotivoSemToken.rede => 'rede',
      MotivoSemToken.recusado => 'recusado',
      MotivoSemToken.semSessao => 'sem sessão',
    };
