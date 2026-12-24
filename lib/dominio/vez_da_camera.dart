/// Uma coisa de cada vez com a câmera do celular (24/12/2026).
///
/// O plugin da câmera no Android guarda UMA câmera só para o app inteiro: soltar a antiga depois de abrir a nova
/// derruba a nova (`unbindAll`), e abrir duas ao mesmo tempo deixa o visor preto. Fechar a câmera de um item e
/// abrir a do próximo, trocar de lente ou de FOTO para VÍDEO passa por aqui, sempre em fila.
library;

class VezDaCamera {
  VezDaCamera({this.esperaMaxima = const Duration(seconds: 8)});

  /// Se quem está na frente travar, a fila anda assim mesmo depois disto (câmera travada não prende o app).
  final Duration esperaMaxima;

  Future<void> _ultimo = Future<void>.value();

  Future<T> fazer<T>(Future<T> Function() tarefa) {
    final vez = _ultimo.timeout(esperaMaxima, onTimeout: () {}).then((_) => tarefa());
    _ultimo = vez.then<void>((_) {}, onError: (_) {});
    return vez;
  }
}
