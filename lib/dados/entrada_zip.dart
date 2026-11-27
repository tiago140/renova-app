// Fotos da ENTRADA vindas do ZIP da Guess, no celular do vistoriador (Tiago, 26/11/2026: "o vistoriador precisa ver
// por ambiente para comparar e tentar tirar a foto no mesmo ângulo").
//
// O painel sobe as fotos do ZIP e grava o índice no agendamento (ambiente → item → fotos). Aqui o app pega o índice
// (agenda-app, modo "entrada_fotos"), casa cada item da saída com o item do ZIP PELO NOME (como o laudo faz:
// snapshot_para_laudo._fotos_zip_por_item; nunca uma foto em item errado), baixa as fotos e as registra como fotos
// da entrada do item (vistoria "zip-<agenda>", já marcadas como enviadas: nunca sobem). A tela do item da saída
// mostra essas fotos, o "Comparar" e a câmera com a foto da entrada por cima para repetir o ângulo.

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../dominio/modelos.dart';
import 'agenda_remota.dart';
import 'banco.dart';
import 'cofre_fotos.dart';

const _paradas = {'E', 'DE', 'DA', 'DO', 'DAS', 'DOS', 'COM', 'A', 'O', 'AS', 'OS', 'EM', 'NA', 'NO'};

String _semAcento(String s) {
  const de = 'ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇáàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'AAAAAEEEEIIIIOOOOOUUUUCaaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final i = de.indexOf(c);
    b.write(i >= 0 ? para[i] : c);
  }
  return b.toString();
}

/// Palavras do nome sem acento e sem as de ligação ("Piso / Rodapés" e "PISO_RODAPES" dão o mesmo).
Set<String> fichasDoNome(String s) => _semAcento(s)
    .toUpperCase()
    .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
    .split(' ')
    .where((w) => w.isNotEmpty && !_paradas.contains(w))
    .toSet();

