import 'package:flutter/material.dart';

import '../dados/escolha_camera.dart';
import '../dados/limpeza_local.dart';
import '../dados/preferencias.dart';
import '../dominio/limpeza.dart';
import '../tema.dart';

/// Perfil › Tema: igual ao do celular, claro ou escuro (as três opções do iPhone).
class OpcaoTemaPerfil extends StatelessWidget {
  const OpcaoTemaPerfil({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Aparencia.instancia,
        builder: (context, _) => ListTile(
          leading: const Icon(Icons.dark_mode_rounded),
          title: const Text('Tema'),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SegmentedButton<TemaApp>(
                showSelectedIcon: false,
                segments: [
                  for (final t in TemaApp.values)
                    ButtonSegment(value: t, label: Text(rotuloTema(t), maxLines: 1, softWrap: false)),
                ],
                selected: {Aparencia.instancia.tema},
                onSelectionChanged: (v) => Aparencia.instancia.tema = v.first,
              ),
              const SizedBox(height: 6),
              Text('Auto: igual ao do celular', style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            ]),
          ),
        ),
      );
}

/// Perfil › Câmera: automática, do celular ou do Renova.
class OpcaoCameraPerfil extends StatelessWidget {
  const OpcaoCameraPerfil({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: EscolhaCamera.instancia,
        builder: (context, _) {
          final e = EscolhaCamera.instancia;
          return ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('Câmera'),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SegmentedButton<ModoCamera>(
                  showSelectedIcon: false,
                  segments: [
                    for (final m in [ModoCamera.automatico, ModoCamera.celular, ModoCamera.app])
                      ButtonSegment(value: m, label: Text(rotuloModoCamera(m), maxLines: 1, softWrap: false)),
                  ],
                  selected: {e.modo},
                  onSelectionChanged: (v) => e.modo = v.first,
                ),
                const SizedBox(height: 6),
                FutureBuilder<CameraEscolhida>(
                  future: e.decidir(),
                  builder: (_, r) => Text(e.explicacao(r.data ?? CameraEscolhida.celular),
                      style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
                ),
              ]),
            ),
          );
        },
      );
}

/// Perfil › "Espaço usado no celular: X MB" e o botão "Liberar espaço"
/// (só vistorias confirmadas e liberadas no painel; pede confirmação).
class EspacoCelularPerfil extends StatefulWidget {
  /// Nos testes/prints: limpeza própria (sem a do app).
  final LimpezaLocal? limpeza;

  const EspacoCelularPerfil({super.key, this.limpeza});

  @override
  State<EspacoCelularPerfil> createState() => _EspacoCelularPerfilState();
}

class _EspacoCelularPerfilState extends State<EspacoCelularPerfil> {
  bool _liberando = false;

  LimpezaLocal? get _l => widget.limpeza ?? LimpezaLocal.instancia;

  @override
  void initState() {
    super.initState();
    _l?.medirEspaco();
  }

  Future<void> _liberar() async {
    final l = _l;
    if (l == null || _liberando) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.cleaning_services_rounded, color: CoresRenova.laranja, size: 36),
        title: const Text('Liberar espaço?'),
        content: const Text('Saem do celular só as vistorias que o escritório já liberou e que estão 100% '
            'confirmadas na nuvem (fotos e dados). Nada pendente é apagado. '
            'Elas continuam no painel e podem ser baixadas de novo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Liberar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _liberando = true);
    final r = await l.limpar(manual: true);
    if (!mounted) return;
    setState(() => _liberando = false);
    final faltam = r.naoConfirmadas == 0
        ? ''
        : ' ${r.naoConfirmadas} ${r.naoConfirmadas == 1 ? 'foto ainda não confirmada fica' : 'fotos ainda não confirmadas ficam'} no celular.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(r.bytes == 0
            ? 'Nada para liberar agora (precisa de internet e de vistorias liberadas pelo escritório).$faltam'
            : 'Liberados ${formatarEspaco(r.bytes)}: ${r.vistorias == 1 ? '1 vistoria' : '${r.vistorias} vistorias'} '
                'já seguras na nuvem.$faltam')));
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return ValueListenableBuilder<int?>(
      valueListenable: l?.espaco ?? ValueNotifier<int?>(null),
      builder: (context, bytes, _) => ListTile(
        leading: const Icon(Icons.sd_storage_rounded),
        title: Text('Espaço usado no celular: ${bytes == null ? '…' : formatarEspaco(bytes)}'),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Fotos ficam só na pasta do app (nunca na galeria), protegidas pelo bloqueio do celular. Uma vistoria '
                'sai do celular sozinha $diasLimpezaPadrao ${diasLimpezaPadrao == 1 ? 'dia' : 'dias'} depois de liberada '
                'pelo escritório, com tudo confirmado na nuvem.',
                style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: l == null || _liberando ? null : _liberar,
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 42)),
              icon: _liberando
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.cleaning_services_rounded, size: 18),
              label: Text(_liberando ? 'Liberando…' : 'Liberar espaço'),
            ),
          ]),
        ),
      ),
    );
  }
}
