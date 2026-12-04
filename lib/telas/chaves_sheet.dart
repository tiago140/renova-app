import 'dart:async';

import 'package:flutter/material.dart';

import '../dominio/modelos.dart';
import '../tema.dart';
import 'ui.dart';

class RespostaChaves {
  final bool comChaves;
  final int quantidade;
  final String descricao;
  final String motivo;

  /// Onde as chaves ficaram (só com chaves).
  final String local;

  const RespostaChaves({
    required this.comChaves,
    this.quantidade = 0,
    this.descricao = '',
    this.motivo = '',
    this.local = '',
  });

  /// O que ainda falta com estas respostas e [fotos] das chaves (vazio = pronto).
  List<FaltaChaves> faltas(int fotos) => faltasDasChaves(
        comChaves: comChaves,
        quantidade: quantidade,
        fotos: fotos,
        local: local,
        motivo: motivo,
      );
}

/// Chaves num lugar só (pedidas em toda vistoria): com chaves (quantidade, foto
/// e onde estão; a descrição é opcional) ou sem chaves com o motivo. Sem isso
/// a vistoria não é concluída. O botão sempre salva o que já foi respondido
/// (o que falta aparece logo acima dele); "Voltar" fecha sem salvar.
/// [abrirFotos] abre a câmera das chaves e devolve quantas fotos existem.
class ChavesSheet extends StatefulWidget {
  final bool? comChaves;
  final int quantidade;
  final String descricao;
  final String motivo;
  final String local;
  final Future<int> Function() abrirFotos;
  final int fotos;

  /// Chaves pela foto (03/12/2026): a Nova conta as chaves nas fotos. Nulo = sem a Nova (offline/sem login).
  final Future<({int quantidade, String descricao})?> Function()? contarPelaFoto;

  /// Saída: como estavam na entrada ("4 · simples e tetra"). Nulo = não mostra.
  final String? naEntrada;

  /// Texto do botão quando tudo está respondido.
  final String rotuloConfirmar;

  const ChavesSheet({
    super.key,
    this.comChaves,
    this.quantidade = 0,
    this.descricao = '',
    this.motivo = '',
    this.local = '',
    required this.abrirFotos,
    this.fotos = 0,
    this.contarPelaFoto,
    this.naEntrada,
    this.rotuloConfirmar = 'Confirmar',
  });

  @override
  State<ChavesSheet> createState() => _ChavesSheetState();
}

class _ChavesSheetState extends State<ChavesSheet> {
  static const _motivos = [
    'Fechadura eletrônica com senha',
    'Fechadura com biometria',
    ...locaisChaves,
  ];

  late bool? _com = widget.comChaves;
  // Começa em 0 quando não foi informada: o vistoriador conta as chaves.
  late int _qtd = widget.quantidade < 0 ? 0 : widget.quantidade;
  late final _descricao = TextEditingController(text: widget.descricao);
  late final _motivo = TextEditingController(text: widget.motivo);
  late final _local = TextEditingController(text: widget.local);
  late int _fotos = widget.fotos;

  /// O que a Nova contou na foto (nulo = não contou ainda ou não deu para contar).
  ({int quantidade, String descricao})? _nova;
  bool _contando = false;

  Future<void> _contar() async {
    final f = widget.contarPelaFoto;
    if (f == null || _fotos == 0) return;
    setState(() => _contando = true);
    final r = await f();
    if (!mounted) return;
    setState(() {
      _contando = false;
      _nova = r;
      // Ainda não contou: entra o número da Nova (o vistoriador confere). Já contou e deu diferente: só avisa.
      if (r != null && _qtd == 0) {
        _qtd = r.quantidade;
        if (_descricao.text.trim().isEmpty) _descricao.text = r.descricao;
      }
    });
  }

  @override
  void dispose() {
    _descricao.dispose();
    _motivo.dispose();
    _local.dispose();
    super.dispose();
  }

  List<FaltaChaves> get _faltas => faltasDasChaves(
        comChaves: _com,
        quantidade: _qtd,
        fotos: _fotos,
        local: _local.text,
        motivo: _motivo.text,
      );

  RespostaChaves _resposta(bool com) => RespostaChaves(
        comChaves: com,
        quantidade: com ? _qtd : 0,
        descricao: _descricao.text.trim(),
        motivo: com ? '' : _motivo.text.trim(),
        local: com ? _local.text.trim() : '',
      );

