import 'package:flutter/material.dart';

import '../dados/assinatura.dart';
import '../tema.dart';

/// Cadastro da assinatura do vistoriador: desenha com o dedo, aceita o termo e salva.
/// Fecha com `true` quando salvou.
class AssinaturaPage extends StatefulWidget {
  const AssinaturaPage({super.key});

  @override
  State<AssinaturaPage> createState() => _AssinaturaPageState();
}

class _AssinaturaPageState extends State<AssinaturaPage> {
  /// Traços em coordenadas de 0 a 1 dentro do quadro (proporção 3:1).
  final List<List<Offset>> _tracos = [];
  bool _aceito = false;
  bool _salvando = false;

  int get _pontos => _tracos.fold(0, (n, t) => n + t.length);

  Offset _normalizar(Offset p, Size tamanho) => Offset(
        (p.dx / tamanho.width).clamp(0.0, 1.0),
        (p.dy / tamanho.height).clamp(0.0, 1.0),
      );

  Future<void> _salvar() async {
    if (_salvando) return;
    setState(() => _salvando = true);
    try {
      final tracos = [
        for (final t in _tracos)
          [
            for (final p in t) [double.parse(p.dx.toStringAsFixed(3)), double.parse(p.dy.toStringAsFixed(3))],
          ],
      ];
      await Assinatura.cadastrar(tracos);
      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pronto = _pontos >= 12 && _aceito && !_salvando;
    return Scaffold(
      appBar: AppBar(title: const Text('Sua assinatura')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Desenhe a sua assinatura com o dedo. Você faz isso uma vez só: nas próximas vistorias, basta confirmar '
              '"Assinar e concluir".',
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 14),
            AspectRatio(
              aspectRatio: 3,
              child: LayoutBuilder(
                builder: (context, caixa) {
                  final tamanho = Size(caixa.maxWidth, caixa.maxHeight);
                  return GestureDetector(
                    onPanStart: (d) => setState(() => _tracos.add([_normalizar(d.localPosition, tamanho)])),
                    onPanUpdate: (d) => setState(() => _tracos.last.add(_normalizar(d.localPosition, tamanho))),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.black26),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: CustomPaint(painter: _PintorAssinatura(_tracos), size: tamanho),
                    ),
                  );
                },
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _tracos.isEmpty || _salvando ? null : () => setState(_tracos.clear),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Limpar e desenhar de novo'),
              ),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _aceito,
              onChanged: _salvando ? null : (v) => setState(() => _aceito = v ?? false),
              title: const Text(Assinatura.termo, style: TextStyle(fontSize: 13.5)),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: pronto ? _salvar : null,
              icon: _salvando
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check_rounded),
              label: Text(_salvando ? 'Salvando…' : 'Salvar assinatura'),
            ),
            if (_pontos > 0 && _pontos < 12)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Assine por inteiro, ocupando bem o quadro.', style: TextStyle(color: CoresRenova.aviso)),
              ),
          ],
        ),
      ),
    );
  }
}

class _PintorAssinatura extends CustomPainter {
  _PintorAssinatura(this.tracos);

  final List<List<Offset>> tracos;

  @override
  void paint(Canvas canvas, Size size) {
    final tinta = Paint()
      ..color = const Color(0xFF14233F)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final t in tracos) {
      if (t.isEmpty) continue;
      final caminho = Path()..moveTo(t.first.dx * size.width, t.first.dy * size.height);
      for (final p in t.skip(1)) {
        caminho.lineTo(p.dx * size.width, p.dy * size.height);
      }
      if (t.length == 1) caminho.lineTo(t.first.dx * size.width + 0.5, t.first.dy * size.height);
      canvas.drawPath(caminho, tinta);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorAssinatura oldDelegate) => true;
}
