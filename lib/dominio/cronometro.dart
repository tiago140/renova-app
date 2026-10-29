/// Tempo da vistoria calculado a partir da hora de início gravada,
/// e não de um contador em memória: sobrevive a app fechado ou celular reiniciado.
class Cronometro {
  final DateTime inicio;
  final DateTime? fim;

  const Cronometro({required this.inicio, this.fim});

  Duration decorrido([DateTime? agora]) => (fim ?? agora ?? DateTime.now()).difference(inicio);

  static String formatar(Duration d) {
    final h = d.inMinutes ~/ 60;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    String dois(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${dois(m)}:${dois(s)}' : '${dois(m)}:${dois(s)}';
  }
}