  /// Chips de um toque (o selecionado é o que está escrito) + campo livre.
  Widget _escolhas(List<String> opcoes, TextEditingController c, String dica) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in opcoes)
            ChoiceChip(
              label: Text(o),
              selected: c.text.trim() == o,
              showCheckmark: false,
              onSelected: (_) => setState(() => c.text = o),
            ),
        ]),
        const SizedBox(height: 10),
        TextField(
          controller: c,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: dica),
          onChanged: (_) => setState(() {}),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final com = _com;
    final faltas = _faltas;
    return Padding(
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
            Text('Obrigatório para concluir. Com chaves: quantidade, foto e com quem estão. Sem chaves: marque "Sem chaves" e diga o motivo.',
                style: TextStyle(color: CoresRenova.apagado)),
            if (widget.naEntrada case final entrada?) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Icon(Icons.compare_arrows_rounded, size: 16, color: CoresRenova.azul),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Na entrada: $entrada',
                        style: TextStyle(fontSize: 12.5, color: CoresRenova.azul, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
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
                      avatar: Icon(icone, size: 18, color: com == valor ? Colors.white : CoresRenova.tinta),
                      label: SizedBox(width: double.infinity, child: Text(rotulo, textAlign: TextAlign.center)),
                      selected: com == valor,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _com = valor),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            if (com == true) ...[
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Quantidade', style: TextStyle(fontWeight: FontWeight.w600)),
                    if (_qtd == 0)
                      Text('Conte as chaves (e controles, tags)',
                          style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                  ]),
                ),
                IconButton(
                    onPressed: _qtd > 0 ? () => setState(() => _qtd--) : null,
                    icon: const Icon(Icons.remove_circle_outline)),
                Text('$_qtd', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                IconButton(onPressed: () => setState(() => _qtd++), icon: const Icon(Icons.add_circle_outline)),
              ]),
              TextField(
                controller: _descricao,
                decoration: const InputDecoration(hintText: 'Ex.: chaves simples, tetra, controle do portão, tag'),
                onChanged: (_) => setState(() {}),
              ),
              // "cinco simples" com a quantidade em 1: o laudo sairia contraditório — corrige com um toque
              if (quantidadeChavesSugerida(_qtd, _descricao.text) case final n?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: CoresRenova.laranja),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('A descrição fala em $n ${n == 1 ? 'chave' : 'chaves'} e a quantidade está em $_qtd.',
                          style: TextStyle(fontSize: 12.5, color: CoresRenova.tinta)),
                    ),
                    TextButton(onPressed: () => setState(() => _qtd = n), child: Text('Usar $n')),
                  ]),
                ),
              if (_contando)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('A Nova está contando as chaves na foto…',
                      style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
                )
              else if (_nova case final r? when r.quantidade != _qtd)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Icon(Icons.auto_awesome_rounded, size: 18, color: CoresRenova.laranja),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('A Nova contou ${r.quantidade} na foto e a quantidade está em $_qtd.',
                          style: TextStyle(fontSize: 12.5, color: CoresRenova.tinta)),
                    ),
                    TextButton(onPressed: () => setState(() => _qtd = r.quantidade), child: Text('Usar ${r.quantidade}')),
                  ]),
                )
              else if (_nova != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('A Nova conferiu: ${_nova!.quantidade} na foto.',
                      style: TextStyle(fontSize: 12.5, color: CoresRenova.ok)),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final antes = _fotos;
                  final n = await widget.abrirFotos();
                  if (!mounted) return;
                  setState(() => _fotos = n);
                  if (n > antes) unawaited(_contar());
                },
                icon: Icon(_fotos > 0 ? Icons.check_circle_rounded : Icons.photo_camera_rounded,
                    color: _fotos > 0 ? CoresRenova.ok : CoresRenova.laranja),
                label: Text(_fotos > 0 ? '$_fotos ${_fotos == 1 ? 'foto' : 'fotos'} das chaves' : 'Fotografar as chaves'),
              ),
              const SizedBox(height: 16),
              const Rotulo('Com quem estão as chaves'),
              _escolhas(locaisChaves, _local, 'Ou escreva à vontade (ex.: com o zelador, no cofre)'),
            ],
            if (com == false) ...[
              const Rotulo('Motivo'),
              // Quem contou e fotografou as chaves marca "Com chaves" (e diz onde ficaram).
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Teve as chaves na mão? Marque "Com chaves" e diga onde ficaram.',
                    style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
              ),
              _escolhas(_motivos, _motivo, 'Ou escreva à vontade'),
            ],
            if (com != null && faltas.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(children: [
                Icon(Icons.error_outline_rounded, size: 18, color: CoresRenova.pendente),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(resumoFaltaChaves(faltas),
                      style: TextStyle(color: CoresRenova.pendente, fontWeight: FontWeight.w600)),
                ),
              ]),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: com == null ? null : () => Navigator.pop(context, _resposta(com)),
              child: Text(com == null
                  ? 'Escolha com ou sem chaves'
                  : (faltas.isEmpty ? widget.rotuloConfirmar : 'Salvar o que já tem')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Voltar sem salvar'),
            ),
          ]),
        ),
      ),
    );
  }
}
