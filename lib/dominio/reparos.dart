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

// O reparo sai do que o DEFEITO descreve (vidro, ventilador, tanque…), não do nome do item: "Teto" com ventilador que
// não funciona não é "Trocar a lâmpada"; vidro trincado não leva pintura (Tiago, 30/10/2026). Mesma regra de
// tools/snapshot_para_laudo.py (o laudo), com os mesmos casos de teste.

/// Os mesmos padrões de conferencia.dart (lá são privados), para achar onde o defeito está no texto.
const _padroesDefeito = <String, String>{
  'mancha': r'manchas?|manchad[oa]s?',
  'furo': r'furos?|furad[oa]s?|buracos?',
  'trinca': r'trincas?|trincad[oa]s?|rachaduras?|rachad[oa]s?|fissuras?',
  'descascado': r'descascad[oa]s?|descascando|bolhas?',
  'umidade': r'umidade|infiltra[cç](ão|ões)|mofo|bolor',
  'quebrado': r'quebrad[oa]s?|danificad[oa]s?|lascad[oa]s?',
  'risco': r'riscos?|riscad[oa]s?|arranh(ão|ões|ad[oa]s?)',
  'sujeira': r'sujeiras?|suj[oa]s?|encardid[oa]s?',
  'vazamento': r'vazamentos?|vazando|goteira',
  'desgaste': r'desgastes?|desgastad[oa]s?',
  'não funciona': r'não funciona|não acende|não aquece|queimad[oa]s?',
};

RegExp _rePalavra(String padrao) =>
    RegExp('(?<![a-zà-ú])($padrao)(?![a-zà-ú])', caseSensitive: false, unicode: true);

/// Palavras que não dizem de quem se fala: oração só com elas antes do defeito ("com trincas", "que não funciona")
/// volta ao começo do bloco. "uma mancha", "furo de bucha" já têm sujeito.
const _ligacao = {
  'com', 'e', 'que', 'mas', 'porém', 'porem', 'está', 'esta', 'estão', 'estao', 'apresenta', 'apresentam',
  'apresentando', 'também', 'tambem', 'ainda', 'porque', 'pois',
};

/// Oração do texto onde o defeito aparece, com o sujeito: "não funciona" sozinho volta ao componente
/// ("um ventilador de teto, com quatro pás, não funciona").
String trechoComSujeito(String texto, String defeito, {bool estender = true}) {
  final padrao = _padroesDefeito[defeito];
  if (padrao == null) return defeito;
  final m = _rePalavra(padrao).firstMatch(texto);
  if (m == null) return defeito;
  // último separador antes de [fim] (exclusivo), como o rfind do Python
  int antesDe(int fim, String seps) {
    if (fim <= 0) return -1;
    var r = -1;
    for (final c in seps.split('')) {
      final i = texto.lastIndexOf(c, fim - 1);
      if (i > r) r = i;
    }
    return r;
  }

  var ini = antesDe(m.start, ',;.');
  ini = ini < 0 ? 0 : ini + 1;
  final palavras = texto.substring(ini, m.start).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (estender && ini > 0 && palavras.every((w) => _ligacao.contains(w.toLowerCase()))) {
    var bloco = antesDe(ini - 1, ';.');
    bloco = bloco < 0 ? 0 : bloco + 1;
    if (m.start - bloco <= 180) {
      ini = bloco;
    } else {
      final a = antesDe(ini - 1, ',;.');
      ini = a < 0 ? 0 : a + 1;
    }
  }
  var fim = texto.length;
  for (final c in [',', ';', '.']) {
    final i = texto.indexOf(c, m.end);
    if (i >= 0 && i < fim) fim = i;
  }
  final t = texto.substring(ini, fim).trim();
  return t.isEmpty ? defeito : t;
}

/// Grupos do que tem o defeito; a ordem é a prioridade.
const _componentes = <(String, String)>[
  ('vidro', r'vidros?|espelhos?|blindex'),
  ('ventilador', r'ventilador(es)?|exaustor(es)?|ar[- ]condicionados?|coifas?'),
  ('chuveiro', r'chuveiros?|duchas?|aquecedor(es)?'),
  ('eletrico', r'tomadas?|interruptor(es)?|campainhas?|interfones?|disjuntor(es)?|fia[cç][aã]o'),
  ('lampada', r'l[aâ]mpadas?|lumin[aá]rias?|plafons?|spots?|lustres?|arandelas?|refletor(es)?|pendentes?'),
  ('torneira', r'torneiras?|misturador(es)?|monocomando'),
  ('hidraulica', r'sif[aã]o|sif[oõ]es|flex[ií]ve(l|is)|registros?|descargas?|v[aá]lvulas?|caixa acoplada|engates?|canos?|encanamentos?'),
  ('louca', r'cubas?|tanques?|pias?|vasos?|lavat[oó]rios?|bancadas?|granito|m[aá]rmore|bacias?'),
  ('revestimento', r'pisos?|azulejos?|cer[aâ]micas?|porcelanatos?|pastilhas?|revestimentos?|rodap[eé]s?|soleiras?|ladrilhos?|rejuntes?'),
  ('calcada', r'cal[cç]adas?|cimentados?|contrapisos?|concreto|asfalto|paralelep[ií]pedos?'),
  ('pintado', r'paredes?|tetos?|forros?|muros?|fachadas?|reboco|massa corrida|pintura|gesso|alvenaria|laje'),
];
final _reComponentes = [for (final (g, p) in _componentes) (g, _rePalavra(p))];

