import 'package:flutter/material.dart';

import '../dominio/conferencia.dart';

/// Escolha feita na janela (valor nulo = "detalhe / extra", sem marcação).
class Escolha {
  final String? valor;

  const Escolha(this.valor);
}

/// Janela "O que esta foto mostra?": cantos, o que o texto cita, componentes e defeitos.
Future<Escolha?> escolherMarcacao(BuildContext context,
    {required String texto, required bool exigeCantos, String? atual}) {
  final citados = citadosNoTexto(texto).toList();
  return showModalBottomSheet<Escolha>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      Widget grupo(String titulo, List<String?> opcoes) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Theme.of(ctx).textTheme.titleSmall),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final o in opcoes)
                    ChoiceChip(
                      label: Text(o ?? 'Detalhe / extra'),
                      selected: o == atual,
                      onSelected: (_) => Navigator.pop(ctx, Escolha(o)),
                    ),
                ]),
              ],
            ),
          );
      return SafeArea(top: false, child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, rolagem) => ListView(
          controller: rolagem,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('O que esta foto mostra?', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (exigeCantos) grupo('Fotos em X', [for (var n = 1; n <= cantosPorItem; n++) marcacaoCanto(n)]),
            if (citados.isNotEmpty) grupo('Citado no texto', citados),
            grupo('Livre', [null]),
            grupo('Componentes', marcacoesDeComponente.where((m) => !citados.contains(m)).toList()),
            grupo('Defeitos', marcacoesDeDefeito.where((m) => !citados.contains(m)).toList()),
          ],
        ),
      ));
    },
  );
}
