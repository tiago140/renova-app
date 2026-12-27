import 'package:flutter/material.dart';

import '../dados/cofre_fotos.dart';
import '../tema.dart';
import 'nuvem_widgets.dart';

/// Entrada × saída: foto da entrada em cima, da saída embaixo; deslize cada
/// uma para escolher o mesmo canto e dê zoom para conferir o detalhe.
class CompararFotosPage extends StatefulWidget {
  final String titulo;
  final List<FotoSalva> entrada;
  final List<FotoSalva> saida;
  final int inicialEntrada;

  const CompararFotosPage({
    super.key,
    required this.titulo,
    required this.entrada,
    required this.saida,
    this.inicialEntrada = 0,
  });

  @override
  State<CompararFotosPage> createState() => _CompararFotosPageState();
}

class _CompararFotosPageState extends State<CompararFotosPage> {
  late int _e = widget.inicialEntrada.clamp(0, widget.entrada.isEmpty ? 0 : widget.entrada.length - 1);
  int _s = 0;
  // Foto ampliada: o deslizar entre fotos para, e o dedo passa a arrastar a foto (Tiago, 19/12/2026).
  bool _zoomE = false, _zoomS = false;
  // Cortina (como no antes e depois do site do Pleno): a saída aparece à direita da linha; arrastar a linha revela uma ou outra.
  bool _cortina = false;
  double _x = 0.5;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          // Cor explícita: o titleTextStyle do tema (tinta escura) vence o foregroundColor.
          title: Text(widget.titulo, style: const TextStyle(fontSize: 16, color: Colors.white)),
          actions: [
            if (widget.entrada.isNotEmpty && widget.saida.isNotEmpty)
              IconButton(
                tooltip: _cortina ? 'Lado a lado' : 'Cortina',
                icon: Icon(_cortina ? Icons.view_agenda_rounded : Icons.compare_rounded),
                onPressed: () => setState(() => _cortina = !_cortina),
              ),
          ],
        ),
        body: _cortina && widget.entrada.isNotEmpty && widget.saida.isNotEmpty
            ? _cortinaView()
            : Column(children: [
                Expanded(child: _metade('ENTRADA', widget.entrada, _e, (i) => setState(() => _e = i), CoresRenova.okForte)),
                const Divider(height: 2, thickness: 2, color: Colors.white24),
                Expanded(child: _metade('SAÍDA', widget.saida, _s, (i) => setState(() => _s = i), CoresRenova.pendenteForte)),
              ]),
      );

  /// Uma foto da entrada e uma da saída, uma por cima da outra: a entrada aparece à esquerda da linha e a saída à direita. Cada selo
  /// fica na camada da própria foto: a linha o corta junto com a foto, e quando a foto sai toda para o lado o selo some com ela.
  Widget _cortinaView() => LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        final e = widget.entrada[_e], sa = widget.saida[_s];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => setState(() => _x = (_x + d.delta.dx / w).clamp(0.0, 1.0)),
          child: Stack(children: [
            if (_x > 0)
              Positioned.fill(
                  child: ClipRect(
                      clipper: _LadoDe(_x, esquerda: true),
                      child: Stack(children: [
                        Positioned.fill(child: ImagemFoto(e, fit: BoxFit.contain)),
                        Positioned(
                            left: 12,
                            top: 10,
                            child: _selo('ENTRADA', widget.entrada, _e, CoresRenova.okForte,
                                aoTocar: widget.entrada.length > 1 ? () => setState(() => _e = (_e + 1) % widget.entrada.length) : null)),
                      ]))),
            if (_x < 1)
              Positioned.fill(
                  child: ClipRect(
                      clipper: _LadoDe(_x, esquerda: false),
                      child: Stack(children: [
                        Positioned.fill(child: ImagemFoto(sa, fit: BoxFit.contain)),
                        Positioned(
                            right: 12,
                            top: 10,
                            child: _selo('SAÍDA', widget.saida, _s, CoresRenova.pendenteForte,
                                aoTocar: widget.saida.length > 1 ? () => setState(() => _s = (_s + 1) % widget.saida.length) : null)),
                      ]))),
            Positioned(left: _x * w - 1, top: 0, bottom: 0, width: 2, child: const ColoredBox(color: Colors.white)),
            Positioned(
              left: _x * w - 22,
              top: c.maxHeight / 2 - 22,
              child: const CircleAvatar(radius: 22, backgroundColor: Colors.white, child: Icon(Icons.code_rounded, color: Colors.black87)),
            ),
          ]),
        );
      });

  /// Selo da foto, compacto: nome em negrito e contador ("1/3") na primeira linha, a data embaixo. [legenda] = marcação (Canto 1).
  Widget _selo(String nome, List<FotoSalva> fotos, int atual, Color cor, {VoidCallback? aoTocar, String? legenda}) {
    const base = TextStyle(color: Colors.white, fontSize: 12);
    return GestureDetector(
      onTap: aoTocar,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(12)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(nome, style: base.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.4)),
            if (fotos.length > 1) Padding(padding: const EdgeInsets.only(left: 10), child: Text('${atual + 1}/${fotos.length}', style: base.copyWith(color: Colors.white70))),
          ]),
          if (fotos.isNotEmpty) Text('${formatarData(fotos[atual].capturadaEm)}${legenda == null ? '' : '  ·  $legenda'}', style: base.copyWith(fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }

  Widget _metade(String rotulo, List<FotoSalva> fotos, int atual, ValueChanged<int> aoMudar, Color cor) => Stack(children: [
        if (fotos.isEmpty)
          Center(
            child: Text(rotulo == 'SAÍDA' ? 'Sem fotos da saída ainda' : 'Sem fotos da entrada',
                style: const TextStyle(color: Colors.white54)),
          )
        else
          PageView.builder(
            controller: PageController(initialPage: atual),
            itemCount: fotos.length,
            physics: (rotulo == 'ENTRADA' ? _zoomE : _zoomS) ? const NeverScrollableScrollPhysics() : null,
            onPageChanged: aoMudar,
            itemBuilder: (_, i) => _FotoComZoom(
              key: ValueKey(fotos[i].id),
              foto: fotos[i],
              aoZoom: (z) {
                if ((rotulo == 'ENTRADA' ? _zoomE : _zoomS) == z) return;
                setState(() => rotulo == 'ENTRADA' ? _zoomE = z : _zoomS = z);
              },
            ),
          ),
        Positioned(
            left: 12,
            top: 10,
            child: _selo(rotulo, fotos, atual, cor, legenda: fotos.isEmpty ? null : fotos[atual].marcacao)),
      ]);

}

