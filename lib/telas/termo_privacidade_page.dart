import 'package:flutter/material.dart';

import '../dados/termo_privacidade.dart';
import 'ui.dart';

/// Termo de privacidade: ler e aceitar. "Ler depois" fecha, e a tela volta na próxima abertura do app.
class TermoPrivacidadePage extends StatefulWidget {
  final TermoPrivacidade termo;

  /// Trocado nos testes (padrão: [TermoPrivacidade.aceitar]).
  final Future<void> Function()? aoAceitar;

  const TermoPrivacidadePage({super.key, required this.termo, this.aoAceitar});

  @override
  State<TermoPrivacidadePage> createState() => _TermoPrivacidadePageState();
}

class _TermoPrivacidadePageState extends State<TermoPrivacidadePage> {
  bool _li = false, _enviando = false;
  String? _erro;

  Future<void> _aceitar() async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      await (widget.aoAceitar ?? widget.termo.aceitar)();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _erro = 'Não consegui registrar agora. Confira a internet e tente de novo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Cabecalho(titulo: widget.termo.titulo),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Text(widget.termo.texto, style: const TextStyle(fontSize: 16, height: 1.45)),
              ),
            ),
          ]),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_erro != null) Text(_erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              CheckboxListTile(
                value: _li,
                onChanged: _enviando ? null : (v) => setState(() => _li = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text('Li e aceito'),
              ),
              FilledButton(onPressed: _li && !_enviando ? _aceitar : null, child: const Text('Continuar')),
              TextButton(onPressed: _enviando ? null : () => Navigator.maybePop(context), child: const Text('Ler depois')),
            ]),
          ),
        ),
      );
}
