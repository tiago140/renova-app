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

  /// O envio final está esperando a revisão.
  static bool retida(String vistoriaId) => Preferencias.instancia.lerBool(_retida(vistoriaId));

  /// A revisão já rodou inteira (ou foi liberada sem revisão).
  static bool feita(String vistoriaId) => Preferencias.instancia.lerBool(_feita(vistoriaId));

  /// Ao concluir: retém o envio final, a menos que a revisão já tenha sido feita.
  static void aoConcluir(String vistoriaId, {required bool novaDisponivel}) {
    if (!novaDisponivel || feita(vistoriaId)) return;
    Preferencias.instancia.gravarBool(_retida(vistoriaId), true);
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