/// Foto com zoom por pinça E por botão (Tiago, 19/12/2026): cada toque no botão da lupa aproxima mais; no máximo volta a 1×.
class _FotoComZoom extends StatefulWidget {
  final FotoSalva foto;
  final ValueChanged<bool> aoZoom;
  const _FotoComZoom({super.key, required this.foto, required this.aoZoom});

  @override
  State<_FotoComZoom> createState() => _FotoComZoomState();
}

class _FotoComZoomState extends State<_FotoComZoom> {
  final _c = TransformationController();
  double _nivel = 1;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _aproximar() {
    final tam = context.size;
    if (tam == null) return;
    final n = _nivel >= 4 ? 1.0 : _nivel.floorToDouble() + 1;
    setState(() => _nivel = n);
    widget.aoZoom(n > 1);
    // Zoom em torno do centro da área da foto.
    _c.value = Matrix4.diagonal3Values(n, n, 1)..setTranslationRaw(tam.width / 2 * (1 - n), tam.height / 2 * (1 - n), 0);
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: InteractiveViewer(
            transformationController: _c,
            maxScale: 5,
            // Pinça ou arrasto terminou: atualiza o nível e avisa se a foto está ampliada.
            onInteractionEnd: (_) {
              final z = _c.value.getMaxScaleOnAxis();
              setState(() => _nivel = z < 1.02 ? 1 : z);
              widget.aoZoom(z >= 1.02);
            },
            child: Center(child: ImagemFoto(widget.foto, fit: BoxFit.contain)),
          ),
        ),
        Positioned(
          right: 10,
          bottom: 10,
          child: Material(
            color: Colors.black54,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: _aproximar,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 4),
                  Text('${_nivel.toStringAsFixed(_nivel == _nivel.roundToDouble() ? 0 : 1)}×', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ),
      ]);
}

/// Recorte da cortina: só o que está à esquerda (entrada) ou à direita (saída) da linha.
class _LadoDe extends CustomClipper<Rect> {
  final double x;
  final bool esquerda;
  const _LadoDe(this.x, {required this.esquerda});

  @override
  Rect getClip(Size size) =>
      esquerda ? Rect.fromLTRB(0, 0, size.width * x, size.height) : Rect.fromLTRB(size.width * x, 0, size.width, size.height);

  @override
  bool shouldReclip(_LadoDe old) => old.x != x || old.esquerda != esquerda;
}
