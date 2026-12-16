// A saída segue a estrutura da entrada (Tiago, 16/12/2026): o vistoriador não inventa, não renomeia e não apaga item
// da entrada. Quando a entrada é o arquivo que o escritório sobe (ZIP + JSON + PDF), o painel guarda o índice dela
// (ambiente → item → texto e fotos) no agendamento; aqui o app monta a saída com esse índice, igualzinho, e depois
// só deixa marcar, descrever e fotografar. Ambiente novo (alteração feita na locação) pode; reparo nele, não.
//
// O casamento por nome é o mesmo do laudo, do painel e do iPhone (snapshot_para_laudo._casar_ambientes,
// painel zipEntrada.ts, iphone-ios/src/estruturaEntrada.ts). Mantenha os quatro iguais.
//
// ATENÇÃO: este arquivo foi escrito sem poder compilar o Dart (o ambiente de desenvolvimento não tinha Flutter).
// Rode `flutter analyze` e `flutter test` antes de gerar o apk.

import 'package:uuid/uuid.dart';

import '../dominio/modelos.dart';
import 'agenda_remota.dart';
import 'banco.dart';
import 'entrada_zip.dart';

const _uuid = Uuid();

const _sinonimos = {
  'COBERTURA': 'TETO',
  'FORRO': 'TETO',
  'PORTAO': 'PORTA',
  'CALCADA': 'PISO',
  'FACHADA': 'FRENTE',
  'QUARTO': 'DORMITORIO',
};

String _palavra(String w) {
  if (RegExp(r'^\d+$').hasMatch(w)) {
    final s = w.replaceFirst(RegExp(r'^0+'), '');
    return s.isEmpty ? '0' : s;
  }
  return w.length > 3 && w.endsWith('S') ? w.substring(0, w.length - 1) : w;
}

/// Palavras do nome: sem acento, sem as de ligação, sem zero à esquerda, no singular e com os sinônimos do laudo
/// (Cobertura = Teto, Fachada = Frente, Quarto = Dormitório, Guarda-roupa = Armário).
Set<String> fichasDaEstrutura(String s) {
  final base = fichasDoNome(s.toUpperCase().replaceAll('GUARDA ROUPA', 'ARMARIO').replaceAll('GUARDA-ROUPA', 'ARMARIO'));
  return {for (final w in base) _sinonimos[_palavra(w)] ?? _palavra(w)};
}

bool _contem(Set<String> a, Set<String> b) => b.every(a.contains);
bool _mesmasF(Set<String> a, Set<String> b) => a.length == b.length && _contem(a, b);

bool ehChavesDoIndice(String nome) {
  final f = fichasDaEstrutura(nome);
  return f.length == 1 && f.contains('CHAVE');
}

