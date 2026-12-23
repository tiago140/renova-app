import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/banco.dart';
import '../dados/fila_envio.dart';
import '../dados/relatorio_erros.dart';
import '../dados/retorno_camera.dart';
import '../dados/trava_app.dart';
import '../dados/versao_minima.dart';
import '../dominio/modelos.dart';
import '../tema.dart';

const _loja = 'https://play.google.com/store/apps/details?id=br.com.renovavistoria.renova_vistoria';

/// Ao abrir o app (e ao voltar para ele), confere sozinho a Play Store. Versão nova: abre a atualização em tela cheia e
/// só libera o app depois. Sem internet ou sem resposta da Play, o app abre normalmente: não pode parar o vistoriador.
class AtualizacaoObrigatoria extends StatefulWidget {
  final Banco banco;
  final Widget child;

  const AtualizacaoObrigatoria({super.key, required this.banco, required this.child});

  @override
  State<AtualizacaoObrigatoria> createState() => _AtualizacaoObrigatoriaState();
}

class _AtualizacaoObrigatoriaState extends State<AtualizacaoObrigatoria> with WidgetsBindingObserver {
  static const _intervalo = Duration(minutes: 30);
  AoAbrir _acao = AoAbrir.seguir;
  bool _ocupado = false;
  DateTime? _ultima;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_conferir());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final u = _ultima;
    // Segurando a tela: confere a cada volta (pode ter atualizado pela loja). Senão, no máximo a cada 30 min.
    if (_acao == AoAbrir.seguir && u != null && DateTime.now().difference(u) < _intervalo) return;
    unawaited(_conferir());
  }

  Future<void> _conferir() async {
    if (kIsWeb || !Platform.isAndroid || _ocupado || VersaoMinima.minhaVersao == null) return;
    _ocupado = true;
    _ultima = DateTime.now();
    try {
      await VersaoMinima.atualizar();
      final play = await Aparelho.conferirAtualizacao().timeout(const Duration(seconds: 10), onTimeout: () => (estado: 'sem_play', versao: 0));
      final vistorias = await widget.banco.vistorias();
      await FilaEnvio.preparar(widget.banco.db);
      final pendentes = (await FilaEnvio(widget.banco.db).arquivosPendentes()) + (await FilaEnvio(widget.banco.db).dadosPendentes());
      final acao = decidirAoAbrir(
        play: play.estado,
        abaixoDaMinima: VersaoMinima.abaixoDaMinima,
        vistoriaEmAndamento: vistorias.any((v) => v.status == StatusVistoria.emAndamento && vistoriaDeHoje(v.inicio, DateTime.now())),
        algoPorEnviar: pendentes > 0,
        ligado: VersaoMinima.atualizarAoAbrir,
      );
      if (mounted) setState(() => _acao = acao);
      if (acao == AoAbrir.atualizarPelaPlay) await _pelaPlay();
    } catch (e, p) {
      RelatorioErros.instancia.registrar(e, p, origem: 'atualizacao');
    } finally {
      _ocupado = false;
    }
  }

  Future<void> _pelaPlay() async {
    // Primeiro a digital/PIN do app: as duas telas do sistema não podem abrir juntas.
    for (var i = 0; i < 240 && TravaApp.instancia.estado.value != EstadoTrava.livre; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
    }
    TravaApp.instancia.saindoParaOutroApp();
    await Aparelho.atualizarPelaPlay(); // deu certo: a Play instala e reabre o app; recusou: a tela continua aqui
  }

  Future<void> _tocar() async {
    if (_acao == AoAbrir.atualizarPelaPlay) return _pelaPlay();
    TravaApp.instancia.saindoParaOutroApp();
    await launchUrl(Uri.parse(_loja), mode: LaunchMode.externalApplication).catchError((_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final segura = _acao != AoAbrir.seguir;
    return Stack(fit: StackFit.expand, children: [
      ExcludeSemantics(excluding: segura, child: AbsorbPointer(absorbing: segura, child: widget.child)),
      if (segura)
        Material(
          color: CoresRenova.fundo,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(28),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.system_update_rounded, size: 52, color: CoresRenova.laranja),
                  const SizedBox(height: 16),
                  Text('Atualize para continuar',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
                  const SizedBox(height: 8),
                  Text('Há uma versão nova do Renova Vistoria. Suas vistorias continuam guardadas.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: CoresRenova.apagado)),
                  const SizedBox(height: 24),
                  SizedBox(width: double.infinity, child: FilledButton(onPressed: _tocar, child: const Text('Atualizar agora'))),
                ]),
            ),
          ),
        ),
    ]);
  }
}
