part of 'editor_foto_page.dart';

// ============================================================================
// Modelo (lógica pura, testável).
// ============================================================================

enum Ferramenta { caneta, circulo, seta, retangulo, texto, defeito }

/// Atalhos de vistoria: rótulo na foto e defeito da conferência (fotos × texto).
/// "Infiltração" conta como "umidade", que é como a conferência reconhece o termo.
const atalhosDefeito = <(String, String)>[
  ('Mancha', 'mancha'),
  ('Trinca', 'trinca'),
  ('Furo', 'furo'),
  ('Infiltração', 'umidade'),
];

/// Lado maior da foto editada: o mesmo da origem (já reduzida), até 2048 px.
const ladoMaximoEdicao = 2048;

const _vermelho = Color(0xFFE53935);
const _fonte = 'Poppins';

const _cores = <(Color, String)>[
  (_vermelho, 'Vermelho'),
  (Color(0xFFFFD166), 'Amarelo'),
  (Colors.white, 'Branco'),
  (CoresRenova.azulForte, 'Azul'),
  (Colors.black, 'Preto'),
];

// Espessura em fração do lado maior da imagem: assim o traço final fica igual ao da tela.
const _espessuras = <(double, String)>[
  (0.004, 'Fino'),
  (0.008, 'Médio'),
  (0.014, 'Grosso'),
];

/// Uma marcação, com coordenadas em pixels da imagem (já girada).
/// Defeito: pontos = [centro, ponto da borda]; texto = rótulo ("Mancha").
class Marca {
  final Ferramenta tipo;
  final Color cor;
  final double espessura;
  final List<Offset> pontos;
  final String? texto;
  final double larguraMaxTexto;

  const Marca({
    required this.tipo,
    required this.cor,
    required this.espessura,
    required this.pontos,
    this.texto,
    this.larguraMaxTexto = 0,
  });

  Marca comPontos(List<Offset> novos) => Marca(
        tipo: tipo,
        cor: cor,
        espessura: espessura,
        pontos: novos,
        texto: texto,
        larguraMaxTexto: larguraMaxTexto,
      );

  Marca comCor(Color nova) => Marca(
        tipo: tipo,
        cor: nova,
        espessura: espessura,
        pontos: pontos,
        texto: texto,
        larguraMaxTexto: larguraMaxTexto,
      );

  Marca deslocada(Offset d) => comPontos([for (final p in pontos) p + d]);

  double get raio => (pontos.last - pontos.first).distance;
}

/// O que o editor devolve ao tocar ✓: tudo o que é preciso para desenhar a
/// foto final longe da tela (bytes da origem, giro e marcações).
class Edicao {
  final Uint8List bytes;
  final Size tamanhoOriginal; // largura x altura do arquivo, sem giro
  final int giro; // quartos de volta no sentido horário
  final List<Marca> marcas;

  const Edicao({required this.bytes, required this.tamanhoOriginal, required this.giro, required this.marcas});

  Size get tamanhoGirado => giro.isOdd ? tamanhoOriginal.flipped : tamanhoOriginal;

  /// Defeitos (como na conferência: "mancha", "umidade"…) marcados na foto, na ordem.
  List<String> get defeitos => {
        for (final m in marcas)
          if (m.tipo == Ferramenta.defeito)
            for (final (nome, chave) in atalhosDefeito)
              if (nome == m.texto) chave,
      }.toList();
}

/// Marcação da foto editada: com atalho de defeito, "Defeito: mancha" etc. (o mesmo
/// texto da janela de marcação). Canto continua canto: a foto só tem uma marcação
/// e trocar faria faltar o canto na conferência.
String? marcacaoDaEdicao(String? atual, List<String> defeitos) {
  if (defeitos.isEmpty || ehCanto(atual)) return atual;
  return marcacoesDeDefeito.firstWhere((m) => m.endsWith(': ${defeitos.first}'),
      orElse: () => 'Defeito: ${defeitos.first}');
}

/// Toque na tela (já dentro da área da foto) → pixel da imagem girada.
Offset toqueParaImagem(Offset local, double escala, Size imagem) {
  final p = local / escala;
  return Offset(p.dx.clamp(0, imagem.width), p.dy.clamp(0, imagem.height));
}

