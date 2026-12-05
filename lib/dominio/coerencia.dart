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
List<String> coerenciaDoItem(Item item, Fichas fichas, {String garantia = ''}) {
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

  // Garantia que pede pintura nova (Seguro fiança, Título, Credaluga, Garantidora).
  if (r[chavePinturaForaDaGarantia] == true) {
    avisos.add('pintura fora da garantia: confirmado que não é nova');
  } else if (garantiaPedePinturaNova(garantia) &&
      fichasDaPinturaNova.contains(ficha.id) &&
      _tem(r['pintura']) &&
      r['pintura'] != 'nova') {
    avisos.add('garantia ${nomeDaGarantia(garantia)}: a pintura deveria ser nova');
  }

  // Ponto de luz sem a lâmpada.
  for (final c in componentesDe(r)) {
    if (ehIluminacao(c.nome) && c.lampada.isEmpty) avisos.add('${c.nome}: falta dizer a lâmpada (ou "sem lâmpada")');
  }
  return avisos;
}

/// Novo não tem defeito (Tiago, 02/11/2026): com defeito marcado, pintura "nova" e
/// estado "novo" viram "em bom estado". Devolve as respostas e o aviso (vazio = nada mudou).
///
/// [temDefeito]: defeito vindo de fora da ficha (a Nova achou defeitos no item).
({Map<String, Object?> respostas, String aviso}) semNovoComDefeito(Map<String, Object?> r, {bool temDefeito = false}) {
  if (!temDefeito && !_tem(r['defeitos'])) return (respostas: r, aviso: '');
  final novo = {...r};
  final mudou = <String>[];
  if (r['pintura'] == 'nova') {
    novo['pintura'] = 'em bom estado';
    mudou.add('a pintura');
  }
  for (final k in const ['estado', 'estado_material']) {
    if (r[k] == 'novo') {
      novo[k] = 'em bom estado';
      if (!mudou.contains('o estado')) mudou.add('o estado');
    }
  }
  if (mudou.isEmpty) return (respostas: r, aviso: '');
  return (respostas: novo, aviso: 'Novo não tem defeito: ${mudou.join(' e ')} passou para "em bom estado".');
}

/// Garantias em que Teto, Paredes, Portas e Janelas precisam de pintura nova (Tiago, 02/11/2026).
const garantiasPinturaNova = {
  'fianca': 'Seguro fiança',
  'titulo': 'Título de capitalização',
  'credaluga': 'Credaluga',
  'loft': 'Loft',
  'credpago': 'CredPago',
  'garantidora': 'Garantidora',
};

/// Fichas em que a garantia pede pintura nova.
const fichasDaPinturaNova = {'teto', 'parede', 'porta', 'janela'};

/// Chave guardada no item quando o vistoriador confirma pintura que não é nova numa garantia que pede nova.
const chavePinturaForaDaGarantia = '_pintura_fora_da_garantia';

bool garantiaPedePinturaNova(String garantia) => garantiasPinturaNova.containsKey(garantia.trim().toLowerCase());

String nomeDaGarantia(String garantia) {
  final g = garantia.trim().toLowerCase();
  for (final (c, n) in opcoesDeGarantia) {
    if (c == g) return n;
  }
  return garantiasPinturaNova[g] ?? garantia;
}

/// Garantias que o vistoriador escolhe na vistoria sem agenda (código, nome).
const opcoesDeGarantia = <(String, String)>[
  ('', 'Sem garantia / não informada'),
  ('fianca', 'Seguro fiança'),
  ('titulo', 'Título de capitalização'),
  ('credaluga', 'Credaluga'),
  ('loft', 'Loft'),
  ('credpago', 'CredPago'),
  ('garantidora', 'Garantidora'),
  ('caucao', 'Caução'),
  ('fiador', 'Fiador'),
];


/// Garantia que pede tudo novo (Tiago, 05/12/2026): na entrada, nenhum item com velho, usado, danificado ou desgastado.
/// Devolve a palavra achada (nulo = nada). Só avisa: dano real o vistoriador confirma.
String? palavraProibidaNaGarantia(String texto, String garantia) {
  if (!garantiaPedePinturaNova(garantia)) return null;
  final m = RegExp(r'(?<![\p{L}])(velh[oa]s?|usad[oa]s?|danificad[oa]s?|desgastad[oa]s?)(?![\p{L}])', caseSensitive: false, unicode: true)
      .firstMatch(texto);
  return m?.group(1);
}
