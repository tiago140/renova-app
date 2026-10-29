import 'componentes.dart';
import 'conferencia.dart';
import 'estrutura.dart';
import 'fichas.dart';
import 'modelos.dart';

/// Sugestão de reparos: todo defeito constatado (no texto ou nas fotos marcadas)
/// vira uma linha com ambiente, item, defeito e o reparo sugerido no padrão da
/// apostila. Vai no app (antes de concluir) e no laudo, para deixar evidente o
/// que já estava assim e evitar cobranças indevidas no futuro.
class Reparo {
  final String numero; // "3.2" ou "3.2.1"
  final Ambiente ambiente;
  final Item item;
  final String defeito;
  final String reparo;

  /// De onde veio: texto, foto, ficha, componente, ia ou manual.
  final String origem;

  /// Identifica a linha para guardar o ajuste do vistoriador (reparo trocado/removido).
  final String chave;

  /// O que o app/IA sugeriu antes do vistoriador editar (para o gestor conferir).
  final String reparoSugerido;
  final bool removido;

  const Reparo(this.numero, this.ambiente, this.item, this.defeito, this.reparo,
      {this.origem = 'texto', this.chave = '', String? reparoSugerido, this.removido = false})
      : reparoSugerido = reparoSugerido ?? reparo;

  bool get editado => reparo != reparoSugerido;
}

/// Numeração do laudo: ambiente.item (subitem ganha o 3º nível: 3.2.1).
Map<String, String> numeracao(List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente) => {
      for (var a = 0; a < ambientes.length; a++)
        ...numeracaoDoAmbiente(a + 1, itensPorAmbiente[ambientes[a].id] ?? const <Item>[]),
    };

/// Numeração dos itens de um ambiente (número do ambiente no laudo = [numero]).
Map<String, String> numeracaoDoAmbiente(int numero, List<Item> itens) {
  final mapa = <String, String>{};
  var principal = 0;
  final filhos = <String, int>{};
  for (final i in itens) {
    if (i.paiId == null) {
      principal++;
      mapa[i.id] = '$numero.$principal';
    } else {
      final n = (filhos[i.paiId!] ?? 0) + 1;
      filhos[i.paiId!] = n;
      mapa[i.id] = '${mapa[i.paiId!] ?? '$numero.$principal'}.$n';
    }
  }
  return mapa;
}

/// Reparo sugerido para o defeito, com o vocabulário da apostila.
String reparoPara(String defeito, String item) {
  final n = item.toLowerCase();
  return switch (defeito) {
    'mancha' || 'descascado' => 'Fazer pintura',
    'sujeira' => 'Fazer faxina',
    'quebrado' => 'Fazer substituição',
    'não funciona' when n.contains('lâmpada') || n.contains('luminária') || n.contains('teto') => 'Trocar a lâmpada',
    'não funciona' || 'vazamento' when n.contains('torneira') || n.contains('pia') || n.contains('tanque') => 'Trocar torneira',
    'umidade' => 'Fazer reparo (verificar infiltração) e pintura',
    'furo' || 'trinca' => 'Fazer reparo e pintura',
    _ => 'Fazer reparo',
  };
}

/// Normaliza o defeito para não repetir a mesma coisa vinda de lugares diferentes.
String _chaveDefeito(String d) => d
    .toLowerCase()
    .replaceAll(RegExp(r'\(ver foto\)'), '')
    .replaceAll(RegExp(r'^(uma?|duas?|\d+)\s+'), '')
    .trim();