/// Tamanho final (largura, altura) e fator de redução da foto editada.
(int, int, double) tamanhoFinal(Size original, int giro) {
  final lado = original.longestSide;
  final fator = lado > ladoMaximoEdicao ? ladoMaximoEdicao / lado : 1.0;
  final girado = giro.isOdd ? original.flipped : original;
  return ((girado.width * fator).round(), (girado.height * fator).round(), fator);
}

/// Gira as marcações 90° no sentido horário numa imagem de [altura] (antes do giro).
List<Marca> girarMarcas(List<Marca> marcas, double altura) => [
      // (x, y) numa imagem de altura h vira (h - y, x).
      for (final m in marcas) m.comPontos([for (final p in m.pontos) Offset(altura - p.dy, p.dx)]),
    ];

double distanciaAoSegmento(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final comp2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (comp2 == 0) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / comp2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

/// O toque [p] pega a marca? Linhas e contornos valem pela borda (dá para
/// desenhar dentro de um círculo); texto e defeito valem pela área toda.
bool acertaMarca(Marca m, Offset p, double tolerancia, {required double ladoMaior, required Size imagem}) {
  final tol = tolerancia + m.espessura / 2;
  final pts = m.pontos;
  switch (m.tipo) {
    case Ferramenta.caneta:
      if (pts.length == 1) return (p - pts.first).distance <= tol;
      for (var i = 1; i < pts.length; i++) {
        if (distanciaAoSegmento(p, pts[i - 1], pts[i]) <= tol) return true;
      }
      return false;
    case Ferramenta.seta:
      return distanciaAoSegmento(p, pts.first, pts.last) <= tol;
    case Ferramenta.retangulo:
      final r = Rect.fromPoints(pts.first, pts.last);
      return distanciaAoSegmento(p, r.topLeft, r.topRight) <= tol ||
          distanciaAoSegmento(p, r.topRight, r.bottomRight) <= tol ||
          distanciaAoSegmento(p, r.bottomRight, r.bottomLeft) <= tol ||
          distanciaAoSegmento(p, r.bottomLeft, r.topLeft) <= tol;
    case Ferramenta.circulo:
      final r = Rect.fromPoints(pts.first, pts.last);
      final rx = r.width / 2, ry = r.height / 2;
      if (rx < 1 || ry < 1) return distanciaAoSegmento(p, pts.first, pts.last) <= tol;
      final dx = (p.dx - r.center.dx) / rx, dy = (p.dy - r.center.dy) / ry;
      // Distância aproximada até a elipse.
      return ((math.sqrt(dx * dx + dy * dy) - 1).abs() * math.min(rx, ry)) <= tol;
    case Ferramenta.texto:
      return _caixaTexto(m, ladoMaior).inflate(tolerancia).contains(p);
    case Ferramenta.defeito:
      return (p - pts.first).distance <= m.raio + tol ||
          _caixaEtiqueta(m, ladoMaior, imagem).inflate(tolerancia).contains(p);
  }
}

/// Índice da marca de cima que o toque pega (a última desenhada ganha), ou null.
int? marcaNoPonto(List<Marca> marcas, Offset p, double tolerancia, {required double ladoMaior, required Size imagem}) {
  for (var i = marcas.length - 1; i >= 0; i--) {
    if (acertaMarca(marcas[i], p, tolerancia, ladoMaior: ladoMaior, imagem: imagem)) return i;
  }
  return null;
}

/// Toque na borda do círculo de defeito: arrastar muda o tamanho (no meio, move).
bool naBordaDoDefeito(Marca m, Offset p, double tolerancia) {
  if (m.tipo != Ferramenta.defeito) return false;
  final d = (p - m.pontos.first).distance;
  return (d - m.raio).abs() <= tolerancia + m.espessura && d > m.raio * 0.55;
}

/// Raio inicial do círculo de defeito colocado com um toque.
double raioPadraoDefeito(double ladoMaior) => ladoMaior * 0.06;
