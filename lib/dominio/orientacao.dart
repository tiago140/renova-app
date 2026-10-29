/// Em que posição o celular está, pelo acelerômetro (com a gravidade).
///
/// A tela da câmera fica sempre em pé; a foto é gravada já girada para a
/// posição em que o celular estava, igual à câmera do próprio aparelho.
class Orientacao {
  /// Graus no sentido horário para deixar a foto de pé: 0, 90, 180 ou 270.
  int _graus = 0;

  int get graus => _graus;

  /// [x] e [y] em m/s² (eixos do aparelho: x para a direita, y para cima).
  /// Só troca quando a inclinação é clara (histerese), para não ficar pulando.
  int atualizar(double x, double y) {
    final candidato = rotacaoPorGravidade(x, y);
    if (candidato != null) _graus = candidato;
    return _graus;
  }
}

/// Nulo = indefinido (celular deitado na mesa ou na diagonal).
int? rotacaoPorGravidade(double x, double y) {
  const minimo = 6.0; // ~40° de inclinação
  if (y.abs() >= x.abs()) {
    if (y >= minimo) return 0; // em pé
    if (y <= -minimo) return 180; // de cabeça para baixo
  } else {
    // Lado direito para cima (topo do celular à esquerda): girar 270° horário.
    if (x >= minimo) return 270;
    if (x <= -minimo) return 90;
  }
  return null;
}