/// Grupo do que o texto descreve (vidro, ventilador, lampada, louca, pintado…) ou null.
String? componenteDoDefeito(String texto) {
  for (final (g, r) in _reComponentes) {
    if (r.hasMatch(texto)) return g;
  }
  return null;
}

/// O que tem o defeito: o que vem ANTES dele no trecho; senão o item; senão o trecho todo.
String? _componente(String defeito, String trecho, String item) {
  final padrao = _padroesDefeito[defeito];
  final m = padrao == null ? null : _rePalavra(padrao).firstMatch(trecho);
  final antes = m == null ? '' : trecho.substring(0, m.start);
  return componenteDoDefeito(antes) ?? componenteDoDefeito(item) ?? componenteDoDefeito(trecho);
}

/// Reparo sugerido para o defeito ([defeito] = categoria: mancha, trinca, não funciona…), com o vocabulário da
/// apostila, pelo que o [trecho] descreve.
String reparoPara(String defeito, String item, [String trecho = '']) {
  final especifico = reparoEspecifico(trecho.isEmpty ? defeito : trecho, item);
  if (especifico != null) return especifico;
  final t = trecho.toLowerCase();
  final comp = _componente(defeito, t, item);
  final vidro = t.contains('espelho') ? 'Trocar o espelho' : 'Trocar o vidro';
  switch (defeito) {
    case 'descascado':
      return 'Fazer pintura';
    case 'mancha':
      return comp == null || comp == 'pintado' ? 'Fazer pintura' : 'Fazer reparo';
    case 'sujeira':
      return 'Fazer faxina';
    case 'quebrado':
      if (comp == 'vidro') return vidro;
      if (comp == 'torneira') return 'Trocar torneira';
      return 'Fazer substituição';
    case 'não funciona':
      if (comp == 'lampada' || RegExp(r'n[aã]o acende|queimad').hasMatch(t)) return 'Trocar a lâmpada';
      if (comp == 'torneira') return 'Trocar torneira';
      return 'Fazer reparo';
    case 'vazamento':
      return comp == 'torneira' ? 'Trocar torneira' : 'Fazer reparo';
    case 'umidade':
      return comp == null || comp == 'pintado'
          ? 'Fazer reparo (verificar infiltração) e pintura'
          : 'Fazer reparo (verificar infiltração)';
    case 'furo' || 'trinca':
      if (comp == 'vidro') return vidro;
      if (comp == 'revestimento') return 'Trocar as peças danificadas';
      return comp == 'pintado' ? 'Fazer reparo e pintura' : 'Fazer reparo';
    case 'risco':
      return comp == 'pintado' ? 'Fazer pintura' : 'Fazer reparo';
  }
  return 'Fazer reparo';
}

const _foraDaPintura = {
  'vidro', 'louca', 'revestimento', 'calcada', 'torneira', 'hidraulica', 'eletrico', 'ventilador', 'chuveiro', 'lampada',
};

/// Reparo sugerido (pela IA) que contradiz o defeito volta para a regra: "Trocar a lâmpada" sem lâmpada nem "não
/// acende" no defeito; "pintura" em vidro, louça, piso, aparelho.
String reparoCoerente(String reparo, String defeito, String item) {
  final r = reparo.toLowerCase();
  final d = defeito.toLowerCase();
  final cats = defeitosNoTexto(d);
  final comp = _componente(cats.isEmpty ? '' : cats.first, d, item);
  if (r.contains('lâmpada') && comp != 'lampada' && !RegExp(r'l[aâ]mpada|n[aã]o acende|queimad').hasMatch(d)) {
    return reparoParaTexto(defeito, item);
  }
  if (r.contains('pintura') && _foraDaPintura.contains(comp)) return reparoParaTexto(defeito, item);
  return reparo;
}

