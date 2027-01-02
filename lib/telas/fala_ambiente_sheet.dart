// Fala livre: fala o ambiente, confere item por item e aplica. O desenho segue o do iPhone (Tiago, 01/01/2027).
import 'dart:async';

import 'package:flutter/material.dart';

import '../dados/banco.dart';
import '../dados/desfazer.dart';
import '../dados/ia_remota.dart';
import '../dominio/fala_ambiente.dart';
import '../dominio/modelos.dart';
import '../tema.dart';

/// Índice a partir de `itens.length` = item novo, com o nome em `novos`.
typedef FalaSeparada = ({Map<int, String> porItem, String sobra, List<String> novos});

/// Abre a fala do ambiente e SOMA o texto conferido ao que cada item já tinha (nunca apaga), com desfazer.
/// Devolve quantos itens receberam texto (0 = nada mudou).
Future<int> falarAmbiente(BuildContext context,
    {required Banco banco,
    required String vistoriaId,
    required String ambiente,
    required List<Item> itens,
    required String tipoVistoria}) async {
  if (itens.isEmpty) return 0;
  final r = await showModalBottomSheet<FalaSeparada>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FalaAmbienteSheet(ambiente: ambiente, itens: [for (final i in itens) i.nome], tipoVistoria: tipoVistoria),
  );
  if (r == null || r.porItem.isEmpty) return 0;
  final antes = [for (final k in r.porItem.keys) if (k < itens.length) itens[k].id];
  // O item que o ambiente não tinha é criado agora; desfazer apaga.
  final ids = <int, String>{};
  final nomes = [...itens.map((i) => i.nome), ...r.novos];
  final novas = r.porItem.keys.where((k) => k >= itens.length).toList()..sort();
  // Primeiro os principais (Paredes, Piso…), depois os subitens que entram neles.
  novas.sort((a, b) => (paiDoNovo(nomes[a], nomes) == null ? 0 : 1) - (paiDoNovo(nomes[b], nomes) == null ? 0 : 1));
  for (final k in novas) {
    final p = paiDoNovo(nomes[k], nomes);
    final paiId = p == null ? null : (p < itens.length ? itens[p].id : ids[p]);
    ids[k] = (await banco.adicionarItem(itens.first.ambienteId, nomes[k], paiId: paiId)).id;
  }
  await Desfazer.editarItens(banco, vistoriaId, antes, 'Fala em $ambiente', criados: ids.values.toList());
  for (final e in r.porItem.entries) {
    final ja = e.key < itens.length ? itens[e.key].descricao.trim() : '';
    await banco.gravarDescricao(ids[e.key] ?? itens[e.key].id, ja.isEmpty ? e.value : '$ja ${e.value}');
  }
  return r.porItem.length;
}

class FalaAmbienteSheet extends StatefulWidget {
  final String ambiente;
  final String tipoVistoria;
  final List<String> itens;
  final String inicial;

  /// Trocada nos testes.
  final Future<FalaSeparada> Function(
      {required String tipoVistoria, required String ambiente, required List<String> itens, required String fala}) separar;
  const FalaAmbienteSheet(
      {super.key, required this.ambiente, required this.itens, this.tipoVistoria = 'entrada', this.inicial = '', this.separar = IaRemota.separarFala});

  @override
  State<FalaAmbienteSheet> createState() => _FalaAmbienteSheetState();
}

class _FalaAmbienteSheetState extends State<FalaAmbienteSheet> {
  late final _texto = TextEditingController(text: widget.inicial);
  final _fora = <int>{};

  /// Item que o ambiente não tem só é criado se marcado (Tiago, 02/01/2027). Por nome: o índice muda com o texto.
  final _criar = <String>{};

  /// Separação da Nova (vale enquanto o texto não muda); nula = separação do celular.
  FalaSeparada? _nova;
  bool _pensando = false;
  String? _falha;

