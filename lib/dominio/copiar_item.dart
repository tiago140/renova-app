/// Copiar um item de outro ambiente (Tiago, 02/11/2026): teto e paredes costumam
/// ser iguais em vários cômodos. Passa a estrutura (material, pintura, cor, tinta,
/// estado…); fica o que é de cada ambiente (peças contadas, defeitos, observação).
library;

import 'componentes.dart';
import 'fichas.dart';
import 'modelos.dart';

/// Respostas que são do ambiente, não do padrão do imóvel: não passam na cópia.
const _doAmbiente = {
  chaveComponentes,
  chaveDefeitos,
  chaveAjustesReparo,
  chaveReparosManuais,
  'defeitos',
  'defeitos_quanto',
  'defeitos_local',
  'observacao',
};

bool _ficaNoAmbiente(String chave) => _doAmbiente.contains(chave) || chave.startsWith('_');

bool _temValor(Object? v) =>
    v != null &&
    !(v is String && v.trim().isEmpty) &&
    !(v is List && v.isEmpty) &&
    !(v is Map && v.isEmpty);

/// Só a estrutura das respostas (o que vale copiar).
Map<String, Object?> estruturaDasRespostas(Map<String, Object?> respostas) => {
  for (final e in respostas.entries)
    if (!_ficaNoAmbiente(e.key) && _temValor(e.value)) e.key: e.value,
};

/// [atual] com a estrutura de [origem]: as peças, os defeitos e a observação do [atual] ficam.
Map<String, Object?> aplicarCopia(Map<String, Object?> atual, Map<String, Object?> origem) => {
  for (final e in atual.entries)
    if (_ficaNoAmbiente(e.key)) e.key: e.value,
  ...estruturaDasRespostas(origem),
};

/// Um item de outro ambiente que serve de modelo.
class ModeloDeItem {
  final String ambiente;
  final Item item;
  final Map<String, Object?> respostas;

  const ModeloDeItem({required this.ambiente, required this.item, required this.respostas});

  /// "Sala" ou, com dois do mesmo tipo no ambiente, "Sala · Parede da janela".
  String rotulo({bool comItem = false}) => comItem ? '$ambiente · ${item.nome}' : ambiente;
}

/// Itens do mesmo tipo (mesma ficha) já preenchidos nos outros ambientes, na ordem
/// da vistoria; modelos iguais aparecem uma vez só. No máximo [limite].
List<ModeloDeItem> modelosParaCopiar({
  required Fichas fichas,
  required Item atual,
  required List<(String, List<Item>)> ambientes,
  int limite = 6,
}) {
  final tipo = fichas.fichaPara(atual.nome).id;
  if (tipo == 'generica') return const [];
  final vistos = <String>{};
  final saida = <ModeloDeItem>[];
  for (final (nome, itens) in ambientes) {
    for (final i in itens) {
      if (i.id == atual.id || fichas.fichaPara(i.nome).id != tipo) continue;
      final r = estruturaDasRespostas(respostasDeJson(i.ficha));
      if (r.isEmpty) continue;
      final chave = respostasParaJson(r);
      if (!vistos.add(chave)) continue;
      saida.add(ModeloDeItem(ambiente: nome, item: i, respostas: r));
      if (saida.length >= limite) return saida;
    }
  }
  return saida;
}

/// A escolha mais usada em cada campo nos [modelos] ("laje", "em bom estado"):
/// a tela mostra essa opção primeiro. Só campos de uma escolha (texto).
Map<String, String> escolhasMaisUsadas(List<Map<String, Object?>> modelos) {
  final contagem = <String, Map<String, int>>{};
  for (final r in modelos) {
    for (final e in r.entries) {
      final v = e.value;
      if (v is! String || v.trim().isEmpty || _ficaNoAmbiente(e.key)) continue;
      final m = contagem.putIfAbsent(e.key, () => {});
      m[v] = (m[v] ?? 0) + 1;
    }
  }
  return {
    for (final e in contagem.entries)
      e.key: (e.value.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key,
  };
}
