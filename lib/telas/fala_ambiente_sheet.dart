// Protótipo da fala livre: fala o ambiente, confere item por item e aplica. Ainda não ligado em nenhuma tela.
import 'package:flutter/material.dart';

import '../dominio/fala_ambiente.dart';
import '../tema.dart';

/// Devolve o texto de cada item (índice em [itens]) que o vistoriador confirmou.
class FalaAmbienteSheet extends StatefulWidget {
  final String ambiente;
  final List<String> itens;
  final String inicial;
  const FalaAmbienteSheet({super.key, required this.ambiente, required this.itens, this.inicial = ''});

  @override
  State<FalaAmbienteSheet> createState() => _FalaAmbienteSheetState();
}

class _FalaAmbienteSheetState extends State<FalaAmbienteSheet> {
  late final _texto = TextEditingController(text: widget.inicial);
  final _fora = <int>{};

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = distribuirFala(_texto.text, widget.itens);
    final marcados = [for (final i in r.porItem.keys) if (!_fora.contains(i)) i];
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
            minLines: 3,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(border: OutlineInputBorder())),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (final i in r.porItem.keys.toList()..sort())
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: !_fora.contains(i),
                onChanged: (v) => setState(() => v == true ? _fora.remove(i) : _fora.add(i)),
                title: Text(widget.itens[i], style: const TextStyle(fontWeight: FontWeight.w700)),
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
          onPressed: marcados.isEmpty
              ? null
              : () => Navigator.pop(context, {for (final i in marcados) i: r.porItem[i]!}),
          child: Text(marcados.length == 1 ? 'Aplicar em 1 item' : 'Aplicar em ${marcados.length} itens'),
        ),
      ]),
    );
  }
}