/// Um ambiente do índice para cada ambiente da saída, sem repetir: nome igual; listas alinhadas pela posição; nome
/// parecido (se sobra um só); mesma posição quando metade dos itens tem par pelo nome.
List<Map?> casarAmbientesDoIndice(List<({String nome, List<String> itens})> saida, List<Map> zamb) {
  final nomes = [for (final a in saida) a.nome.replaceFirst(RegExp(r'\s+–\s+.*$'), '')];
  final pares = List<Map?>.filled(nomes.length, null);
  final livres = [...zamb];
  void tomar(int i, Map z) {
    pares[i] = z;
    livres.remove(z);
  }

  final corpo = [for (final z in zamb) if (!ehChavesDoIndice('${z['nome'] ?? ''}')) z];
  if (nomes.isNotEmpty && corpo.length == nomes.length) {
    Set<String> semNum(String t) => {for (final w in fichasDaEstrutura(t)) if (!RegExp(r'^\d+$').hasMatch(w)) w};
    bool compat(String a, String b) {
      final fa = semNum(a), fb = semNum(b);
      return fa.isNotEmpty && fb.isNotEmpty && (_contem(fb, fa) || _contem(fa, fb));
    }

    var bate = 0;
    for (var i = 0; i < nomes.length; i++) {
      if (compat(nomes[i], '${corpo[i]['nome'] ?? ''}')) bate++;
    }
    if (bate * 5 >= nomes.length * 3) {
      for (var i = 0; i < nomes.length; i++) {
        if (compat(nomes[i], '${corpo[i]['nome'] ?? ''}') && livres.contains(corpo[i])) tomar(i, corpo[i]);
      }
    }
  }
  for (var i = 0; i < nomes.length; i++) {
    final alvo = fichasDaEstrutura(nomes[i]);
    if (pares[i] != null || alvo.isEmpty) continue;
    for (final x in livres) {
      if (_mesmasF(fichasDaEstrutura('${x['nome'] ?? ''}'), alvo)) {
        tomar(i, x);
        break;
      }
    }
  }
  for (var i = 0; i < nomes.length; i++) {
    final alvo = fichasDaEstrutura(nomes[i]);
    if (pares[i] != null || alvo.isEmpty) continue;
    final cand = [
      for (final x in livres)
        if (fichasDaEstrutura('${x['nome'] ?? ''}') case final f when f.isNotEmpty && (_contem(alvo, f) || _contem(f, alvo))) x,
    ];
    if (cand.length == 1) tomar(i, cand.first);
  }
  for (var i = 0; i < saida.length; i++) {
    if (pares[i] != null || saida[i].itens.isEmpty) continue;
    Map? z;
    for (final x in livres) {
      if ('${x['numero'] ?? ''}' == '${i + 1}') z = x;
    }
    if (z == null) continue;
    final zitens = [for (final it in (z['itens'] as List? ?? const [])) if (it is Map) it];
    final tem = saida[i].itens.where((n) => casarPeloNome<Map>(n, zitens, (x) => '${x['nome'] ?? ''}') != null).length;
    if (tem * 2 >= saida[i].itens.length) tomar(i, z);
  }
  return pares;
}

/// Um item do índice para cada item da saída, sem repetir: nome igual, depois nome parecido.
List<Map?> casarItensDoIndice(List<String> itens, List<Map> zitens) {
  final pares = List<Map?>.filled(itens.length, null);
  final livres = [...zitens];
  for (final modoIgual in [true, false]) {
    for (var i = 0; i < itens.length; i++) {
      if (pares[i] != null) continue;
      final alvo = fichasDaEstrutura(itens[i]);
      if (alvo.isEmpty) continue;
      for (final z in livres) {
        final f = fichasDaEstrutura('${z['nome'] ?? ''}');
        if (f.isEmpty) continue;
        final serve = modoIgual ? _mesmasF(f, alvo) : (_contem(f, alvo) || _contem(alvo, f));
        if (serve) {
          pares[i] = z;
          livres.remove(z);
          break;
        }
      }
    }
  }
  return pares;
}

class ResultadoEstrutura {
  /// Itens ligados a um item da entrada.
  final int ligados;

  /// Itens que ficaram sem correspondência na entrada (não são apagados).
  final int semPar;
  const ResultadoEstrutura(this.ligados, this.semPar);
}

class EstruturaEntrada {
  /// Saída sem ambientes: monta com o índice do agendamento (nome, número, ordem, texto e vínculo iguais à entrada).
  /// Saída já começada: liga cada item ao da entrada (texto e vínculo) SEM renomear, apagar ou mover nada.
  /// null = não há entrada em arquivo para este agendamento (ou sem internet).
  static Future<ResultadoEstrutura?> aplicar(Banco banco, Vistoria saida) async {
    final agendaId = saida.agendaId;
    if (saida.tipo != TipoVistoria.saida || agendaId == null || agendaId.isEmpty) return null;
    final col = await banco.db.query('vistoria', columns: ['entrada_id'], where: 'id = ?', whereArgs: [saida.id]);
    final entradaId = col.isEmpty ? null : col.first['entrada_id'] as String?;
    if (entradaId != null && entradaId.isNotEmpty) return null; // a entrada do sistema manda
    final j = await AgendaRemota.entradaFotos(agendaId);
    if (j == null) return null;
    final zamb = [for (final a in (j['ambientes'] as List? ?? const [])) if (a is Map) a];
    if (zamb.isEmpty) return null;
    final existentes = await banco.ambientes(saida.id);
    if (existentes.isEmpty) return _montar(banco, saida.id, zamb);
    return _adaptar(banco, saida.id, existentes, zamb);
  }

