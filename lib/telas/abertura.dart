import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema.dart';

/// Tela de abertura do Renova: aparece logo ao abrir o app (antes do login e da agenda).
/// O logo entra, e as três palavras da marca surgem uma a uma: Entender · Inovar · Para servir.
/// Toque para pular; sozinha, passa em ~6,5 s (logo devagar, depois as palavras).
///
/// Fica por cima de todas as telas (o app a coloca acima do Navigator), então nada que
/// abra sozinho no começo (ex.: "Preparar o celular") consegue escondê-la.
class Abertura extends StatefulWidget {
  final Widget child;

  /// Trocado nos testes (sem espera).
  final Duration duracao;

  /// Chamado quando a abertura termina (sozinha ou com o toque): o app usa para abrir o login logo de cara.
  /// Se devolver um Future (ex.: o login), [Abertura.concluida] só termina quando ele terminar.
  final FutureOr<void> Function(BuildContext context)? aoPassar;

  /// Termina quando a abertura saiu da tela e o que veio logo depois dela (o login) foi fechado.
  /// Quem quer abrir algo sozinho no começo (ex.: "Preparar o celular") espera por aqui.
  static Future<void> get concluida => _concluida.future;

  const Abertura({super.key, required this.child, this.aoPassar, this.duracao = const Duration(milliseconds: 6500)});

  @override
  State<Abertura> createState() => _AberturaState();
}

/// Só uma vez por abertura do app (não volta ao trocar de tela ou de tema).
bool _jaMostrada = false;
final Completer<void> _concluida = Completer<void>();

void _concluir() {
  if (!_concluida.isCompleted) _concluida.complete();
}

class _AberturaState extends State<Abertura> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duracao);
  bool _mostrando = !_jaMostrada;
  Timer? _fim;

  static const _palavras = ['Entender', 'Inovar', 'Para servir'];

  @override
  void initState() {
    super.initState();
    if (!_mostrando) {
      _concluir();
      return;
    }
    _c.forward();
    _fim = Timer(widget.duracao + const Duration(milliseconds: 600), _passar);
  }

  Future<void> _passar() async {
    if (!mounted || !_mostrando) return;
    _jaMostrada = true;
    _fim?.cancel();
    setState(() => _mostrando = false);
    try {
      await widget.aoPassar?.call(context);
    } catch (_) {
      // Nada a fazer: o importante é liberar quem espera a abertura.
    }
    _concluir();
  }

  @override
  void dispose() {
    _fim?.cancel();
    _c.dispose();
    super.dispose();
  }

  /// Janela [ini, fim] da animação (0–1) vira progresso 0–1 com suavização.
  double _etapa(double ini, double fim, [Curve curva = Curves.easeOutCubic]) =>
      curva.transform(((_c.value - ini) / (fim - ini)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    // A estrutura não muda quando a abertura sai: o app por baixo (e as telas já abertas) não é recriado.
    return Stack(textDirection: TextDirection.ltr, children: [
      Positioned.fill(child: widget.child),
      if (_mostrando)
        Positioned.fill(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final saida = 1 - _etapa(0.92, 1.0, Curves.easeIn);
            return IgnorePointer(
              ignoring: saida < 0.05,
              child: Opacity(
                opacity: saida,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _passar,
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle.light,
                    child: _fundo(context),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }

  Widget _fundo(BuildContext context) {
    final logo = _etapa(0.0, 0.32, Curves.easeInOutCubic);
    final linha = _etapa(0.26, 0.40);
    return Material(
      color: CoresRenova.marinho,
      child: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 1.15,
            colors: [CoresRenova.marinho2, CoresRenova.marinho],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            const Spacer(flex: 3),
            // Logo: entra de baixo com um leve crescimento.
            Opacity(
              opacity: logo,
              child: Transform.translate(
                offset: Offset(0, 24 * (1 - logo)),
                child: Transform.scale(
                  scale: 0.86 + 0.14 * logo,
                  child: Image.asset('assets/logo_renova_branco.png', height: 150, filterQuality: FilterQuality.high),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Opacity(
              opacity: logo,
              child: const Text('Renova',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 1)),
            ),
            const SizedBox(height: 4),
            Opacity(
              opacity: linha,
              child: Text('VISTORIAS',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.6), letterSpacing: 6)),
            ),
            const Spacer(flex: 2),
            // As três palavras, uma a uma; a última em laranja.
            for (var i = 0; i < _palavras.length; i++) _palavra(i),
            const Spacer(flex: 3),
            Opacity(
              opacity: _etapa(0.75, 0.9),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Text('Toque para entrar', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.45))),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _palavra(int i) {
    final ini = 0.38 + i * 0.16;
    final t = _etapa(ini, ini + 0.14);
    final ultima = i == _palavras.length - 1;
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - t)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Text(
            _palavras[i],
            style: TextStyle(
              fontSize: ultima ? 30 : 28,
              fontWeight: ultima ? FontWeight.w800 : FontWeight.w600,
              color: ultima ? CoresRenova.laranja : Colors.white,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
