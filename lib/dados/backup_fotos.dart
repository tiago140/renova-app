import 'preferencias.dart';

/// Vistorias cujas fotos já saíram do celular depois do backup de 24 h (os textos ficam até a liberação, para um ajuste).
/// Quem reenvia ou confere arquivo consulta aqui: foto que saiu de propósito não é foto perdida.
abstract final class BackupFotos {
  static const _chave = 'limpeza.sem_arquivos';

  static bool semArquivos(String vistoriaId) => Preferencias.instancia.lerLista(_chave).contains(vistoriaId);

  static void marcar(String vistoriaId) {
    final l = Preferencias.instancia.lerLista(_chave);
    if (l.contains(vistoriaId)) return;
    final nova = [...l, vistoriaId];
    Preferencias.instancia.gravarLista(_chave, nova.length > 500 ? nova.sublist(nova.length - 500) : nova);
  }
}
