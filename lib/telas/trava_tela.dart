import 'dart:async';

import 'package:flutter/material.dart';

import '../dados/retorno_camera.dart';
import '../dados/trava_app.dart';
import '../tema.dart';

/// Cobre o app inteiro enquanto a trava pede o bloqueio do celular (ou um bloqueio de tela).
/// O que está por baixo continua vivo (envio de fotos, câmera recuperada); só não aparece.
class TravaTela extends StatefulWidget {
  final Widget child;
  final TravaApp? trava;

  const TravaTela({super.key, required this.child, this.trava});

  @override
  State<TravaTela> createState() => _TravaTelaState();
}

class _TravaTelaState extends State<TravaTela> {
  TravaApp get _t => widget.trava ?? TravaApp.instancia;
  EstadoTrava? _anterior;

  @override
  void initState() {
    super.initState();
    _t.estado.addListener(_aoMudar);
    _aoMudar();
  }

  @override
  void dispose() {
    _t.estado.removeListener(_aoMudar);
    super.dispose();
  }

  void _aoMudar() {
    final agora = _t.estado.value;
    // Acabou de travar: já abre a digital/PIN, sem precisar tocar.
    if (agora == EstadoTrava.bloqueada && _anterior != EstadoTrava.bloqueada) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _t.estado.value == EstadoTrava.bloqueada) unawaited(_t.desbloquear());
      });
    }
    _anterior = agora;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final e = _t.estado.value;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Por baixo: o app (sem toques nem leitor de tela enquanto travado).
        ExcludeSemantics(
          excluding: e != EstadoTrava.livre,
          child: AbsorbPointer(absorbing: e != EstadoTrava.livre, child: widget.child),
        ),
        if (e != EstadoTrava.livre) _Capa(estado: e, trava: _t),
      ],
    );
  }
}

class _Capa extends StatelessWidget {
  final EstadoTrava estado;
  final TravaApp trava;

  const _Capa({required this.estado, required this.trava});

  @override
  Widget build(BuildContext context) {
    final semBloqueio = estado == EstadoTrava.semBloqueioTela;
    const branco = Colors.white;
    return Material(
      color: CoresRenova.marinho,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            children: [
              const Spacer(),
              Image.asset('assets/logo_renova_branco.png', height: 56, errorBuilder: (_, _, _) => const SizedBox()),
              const SizedBox(height: 36),
              Icon(semBloqueio ? Icons.phonelink_lock : Icons.lock_outline, color: branco, size: 44),
              const SizedBox(height: 16),
              Text(
                semBloqueio ? 'Coloque um bloqueio de tela no celular' : 'App protegido',
                textAlign: TextAlign.center,
                style: const TextStyle(color: branco, fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                semBloqueio
                    ? 'As fotos e os dados das vistorias ficam guardados no celular. Sem um PIN, padrão, senha ou '
                        'digital, qualquer pessoa que pegar o aparelho vê tudo — e o Android não criptografa a pasta do app.\n\n'
                        'Crie o bloqueio nas configurações e volte aqui. Nada do que você já fez se perde.'
                    : 'Use a digital, o rosto ou o PIN do celular para ver as vistorias.',
                textAlign: TextAlign.center,
                style: TextStyle(color: branco.withValues(alpha: 0.85), fontSize: 14.5, height: 1.4),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: branco,
                    foregroundColor: CoresRenova.marinho,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: Icon(semBloqueio ? Icons.settings : Icons.fingerprint),
                  label: Text(semBloqueio ? 'Abrir configurações de bloqueio' : 'Desbloquear',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  onPressed: () {
                    if (semBloqueio) {
                      trava.saindoParaOutroApp();
                      unawaited(Aparelho.abrirConfigBloqueio());
                    } else {
                      unawaited(trava.desbloquear());
                    }
                  },
                ),
              ),
              if (semBloqueio) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    if (await Aparelho.temBloqueioTela()) {
                      trava.estado.value = EstadoTrava.bloqueada;
                    }
                  },
                  child: const Text('Já criei o bloqueio', style: TextStyle(color: branco)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
