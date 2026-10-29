part of 'editor_foto_page.dart';

// ============================================================================
// Desenho: camadas da foto, prévia e pintor das marcações.
// ============================================================================

/// Foto (camada fixa, isolada num RepaintBoundary) + marcações por cima.
class _CamadasFoto extends StatelessWidget {
  final Uint8List bytes;
  final Size original;
  final int giro;
  final double escala;
  final _Desenho? desenho;
  final List<Marca> marcasFixas;

  const _CamadasFoto({
    required this.bytes,
    required this.original,
    required this.giro,
    required this.escala,
    this.desenho,
    this.marcasFixas = const [],
  });

  @override
  Widget build(BuildContext context) {
    final girado = giro.isOdd ? original.flipped : original;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: RotatedBox(
            quarterTurns: giro,
            child: Image.memory(
              bytes,
              fit: BoxFit.fill,
              gaplessPlayback: true,
              // Decodifica só no tamanho da tela, para economizar memória.
              cacheWidth: math.min(original.width, girado.longestSide * escala * dpr).round(),
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            painter: _PintorMarcas(
              desenho: desenho,
              marcasFixas: marcasFixas,
              escala: escala,
              ladoMaior: original.longestSide,
              imagem: girado,
            ),
          ),
        ),
      ],
    );
  }
}

/// Prévia de uma edição ainda sendo gravada (foto + marcações), para a tela
/// mostrar o resultado na hora, como o WhatsApp.
class PreviaEdicao extends StatelessWidget {
  final Edicao edicao;

  const PreviaEdicao({super.key, required this.edicao});

  @override
  Widget build(BuildContext context) {
    final girado = edicao.tamanhoGirado;
    return LayoutBuilder(builder: (context, limites) {
      final escala = math.min(limites.maxWidth / girado.width, limites.maxHeight / girado.height);
      return Center(
        child: SizedBox(
          width: girado.width * escala,
          height: girado.height * escala,
          child: _CamadasFoto(
            bytes: edicao.bytes,
            original: edicao.tamanhoOriginal,
            giro: edicao.giro,
            escala: escala,
            marcasFixas: edicao.marcas,
          ),
        ),
      );
    });
  }
}

class _PintorMarcas extends CustomPainter {
  final _Desenho? desenho;
  final List<Marca> marcasFixas;
  final double escala;
  final double ladoMaior;
  final Size imagem;

  _PintorMarcas({
    required this.desenho,
    required this.marcasFixas,
    required this.escala,
    required this.ladoMaior,
    required this.imagem,
  }) : super(repaint: desenho);