  /// 3 s sem mudar o texto: a Nova separa sozinha (Tiago, 02/01/2027). Sem internet, segue a separação do celular.
  Timer? _espera;
  void _agendarNova() {
    _espera?.cancel();
    if (_texto.text.trim().length >= 20) _espera = Timer(const Duration(seconds: 3), () => _comANova(sozinha: true));
  }

  Future<void> _comANova({bool sozinha = false}) async {
    if (!mounted || _pensando) return;
    final fala = _texto.text;
    setState(() {
      _pensando = true;
      _falha = null;
    });
    try {
      final r = await widget.separar(tipoVistoria: widget.tipoVistoria, ambiente: widget.ambiente, itens: widget.itens, fala: fala);
      if (mounted && _texto.text == fala) setState(() => _nova = r);
    } on ErroIa catch (e) {
      if (mounted && !sozinha) setState(() => _falha = '${e.mensagem} Valendo a separação do celular.');
    } finally {
      if (mounted) setState(() => _pensando = false);
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _texto.dispose();
    super.dispose();
  }

  void _aplicar(FalaSeparada r, List<int> marcados) => Navigator.pop<FalaSeparada>(
      context, (porItem: {for (final i in marcados) i: r.porItem[i]!}, sobra: r.sobra, novos: r.novos));

  @override
  Widget build(BuildContext context) {
    final r = _nova ?? distribuirFala(_texto.text, widget.itens);
    final nomes = [...widget.itens, ...r.novos];
    bool marcado(int i) => i < widget.itens.length ? !_fora.contains(i) : _criar.contains(nomes[i]);
    final marcados = [for (final i in r.porItem.keys) if (marcado(i)) i];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Falar ${widget.ambiente}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Diga o nome do item e como ele está. Use o microfone do teclado.',
            style: TextStyle(color: CoresRenova.apagado)),
        const SizedBox(height: 10),
        TextField(
            controller: _texto,
            autofocus: true, // o teclado (com o microfone) já abre
            textInputAction: TextInputAction.done,
            // "OK" do teclado: tudo reconhecido em item que já existe = aplica direto (há DESFAZER).
            onSubmitted: (_) {
              if (!_pensando && r.sobra.isEmpty && r.porItem.keys.every((i) => i < widget.itens.length) && marcados.isNotEmpty) _aplicar(r, marcados);
            },
            minLines: 3,
            maxLines: 5,
            onChanged: (_) {
              setState(() {
                _nova = null;
                _falha = null;
              });
              _agendarNova();
            },
            decoration: const InputDecoration(border: OutlineInputBorder())),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: CoresRenova.linha, foregroundColor: CoresRenova.tinta),
          onPressed: _pensando || _nova != null || _texto.text.trim().isEmpty ? null : () => _comANova(),
          child: Text(_pensando
              ? 'A Nova está separando…'
              : _nova != null
                  ? 'Separado pela Nova'
                  : 'Separar com a Nova'),
        ),
        if (_falha != null) Text(_falha!, style: const TextStyle(color: CoresRenova.laranja)),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (final i in r.porItem.keys.toList()..sort())
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: marcado(i),
                onChanged: (v) => setState(() {
                  if (i >= widget.itens.length) {
                    v == true ? _criar.add(nomes[i]) : _criar.remove(nomes[i]);
                  } else {
                    v == true ? _fora.remove(i) : _fora.add(i);
                  }
                }),
                title: Text(i < widget.itens.length ? nomes[i] : '${nomes[i]} (novo: marque para criar)', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(r.porItem[i]!),
              ),
            if (r.sobra.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Sem item (não será aplicado): ${r.sobra}', style: const TextStyle(color: CoresRenova.laranja)),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: CoresRenova.marca, foregroundColor: Colors.white),
          onPressed: marcados.isEmpty ? null : () => _aplicar(r, marcados),
          child: Text(marcados.length == 1 ? 'Aplicar em 1 item' : 'Aplicar em ${marcados.length} itens'),
        ),
      ]),
    );
  }
}