bool _mesmas(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

/// O candidato de mesmo nome; senão o que contém (ou está contido no) nome; desempate pelo número.
T? casarPeloNome<T>(String nome, List<T> candidatos, String Function(T) nomeDe, {String? numero, String Function(T)? numeroDe}) {
  final alvo = fichasDoNome(nome);
  if (alvo.isEmpty) return null;
  final iguais = [for (final c in candidatos) if (_mesmas(fichasDoNome(nomeDe(c)), alvo)) c];
  final parecidos = [
    for (final c in candidatos)
      if (!iguais.contains(c))
        if (fichasDoNome(nomeDe(c)) case final f when f.isNotEmpty && (alvo.containsAll(f) || f.containsAll(alvo))) c,
  ];
  for (final grupo in [iguais, parecidos]) {
    if (grupo.length == 1) return grupo.first;
    if (grupo.length > 1) {
      if (numero != null && numeroDe != null) {
        final mesmo = grupo.where((c) => numeroDe(c) == numero);
        if (mesmo.isNotEmpty) return mesmo.first;
      }
      return grupo.first;
    }
  }
  return null;
}

class _FotoZip {
  final String caminho;
  final String? url;
  final DateTime? data;
  const _FotoZip(this.caminho, this.url, this.data);
}

class EntradaZip {
  static const _uuid = Uuid();

  /// Vistoria "de mentira" onde ficam as fotos da entrada do ZIP (uma por agendamento).
  static String vistoriaDe(String agendaId) => 'zip-$agendaId';

  /// Liga as fotos do ZIP aos itens da saída (só itens sem entrada) e baixa as que faltam. Devolve quantas fotos o
  /// celular tem ligadas. Pode ser chamada de novo: o que já está ligado fica, o que falta baixar é baixado.
  static Future<int> ligar({required Banco banco, required CofreFotos cofre, required Vistoria saida}) async {
    final agendaId = saida.agendaId;
    if (agendaId == null || agendaId.isEmpty) return 0;
    final j = await AgendaRemota.entradaFotos(agendaId);
    if (j == null) return 0;
    final zamb = [for (final a in (j['ambientes'] as List? ?? const [])) if (a is Map) a];
    if (zamb.isEmpty) return 0;
    final vz = vistoriaDe(agendaId);
    final pasta = Directory('${cofre.raiz.path}/zip/$agendaId');
    final baixar = <(String, String)>[]; // (url, destino)
    var ligadas = 0;
    final ambientes = await banco.ambientes(saida.id);
    for (var pos = 0; pos < ambientes.length; pos++) {
      final a = ambientes[pos];
      final za = casarPeloNome<Map>(a.nome, zamb, (x) => '${x['nome'] ?? ''}',
          numero: '${pos + 1}', numeroDe: (x) => '${x['numero'] ?? ''}');
      if (za == null) continue;
      final zitens = [for (final i in (za['itens'] as List? ?? const [])) if (i is Map) i];
      final itens = await banco.itens(a.id);
      for (final it in itens) {
        // item que já tem entrada de verdade (vistoria de origem no sistema) fica como está
        if (it.entradaItemId != null && !it.entradaItemId!.startsWith('zip-')) continue;
        final sub = it.paiId != null;
        final mesmaProfundidade = [for (final z in zitens) if ('${z['numero'] ?? ''}'.split('.').length == (sub ? 3 : 2)) z];
        final zi = casarPeloNome<Map>(it.nome, mesmaProfundidade.isEmpty ? zitens : mesmaProfundidade, (x) => '${x['nome'] ?? ''}');
        if (zi == null) continue;
        final chave = 'zip-${it.id}';
        final fotos = [
          for (final f in (zi['fotos'] as List? ?? const []))
            if (f is Map && '${f['caminho'] ?? ''}'.isNotEmpty)
              _FotoZip('${f['caminho']}', f['url'] as String?, DateTime.tryParse('${f['data'] ?? ''}')),
        ];
        if (fotos.isEmpty) continue;
        final existentes = await banco.db.query('foto', columns: ['origem_id'], where: 'item_id = ?', whereArgs: [chave]);
        final ja = {for (final e in existentes) '${e['origem_id']}'};
        for (final f in fotos) {
          final destino = '${pasta.path}/${f.caminho.split('/').skip(2).join('_').replaceAll(RegExp(r'[^\w.\-]+'), '_')}';
          if (!ja.contains(f.caminho)) {
            await banco.db.insert('foto', {
              ...FotoSalva(
                id: _uuid.v4(),
                vistoriaId: vz,
                ambiente: a.titulo,
                item: it.nome,
                itemId: chave,
                caminho: destino,
                sha256: '',
                bytes: 0,
                capturadaEm: f.data ?? DateTime.now(),
                lente: '',
                origem: 'zip',
                origemId: f.caminho,
              ).paraMapa(),
              'enviada_em': DateTime.now().toUtc().toIso8601String(), // nunca sobe: é a entrada de outra empresa
            });
          }
          if (f.url != null && !File(destino).existsSync()) baixar.add((f.url!, destino));
        }
        if (it.entradaItemId != chave) {
          await banco.db.update('item', {'entrada_item_id': chave}, where: 'id = ?', whereArgs: [it.id]);
        }
        ligadas += fotos.length;
      }
    }
    if (baixar.isNotEmpty) unawaited(_baixarTudo(baixar));
    return ligadas;
  }

  static Future<void> _baixarTudo(List<(String, String)> lista) async {
    final fila = [...lista];
    final c = http.Client();
    Future<void> trabalhador() async {
      while (fila.isNotEmpty) {
        final (url, destino) = fila.removeAt(0);
        try {
          final r = await c.get(Uri.parse(url)).timeout(const Duration(seconds: 40));
          if (r.statusCode != 200 || r.bodyBytes.isEmpty) continue;
          final f = File(destino);
          await f.parent.create(recursive: true);
          final tmp = File('$destino.parcial');
          await tmp.writeAsBytes(r.bodyBytes, flush: true);
          await tmp.rename(destino);
          unawaited(CofreFotos.gerarMiniatura(destino).then((_) {}, onError: (_) {}));
        } catch (_) {
          // sem internet: tenta de novo na próxima vez que abrir a vistoria
        }
      }
    }

    try {
      await Future.wait([for (var i = 0; i < 4; i++) trabalhador()]);
    } finally {
      c.close();
    }
  }
}
