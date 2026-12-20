// Visor da câmera do app = enquadramento da foto (Tiago, 20/12/2026, Samsung A17).
// A prévia aparece inteira, na proporção real da câmera, com faixas pretas onde sobra tela (como "contain").
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

/// Puro (testável): proporção (largura/altura) do visor com o celular em pé. O plugin informa o tamanho da
/// prévia deitado (ex.: 1440×1080); em pé fica 1080/1440 = 0,75 (4:3). Sem tamanho: 3:4.
double proporcaoDoVisor(Size? previa) {
  if (previa == null || previa.width <= 0 || previa.height <= 0) return 3 / 4;
  return math.min(previa.width, previa.height) / math.max(previa.width, previa.height);
}

/// Puro (testável): onde fica o quadro da prévia (centralizado, inteiro) dentro da [area] da tela.
({double esquerda, double topo, double largura, double altura}) quadroDoVisor(Size area, double proporcao) {
  if (area.width / area.height > proporcao) {
    final largura = area.height * proporcao;
    return (esquerda: (area.width - largura) / 2, topo: 0, largura: largura, altura: area.height);
  }
  final altura = area.width / proporcao;
  return (esquerda: 0, topo: (area.height - altura) / 2, largura: area.width, altura: altura);
}

/// Puro (testável): toque na tela → ponto (0–1) dentro da foto, descontando as faixas pretas.
Offset pontoNoVisor(Offset toque, Size area, double proporcao) {
  final q = quadroDoVisor(area, proporcao);
  return Offset(
    ((toque.dx - q.esquerda) / q.largura).clamp(0.0, 1.0),
    ((toque.dy - q.topo) / q.altura).clamp(0.0, 1.0),
  );
}