/// Todo defeito do item, de todas as origens, sem repetir:
/// texto, fotos marcadas, ficha (fechadura não funciona…), componentes
/// danificados e defeitos guardados pela IA; depois aplica os ajustes do
/// vistoriador (reparo trocado ou removido) e os reparos acrescentados à mão.
List<Reparo> sugestaoDeReparos(
  List<Ambiente> ambientes,
  Map<String, List<Item>> itensPorAmbiente,
  Map<String, List<String?>> marcacoesPorItem, {
  Fichas? fichas,
  bool incluirRemovidos = false,
}) {
  final numeros = numeracao(ambientes, itensPorAmbiente);
  final lista = <Reparo>[];
  for (final a in ambientes) {
    for (final i in itensPorAmbiente[a.id] ?? const <Item>[]) {
      final respostas = respostasDeJson(i.ficha);
      final ajustes = respostas[chaveAjustesReparo] is Map
          ? (respostas[chaveAjustesReparo] as Map).cast<String, Object?>()
          : const <String, Object?>{};
      final vistos = <String>[];
      void add(String defeito, String reparo, String origem) {
        final k = _chaveDefeito(defeito);
        if (k.isEmpty || vistos.any((v) => v.contains(k) || k.contains(v))) return;
        vistos.add(k);
        final chave = '$origem:$k';
        final ajuste = ajustes[chave] is Map ? (ajustes[chave] as Map).cast<String, Object?>() : null;
        final removido = ajuste?['removido'] == true;
        if (removido && !incluirRemovidos) return;
        final trocado = '${ajuste?['reparo'] ?? ''}'.trim();
        lista.add(Reparo(numeros[i.id] ?? '', a, i, defeito, trocado.isEmpty ? reparo : trocado,
            origem: origem, chave: chave, reparoSugerido: reparo, removido: removido));
      }

      if (i.reprovado && i.temTexto) {
        // Revistoria: o que ainda falta fazer.
        add(i.descricao, reparoParaTexto(i.descricao, i.nome), 'revistoria');
      } else if (i.alterado) {
        // Saída: cada alteração é um apontamento, com o reparo pedido.
        if (i.temTexto) {
          final reparo = i.reparo.isEmpty ? reparoParaTexto(i.descricao, i.nome) : i.reparo;
          // Estrutura (infiltração, trinca de parede, telhado…): reparo a cargo do locador.
          add(i.descricao,
              i.classificacao == Classificacao.manutencao.name ? reparoACargoDoLocador(reparo) : reparo, 'saida');
        }
      } else if (i.entradaItemId == null && i.entradaTexto.isEmpty) {
        for (final d in defeitosNoTexto(i.descricao)) {
          add(trechoDoDefeito(i.descricao, d), reparoPara(d, i.nome), 'texto');
        }
      }
      // Defeitos que a IA guardou (vistos nas fotos ou no texto).
      final daIa = respostas[chaveDefeitos];
      if (daIa is List) {
        for (final d in daIa.whereType<Map>()) {
          final desc = '${d['descricao'] ?? ''}'.trim();
          final rep = '${d['reparo'] ?? ''}'.trim();
          if (desc.isNotEmpty) add(desc, rep.isEmpty ? reparoPara(desc, i.nome) : rep, 'ia');
        }
      }
      for (final d in defeitosDosComponentes(componentesDe(respostas))) {
        add(d, reparoParaTexto(d, i.nome), 'componente');
      }
      if (fichas != null && respostas.isNotEmpty) {
        final ficha = fichas.fichaPara(i.nome);
        for (final d in defeitosDe(respostas, ficha: ficha)) {
          add(d, reparoParaTexto(d, i.nome), 'ficha');
        }
      }
      // Foto marcada como defeito e ainda não descrita.
      for (final m in marcacoesPorItem[i.id] ?? const <String?>[]) {
        if (m == null || !ehDefeito(m)) continue;
        final d = m.substring(m.indexOf(':') + 1).trim();
        add('$d (ver foto)', reparoPara(d, i.nome), 'foto');
      }
      final manuais = respostas[chaveReparosManuais];
      if (manuais is List) {
        for (final (n, d) in manuais.whereType<Map>().indexed) {
          final desc = '${d['descricao'] ?? ''}'.trim();
          if (desc.isEmpty) continue;
          lista.add(Reparo(numeros[i.id] ?? '', a, i, desc, '${d['reparo'] ?? 'Fazer reparo'}',
              origem: 'manual', chave: 'manual:$n'));
        }
      }
    }
  }
  // Saída: faxina por ambiente.
  for (final (n, a) in ambientes.indexed) {
    if (a.faxina != true) continue;
    final faxina = Item(id: 'faxina:${a.id}', ambienteId: a.id, nome: 'Faxina', ordem: -1);
    lista.add(Reparo('${n + 1}', a, faxina,
        a.faxinaTexto.isEmpty ? textoFaxinaPadrao : a.faxinaTexto, 'Fazer faxina', origem: 'faxina', chave: 'faxina'));
  }
  return lista;
}