/// "Defeito: Trinca" → "trinca" (categoria, para casar a foto marcada com o defeito do texto).
String categoriaDaMarcacao(String marcacao) {
  if (!ehDefeito(marcacao)) return '';
  final d = marcacao.substring(marcacao.indexOf(':') + 1).trim().toLowerCase();
  final cats = defeitosNoTexto(d);
  return cats.isEmpty ? d : cats.first;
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
      final doTexto = <String>{};
      void add(String defeito, String reparo, String origem, {String antigo = ''}) {
        final k = _chaveDefeito(defeito);
        if (k.isEmpty || vistos.any((v) => v.contains(k) || k.contains(v))) return;
        vistos.add(k);
        final chave = '$origem:$k';
        // ajuste feito antes do trecho ganhar o sujeito (30/10/2026) continua valendo
        final chaveAntiga = antigo.isEmpty ? chave : '$origem:${_chaveDefeito(antigo)}';
        final aj = ajustes[chave] ?? ajustes[chaveAntiga];
        final ajuste = aj is Map ? aj.cast<String, Object?>() : null;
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
          doTexto.add(d);
          final trecho = trechoComSujeito(i.descricao, d);
          add(trecho, reparoPara(d, i.nome, trecho), 'texto', antigo: trechoDoDefeito(i.descricao, d));
        }
      }
      // Defeitos que a IA guardou (vistos nas fotos ou no texto).
      final daIa = respostas[chaveDefeitos];
      if (daIa is List) {
        for (final d in daIa.whereType<Map>()) {
          final desc = '${d['descricao'] ?? ''}'.trim();
          final rep = '${d['reparo'] ?? ''}'.trim();
          if (desc.isNotEmpty) add(desc, rep.isEmpty ? reparoParaTexto(desc, i.nome) : reparoCoerente(rep, desc, i.nome), 'ia');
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
        final cat = categoriaDaMarcacao(m);
        if (doTexto.contains(cat)) continue; // o texto já descreve este defeito; a foto vai junto dele
        final d = m.substring(m.indexOf(':') + 1).trim();
        add('$d (ver foto)', reparoPara(cat, i.nome, d), 'foto');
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
/// Defeitos que têm reparo próprio (Tiago, 02/11/2026: "resistência queimada" não é
/// "Trocar a lâmpada"; calcário e limo são faxina; entupido é desentupimento).
const _especificos = <(String, String)>[
  (r'resist[eê]ncia (queimada|queimou)', 'Trocar a resistência'),
  (r'sem pilhas?', 'Colocar pilhas no controle remoto'),
  (r'controle.{0,20}(n[aã]o funciona|quebrado|faltando)|sem controle', 'Fazer substituição do controle remoto'),
  (r'calc[aá]rio|limo|lodo', 'Fazer faxina'),
  (r'rejunte (faltando|falhado|com falhas)|falta de rejunte|sem rejunte', 'Fazer reparo no rejunte'),
  (r'entupid[oa]s?|obstru[ií]d[oa]', 'Fazer desentupimento'),
  (r'cupim|cupins', 'Fazer descupinização e reparo'),
  (r'ferrugem|enferrujad|oxida[cç][aã]o|oxidad', 'Fazer reparo (tratar a ferrugem) e pintura'),
  (r'marcas? de queimad|queimado(?!.*l[aâ]mpada)', 'Fazer reparo'),
  (r'tampa das pilhas', 'Fazer substituição da tampa'),
];
final _reEspecificos = [for (final (p, r) in _especificos) (RegExp(p, caseSensitive: false, unicode: true), r)];

/// Reparo próprio do defeito, quando há (senão null e vale a regra geral).
String? reparoEspecifico(String defeito, [String item = '']) {
  final d = defeito.toLowerCase();
  if (d.contains('lâmpada') || d.contains('lampada')) return null;
  // Ferrugem em peça pequena de metal (torneira, puxador, ferragem) é troca, não pintura.
  if (RegExp(r'ferrugem|enferrujad|oxida', caseSensitive: false).hasMatch(d) &&
      RegExp(r'torneira|registro|misturador|puxador|dobradi|fechadura|ma[cç]aneta|trinco|sif[aã]o|ralo|grelha|parafuso|'
              r'ferragem|tranca|ferrolho|chuveiro|ducha|porta-toalha|porta-papel|saboneteira|cabide|toalheiro|acess[oó]rio|v[aá]lvula|engate|'
              r'flex[ií]vel|corredi|roldana|metais',
              caseSensitive: false)
          .hasMatch('$d $item')) {
    return 'Fazer substituição';
  }
  for (final (re, r) in _reEspecificos) {
    if (re.hasMatch(d)) return r;
  }
  return null;
}

String reparoParaTexto(String defeito, String item) {
  final especifico = reparoEspecifico(defeito, item);
  if (especifico != null) return especifico;
  final cats = defeitosNoTexto(defeito.toLowerCase());
  if (cats.isNotEmpty) return reparoPara(cats.first, item, defeito);
  if (defeito.toLowerCase().contains('faltando')) return 'Fazer substituição';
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
