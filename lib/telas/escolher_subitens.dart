import 'package:flutter/material.dart';

import '../tema.dart';

/// Escolha de vários subitens de uma vez (Tiago, 02/11/2026: "dava pra escolher mais de um":
/// Geladeira, Fogão e Micro-ondas num toque só, um subitem para cada).
///
/// Devolve os nomes marcados, `['']` para "Outro…" (digitar) ou `null` se fechou.
Future<List<String>?> escolherSubitens(
  BuildContext context, {
  required String titulo,
  required String subtitulo,
  required List<String> opcoes,
  Set<String> existentes = const {},
}) {
  final marcados = <String>{};
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text('$subtitulo · marque um ou vários', style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final o in opcoes)
                          FilterChip(
                            label: Text(existentes.contains(o) ? '$o ✓' : o),
                            selected: marcados.contains(o),
                            labelStyle: marcados.contains(o) ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w600) : null,
                            onSelected: (v) => setS(() => v ? marcados.add(o) : marcados.remove(o)),
                          ),
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 18),
                          label: const Text('Outro…'),
                          onPressed: () => Navigator.pop(ctx, const ['']),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: marcados.isEmpty ? null : () => Navigator.pop(ctx, [for (final o in opcoes) if (marcados.contains(o)) o]),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(marcados.length > 1 ? 'Adicionar ${marcados.length}' : 'Adicionar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