const textoFaxinaPadrao = 'Realizar faxina completa no ambiente e em todos os seus itens.';

/// Reparo para um defeito escrito livre ("tomada danificada", "lâmpada que não acende").
String reparoParaTexto(String defeito, String item) {
  final d = defeito.toLowerCase();
  if (d.contains('lâmpada') && (d.contains('não acende') || d.contains('queimad'))) return 'Trocar a lâmpada';
  if (d.contains('torneira') && (d.contains('vaz') || d.contains('ping') || d.contains('danific'))) return 'Trocar torneira';
  if (d.contains('mancha') || d.contains('descasc')) return 'Fazer pintura';
  if (d.contains('sujeira') || d.contains('sujo') || d.contains('suja')) return 'Fazer faxina';
  if (d.contains('quebrad') || d.contains('rachad') || d.contains('faltando')) return 'Fazer substituição';
  if (d.contains('furo') || d.contains('trinca')) return 'Fazer reparo e pintura';
  if (d.contains('infiltra') || d.contains('umidade') || d.contains('mofo')) return 'Fazer reparo (verificar infiltração) e pintura';
  if (d.contains('danificad')) return 'Fazer substituição';
  return 'Fazer reparo';
}

/// Grava o ajuste do vistoriador nas respostas da ficha do item.
Map<String, Object?> ajustarReparo(Map<String, Object?> respostas, String chave, {String? reparo, bool? removido}) {
  final ajustes = respostas[chaveAjustesReparo] is Map
      ? Map<String, Object?>.from(respostas[chaveAjustesReparo] as Map)
      : <String, Object?>{};
  final atual = ajustes[chave] is Map ? Map<String, Object?>.from(ajustes[chave] as Map) : <String, Object?>{};
  if (reparo != null) atual['reparo'] = reparo;
  if (removido != null) atual['removido'] = removido;
  ajustes[chave] = atual;
  return {...respostas, chaveAjustesReparo: ajustes};
}

/// Acrescenta (ou, com [indice], troca/remove) um reparo manual.
Map<String, Object?> reparoManual(Map<String, Object?> respostas, {int? indice, String? descricao, String? reparo}) {
  final lista = respostas[chaveReparosManuais] is List
      ? [for (final e in respostas[chaveReparosManuais] as List) if (e is Map) Map<String, Object?>.from(e)]
      : <Map<String, Object?>>[];
  if (indice == null) {
    lista.add({'descricao': descricao ?? '', 'reparo': reparo ?? 'Fazer reparo'});
  } else if (indice < lista.length) {
    if (descricao == null && reparo == null) {
      lista.removeAt(indice);
    } else {
      lista[indice] = {...lista[indice], 'descricao': ?descricao, 'reparo': ?reparo};
    }
  }
  return {...respostas, chaveReparosManuais: lista};
}

/// Guarda os defeitos que a IA achou, sem repetir os que já estavam.
Map<String, Object?> guardarDefeitosIa(Map<String, Object?> respostas, List<({String descricao, String reparo})> defeitos) {
  final atuais = respostas[chaveDefeitos] is List
      ? [for (final e in respostas[chaveDefeitos] as List) if (e is Map) Map<String, Object?>.from(e)]
      : <Map<String, Object?>>[];
  for (final d in defeitos) {
    final k = _chaveDefeito(d.descricao);
    if (k.isEmpty || atuais.any((e) => _chaveDefeito('${e['descricao']}') == k)) continue;
    atuais.add({'descricao': d.descricao, 'reparo': d.reparo});
  }
  return {...respostas, chaveDefeitos: atuais};
}