  static Future<ResultadoEstrutura> _montar(Banco banco, String saidaId, List<Map> zamb) async {
    var ordemAmb = 0;
    var ligados = 0;
    await banco.db.transaction((txn) async {
      for (final za in zamb) {
        final nomeAmb = '${za['nome'] ?? ''}';
        if (ehChavesDoIndice(nomeAmb)) continue;
        final ambId = _uuid.v4();
        await txn.insert('ambiente', {
          'id': ambId,
          'vistoria_id': saidaId,
          'nome': nomeAmb,
          'complemento': '',
          'observacao': '',
          'ordem': ordemAmb++,
          'extra': 0,
        });
        final porNumero = <String, String>{};
        var ordem = 0;
        for (final zi in (za['itens'] as List? ?? const [])) {
          if (zi is! Map) continue;
          final numero = '${zi['numero'] ?? ''}';
          final partes = numero.split('.');
          final paiId = partes.length > 2 ? porNumero[partes.sublist(0, partes.length - 1).join('.')] : null;
          final id = _uuid.v4();
          porNumero[numero] = id;
          await txn.insert('item', {
            'id': id,
            'ambiente_id': ambId,
            'nome': '${zi['nome'] ?? ''}',
            'quantidade': 1,
            'ordem': ordem++,
            'subitem': paiId == null ? 0 : 1,
            'cantos': 0,
            'pai_id': paiId,
            // "zip-…": o EntradaZip.ligar reconhece e põe as fotos da entrada neste item
            'entrada_item_id': 'zip-$numero',
            'entrada_texto': '${zi['texto'] ?? ''}'.trim(),
          });
          ligados++;
        }
      }
    });
    return ResultadoEstrutura(ligados, 0);
  }

  static Future<ResultadoEstrutura> _adaptar(Banco banco, String saidaId, List<Ambiente> ambientes, List<Map> zamb) async {
    final itensPor = await banco.itensDaVistoria(saidaId);
    final saida = [
      for (final a in ambientes) (nome: a.nome, itens: [for (final i in itensPor[a.id] ?? <Item>[]) i.nome]),
    ];
    final pares = casarAmbientesDoIndice(saida, zamb);
    var ligados = 0;
    var semPar = 0;
    await banco.db.transaction((txn) async {
      for (var k = 0; k < ambientes.length; k++) {
        final itens = itensPor[ambientes[k].id] ?? <Item>[];
        final za = pares[k];
        if (za == null) {
          semPar += itens.where((i) => i.entradaItemId == null).length;
          continue;
        }
        final zitens = [for (final i in (za['itens'] as List? ?? const [])) if (i is Map) i];
        final zp = casarItensDoIndice([for (final i in itens) i.nome], zitens);
        for (var j = 0; j < itens.length; j++) {
          final it = itens[j];
          if (it.entradaItemId != null && !it.entradaItemId!.startsWith('zip-')) continue; // já tem entrada do sistema
          final zi = zp[j];
          if (zi == null) {
            if (it.entradaItemId == null) semPar++;
            continue;
          }
          await txn.update(
              'item',
              {
                'entrada_item_id': 'zip-${zi['numero'] ?? ''}',
                if (it.entradaTexto.trim().isEmpty) 'entrada_texto': '${zi['texto'] ?? ''}'.trim(),
              },
              where: 'id = ?',
              whereArgs: [it.id]);
          ligados++;
        }
      }
    });
    return ResultadoEstrutura(ligados, semPar);
  }
}

// ------------------------------------------------------------ travas

/// Mensagem mostrada quando alguém tenta mudar a estrutura que vem da entrada.
const mensagemEstruturaTravada =
    'Este item vem da entrada e não pode ser renomeado, apagado nem ganhar subitem. Registre a alteração no próprio item.';

class EstruturaTravada implements Exception {
  final String mensagem;
  EstruturaTravada([String? mensagem]) : mensagem = mensagem ?? mensagemEstruturaTravada;

  @override
  String toString() => mensagem;
}
