import 'preferencias.dart';

/// "Revisão padrão": a Nova corrige e revisa a vistoria inteira de uma vez e,
/// só depois, o envio final (vistoria concluída) é liberado.
///
/// Só o envio dos DADOS da vistoria concluída fica retido. As fotos e os
/// vídeos continuam subindo normalmente (nada fica só no celular), e a
/// vistoria em andamento continua sincronizando. Sem Nova/internet o
/// vistoriador pode liberar sem revisão (nunca fica preso).
class RevisaoPadrao {
  RevisaoPadrao._();

  static String _retida(String id) => 'revisao_padrao.retida.$id';
  static String _feita(String id) => 'revisao_padrao.feita.$id';

  /// O envio final está esperando a revisão. Desligado em 03/12/2026 (Tiago: nada trava o app; a Nova revisa
  /// no servidor depois que a vistoria sobe). Vistorias que ficaram retidas em versões antigas sobem sozinhas.
  /// A "Revisão padrão" continua como botão opcional.
  static bool retida(String vistoriaId) => false;

  /// A revisão já rodou inteira (ou foi liberada sem revisão).
  static bool feita(String vistoriaId) => Preferencias.instancia.lerBool(_feita(vistoriaId));

  /// Ao concluir: retém o envio final, a menos que a revisão já tenha sido feita.
  static void aoConcluir(String vistoriaId, {required bool novaDisponivel}) {
    // Não retém mais (ver [retida]).
  }

  /// Revisão feita (ou liberada sem revisão): solta o envio.
  static void liberar(String vistoriaId) {
    Preferencias.instancia
      ..gravarBool(_feita(vistoriaId), true)
      ..gravarBool(_retida(vistoriaId), false);
  }

  /// Mexeu na vistoria depois da revisão (reaberta para ajuste): pede de novo.
  static void reabrir(String vistoriaId) {
    Preferencias.instancia
      ..gravarBool(_feita(vistoriaId), false)
      ..gravarBool(_retida(vistoriaId), false);
  }
}
