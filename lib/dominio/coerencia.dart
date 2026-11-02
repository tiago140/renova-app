/// Conferência de coerência do item antes de concluir (Tiago, 02/11/2026): o que
/// foi marcado e não fecha — item sem estado, "novo" com defeito, ponto de luz
/// sem a lâmpada, estado marcado duas vezes. Nunca impede de concluir: avisa.
library;

import 'componentes.dart';
import 'fichas.dart';
import 'modelos.dart';

bool _tem(Object? v) =>
    v != null && !(v is String && v.trim().isEmpty) && !(v is List && v.isEmpty) && !(v is Map && v.isEmpty);

/// Campos que dizem o estado do item (um deles basta).
const _camposDeEstado = ['pintura', 'estado', 'estado_material'];

/// Avisos do item (vazio = tudo coerente). Só olha itens com ficha preenchida.
List<String> coerenciaDoItem(Item item, Fichas fichas) {
  final r = respostasDeJson(item.ficha);
  if (r.isEmpty) return const [];
  final ficha = fichas.fichaPara(item.nome);
  final avisos = <String>[];

  // Um estado (pintura ou material) precisa estar dito.
  final campos = [for (final id in _camposDeEstado) ?ficha.campo(id)];
  final visiveis = [for (final c in campos) if (ficha.visivel(c, r)) c];
  if (visiveis.isNotEmpty && !visiveis.any((c) => _tem(r[c.id]))) {
    avisos.add('sem estado (da pintura ou do material)');
  }

  // Estado marcado duas vezes (dado antigo): só um vale no texto.
  final pintura = '${r['pintura'] ?? ''}'.trim();
  final temPintura = pintura.isNotEmpty && pintura != 'sem pintura';
  final estadoEscondido = [ficha.campo('estado'), ficha.campo('estado_material')]
      .any((c) => c != null && c.escondeSe.containsKey('pintura') && _tem(r[c.id]));
  if (temPintura && estadoEscondido) {
    avisos.add('estado marcado duas vezes (pintura e material): vale o da pintura');
  }

  // "Novo" com defeito marcado.
  final defeitos = r['defeitos'];
  if (_tem(defeitos) && (r['estado'] == 'novo' || r['estado_material'] == 'novo')) {
    avisos.add('marcado como novo, mas tem defeito');
  }

  // Ponto de luz sem a lâmpada.
  for (final c in componentesDe(r)) {
    if (ehIluminacao(c.nome) && c.lampada.isEmpty) avisos.add('${c.nome}: falta dizer a lâmpada (ou "sem lâmpada")');
  }
  return avisos;
}
