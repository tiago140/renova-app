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

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          // Cor explícita: o titleTextStyle do tema (tinta escura) vence o foregroundColor.
          title: Text(widget.titulo, style: const TextStyle(fontSize: 16, color: Colors.white)),
        ),
        body: Column(children: [
          Expanded(child: _metade('ENTRADA', widget.entrada, _e, (i) => setState(() => _e = i), CoresRenova.apagado)),
          const Divider(height: 2, thickness: 2, color: Colors.white24),
          Expanded(child: _metade('SAÍDA', widget.saida, _s, (i) => setState(() => _s = i), CoresRenova.laranja)),
        ]),
      );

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
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(999)),
            child: Text(
              fotos.isEmpty ? rotulo : '$rotulo · ${atual + 1}/${fotos.length}${_legenda(fotos[atual])}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ),
      ]);

  String _legenda(FotoSalva f) => f.marcacao == null ? '' : ' · ${f.marcacao}';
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
