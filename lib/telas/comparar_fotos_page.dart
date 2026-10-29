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
            onPageChanged: aoMudar,
            itemBuilder: (_, i) => InteractiveViewer(
              maxScale: 5,
              child: Center(
                child: ImagemFoto(fotos[i], fit: BoxFit.contain),
              ),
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