  @override
  void paint(Canvas canvas, Size size) {
    final d = desenho;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(escala);
    for (final m in d?.marcas ?? marcasFixas) {
      desenharMarca(canvas, m, ladoMaior, imagem);
    }
    final atual = d?.emAndamento;
    if (atual != null) desenharMarca(canvas, atual, ladoMaior, imagem);
    final sel = d?.selecionada;
    if (d != null && sel != null && sel < d.marcas.length) {
      // Moldura da marca selecionada (só na tela, nunca na foto salva).
      final caixa = limitesMarca(d.marcas[sel], ladoMaior, imagem).inflate(10 / escala);
      final rr = RRect.fromRectAndRadius(caixa, Radius.circular(8 / escala));
      canvas.drawRRect(rr, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 / escala
        ..color = Colors.black45);
      canvas.drawRRect(rr, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / escala
        ..color = CoresRenova.laranja);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorMarcas antigo) =>
      antigo.desenho != desenho ||
      antigo.marcasFixas != marcasFixas ||
      antigo.escala != escala ||
      antigo.ladoMaior != ladoMaior ||
      antigo.imagem != imagem;
}

// ---------- Desenho das marcações (tela, prévia e foto salva) ----------

double _fonteTexto(Marca m, double ladoMaior) => m.espessura * 3 + ladoMaior * 0.012;
double _fonteEtiqueta(double ladoMaior) => ladoMaior * 0.02;

TextPainter _pintorTexto(String texto, double fonte, Color cor, double larguraMax) => TextPainter(
      text: TextSpan(
        text: texto,
        style: TextStyle(fontFamily: _fonte, fontSize: fonte, fontWeight: FontWeight.w600, color: cor, height: 1.25),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(larguraMax, fonte * 4));

Rect _caixaTexto(Marca m, double ladoMaior) {
  final fonte = _fonteTexto(m, ladoMaior);
  final pintor = _pintorTexto(m.texto ?? '', fonte, Colors.white, m.larguraMaxTexto);
  final folga = fonte * 0.45;
  final caixa = Rect.fromCenter(
      center: m.pontos.first, width: pintor.width + folga * 2, height: pintor.height + folga * 1.2);
  pintor.dispose();
  return caixa;
}

/// Etiqueta do defeito: logo abaixo do círculo (ou acima, se não couber).
Rect _caixaEtiqueta(Marca m, double ladoMaior, Size imagem) {
  final fonte = _fonteEtiqueta(ladoMaior);
  final pintor = _pintorTexto(m.texto ?? '', fonte, Colors.white, imagem.width);
  final folga = fonte * 0.4;
  final largura = pintor.width + folga * 2.4;
  final altura = pintor.height + folga;
  pintor.dispose();
  final c = m.pontos.first;
  final abaixo = c.dy + m.raio + folga + altura <= imagem.height;
  final topo = abaixo ? c.dy + m.raio + folga : c.dy - m.raio - folga - altura;
  return Rect.fromLTWH(c.dx - largura / 2, topo, largura, altura);
}

/// Retângulo que envolve a marca (moldura de seleção).
Rect limitesMarca(Marca m, double ladoMaior, Size imagem) {
  final p = m.pontos;
  switch (m.tipo) {
    case Ferramenta.texto:
      return _caixaTexto(m, ladoMaior);
    case Ferramenta.defeito:
      return Rect.fromCircle(center: p.first, radius: m.raio).expandToInclude(_caixaEtiqueta(m, ladoMaior, imagem));
    default:
      var r = Rect.fromPoints(p.first, p.first);
      for (final ponto in p) {
        r = r.expandToInclude(Rect.fromPoints(ponto, ponto));
      }
      return r.inflate(m.espessura / 2);
  }
}

/// Desenha uma marcação em coordenadas de pixel da imagem girada.
void desenharMarca(Canvas canvas, Marca m, double ladoMaior, Size imagem) {
  final tinta = Paint()
    ..color = m.cor
    ..strokeWidth = m.espessura
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  final p = m.pontos;
  switch (m.tipo) {
    case Ferramenta.caneta:
      if (p.length == 1) {
        canvas.drawCircle(p.first, m.espessura / 2, tinta..style = PaintingStyle.fill);
        return;
      }
      final caminho = Path()..moveTo(p.first.dx, p.first.dy);
      for (final ponto in p.skip(1)) {
        caminho.lineTo(ponto.dx, ponto.dy);
      }
      canvas.drawPath(caminho, tinta);
    case Ferramenta.circulo:
      canvas.drawOval(Rect.fromPoints(p.first, p.last), tinta);
    case Ferramenta.retangulo:
      canvas.drawRect(Rect.fromPoints(p.first, p.last), tinta);
    case Ferramenta.seta:
      final inicio = p.first;
      final fim = p.last;
      final vetor = fim - inicio;
      final comprimento = vetor.distance;
      if (comprimento == 0) return;
      final ponta = math.min(comprimento * 0.45, m.espessura * 4 + ladoMaior * 0.015);
      final angulo = math.atan2(vetor.dy, vetor.dx);
      const abertura = math.pi / 7;
      final pontaCaminho = Path()
        ..moveTo(fim.dx, fim.dy)
        ..lineTo(fim.dx - ponta * math.cos(angulo - abertura), fim.dy - ponta * math.sin(angulo - abertura))
        ..lineTo(fim.dx - ponta * math.cos(angulo + abertura), fim.dy - ponta * math.sin(angulo + abertura))
        ..close();
      // A haste para antes da ponta para não engrossar a ponta da seta.
      final recuo = ponta * math.cos(abertura) * 0.8;
      final fimHaste = fim - Offset(math.cos(angulo), math.sin(angulo)) * recuo;
      canvas.drawLine(inicio, fimHaste, tinta);
      canvas.drawPath(pontaCaminho, Paint()
        ..color = m.cor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true);
      canvas.drawPath(pontaCaminho, tinta..strokeWidth = m.espessura * 0.6);
    case Ferramenta.texto:
      final fonte = _fonteTexto(m, ladoMaior);
      final corTexto = m.cor.computeLuminance() > 0.5 ? Colors.black : Colors.white;
      final pintor = _pintorTexto(m.texto ?? '', fonte, corTexto, m.larguraMaxTexto);
      final folga = fonte * 0.45;
      final caixa = Rect.fromCenter(center: p.first, width: pintor.width + folga * 2, height: pintor.height + folga * 1.2);
      canvas.drawRRect(RRect.fromRectAndRadius(caixa, Radius.circular(fonte * 0.5)), Paint()..color = m.cor);
      pintor.paint(canvas, Offset(caixa.left + folga, caixa.top + folga * 0.6));
      pintor.dispose();
    case Ferramenta.defeito:
      // Contorno branco fino por baixo: o vermelho aparece em parede escura ou clara.
      canvas.drawCircle(p.first, m.raio, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = m.espessura * 1.6
        ..color = Colors.white70
        ..isAntiAlias = true);
      canvas.drawCircle(p.first, m.raio, tinta);
      final caixa = _caixaEtiqueta(m, ladoMaior, imagem);
      final fonte = _fonteEtiqueta(ladoMaior);
      canvas.drawRRect(RRect.fromRectAndRadius(caixa, Radius.circular(caixa.height / 2)), Paint()..color = m.cor);
      final pintor = _pintorTexto(m.texto ?? '', fonte, Colors.white, imagem.width);
      pintor.paint(canvas, Offset(caixa.center.dx - pintor.width / 2, caixa.center.dy - pintor.height / 2));
      pintor.dispose();
  }
}
