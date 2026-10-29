import 'package:flutter/material.dart';

import '../tema.dart';
import 'ui.dart';

class RespostaChaves {
  final bool comChaves;
  final int quantidade;
  final String descricao;
  final String motivo;

  /// O vistoriador pulou as chaves agora (fica como pendência para a revisão).
  final bool pulada;

  const RespostaChaves({required this.comChaves, this.quantidade = 0, this.descricao = '', this.motivo = '', this.pulada = false});

  static const pular = RespostaChaves(comChaves: false, pulada: true);
}

/// Chaves (pedidas em toda vistoria): com chaves (quantidade, descrição e
/// fotos) ou sem chaves com o motivo. Nada trava: dá para confirmar sem a foto
/// ou sem o motivo, ou pular — o que faltou fica para a revisão no painel. [abrirFotos] abre a câmera das chaves e
/// devolve quantas fotos existem.
class ChavesSheet extends StatefulWidget {
  final bool? comChaves;
  final int quantidade;
  final String descricao;
  final String motivo;
  final Future<int> Function() abrirFotos;
  final int fotos;

  const ChavesSheet({
    super.key,
    this.comChaves,
    this.quantidade = 0,
    this.descricao = '',
    this.motivo = '',
    required this.abrirFotos,
    this.fotos = 0,
  });

  @override
  State<ChavesSheet> createState() => _ChavesSheetState();
}

class _ChavesSheetState extends State<ChavesSheet> {
  static const _motivos = [
    'Fechadura eletrônica com senha',
    'Fechadura com biometria',
    'Chaves com a portaria/zelador',
    'Chaves ficaram com a imobiliária',
    'Chaves ficaram com o proprietário',
  ];

  late bool? _com = widget.comChaves;
  late int _qtd = widget.quantidade == 0 ? 1 : widget.quantidade;
  late final _descricao = TextEditingController(text: widget.descricao);
  late final _motivo = TextEditingController(text: widget.motivo);
  late int _fotos = widget.fotos;

  @override
  void dispose() {
    _descricao.dispose();
    _motivo.dispose();
    super.dispose();
  }

  /// Tudo respondido (com foto, ou com o motivo).
  bool get _completo => _com == true ? _fotos > 0 : (_com == false && _motivo.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              const Row(children: [
                Icon(Icons.key_rounded, color: CoresRenova.laranja),
                SizedBox(width: 8),
                Text('Chaves do imóvel', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ]),
              Text('Responda se puder: com chaves (e a foto) ou sem chaves (e o motivo).',
                  style: TextStyle(color: CoresRenova.apagado)),
              const SizedBox(height: 14),
              Row(children: [
                for (final (valor, rotulo, icone) in [
                  (true, 'Com chaves', Icons.vpn_key_rounded),
                  (false, 'Sem chaves', Icons.no_encryption_gmailerrorred_rounded),
                ])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: valor ? 8 : 0),
                      child: ChoiceChip(
                        avatar: Icon(icone, size: 18, color: _com == valor ? Colors.white : CoresRenova.tinta),
                        label: SizedBox(width: double.infinity, child: Text(rotulo, textAlign: TextAlign.center)),
                        selected: _com == valor,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _com = valor),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              if (_com == true) ...[
                Row(children: [
                  const Expanded(child: Text('Quantidade', style: TextStyle(fontWeight: FontWeight.w600))),
                  IconButton(
                      onPressed: _qtd > 1 ? () => setState(() => _qtd--) : null, icon: const Icon(Icons.remove_circle_outline)),
                  Text('$_qtd', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  IconButton(onPressed: () => setState(() => _qtd++), icon: const Icon(Icons.add_circle_outline)),
                ]),
                TextField(
                  controller: _descricao,
                  decoration: const InputDecoration(hintText: 'Ex.: chaves simples, tetra, controle do portão, tag'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final n = await widget.abrirFotos();
                    if (mounted) setState(() => _fotos = n);
                  },
                  icon: Icon(_fotos > 0 ? Icons.check_circle_rounded : Icons.photo_camera_rounded,
                      color: _fotos > 0 ? CoresRenova.ok : CoresRenova.laranja),
                  label: Text(_fotos > 0 ? '$_fotos fotos das chaves' : 'Fotografar as chaves'),
                ),
              ],
              if (_com == false) ...[
                const Rotulo('Motivo'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in _motivos)
                    ChoiceChip(
                      label: Text(m),
                      selected: _motivo.text == m,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _motivo.text = m),
                    ),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: _motivo,
                  decoration: const InputDecoration(hintText: 'Ou escreva o motivo'),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _com != null
                    ? () => Navigator.pop(
                          context,
                          RespostaChaves(
                            comChaves: _com!,
                            quantidade: _com! ? _qtd : 0,
                            descricao: _descricao.text.trim(),
                            motivo: _com! ? '' : _motivo.text.trim(),
                          ),
                        )
                    : null,
                child: Text(_com == null
                    ? 'Escolha com ou sem chaves'
                    : (_completo ? 'Confirmar' : (_com! ? 'Confirmar sem foto' : 'Confirmar sem motivo'))),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, RespostaChaves.pular),
                child: const Text('Pular por agora (concluir assim mesmo)'),
              ),
            ]),
          ),
        ),
      );
}
