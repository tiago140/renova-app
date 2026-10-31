// Faststart do MP4 (30/10/2026, egress dos vídeos): o Android grava o índice do vídeo (a caixa "moov") no FIM do
// arquivo. O navegador então precisa buscar o fim antes de tocar, e em alguns casos baixa quase o vídeo inteiro só
// para começar. Aqui o "moov" vai para o começo (antes do "mdat"), como o `-movflags +faststart` do ffmpeg, e os
// endereços das amostras (stco/co64) andam o tamanho do moov. Os quadros e o som não mudam (o mesmo algoritmo foi
// conferido com ffmpeg: decodifica igual, quadro a quadro).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

const _containers = {'moov', 'trak', 'mdia', 'minf', 'stbl'};

class _Caixa {
  final String tipo;
  final int inicio;
  final int tamanho;
  final int cabecalho;
  const _Caixa(this.tipo, this.inicio, this.tamanho, this.cabecalho);
}

String _tipo(Uint8List b, int p) => String.fromCharCodes(b.sublist(p + 4, p + 8));

/// Caixas de [ini] a [fim]; nulo se a estrutura não fecha certinho (arquivo estranho: melhor não mexer).
List<_Caixa>? _caixas(Uint8List b, int ini, int fim) {
  final bd = ByteData.sublistView(b);
  final out = <_Caixa>[];
  var p = ini;
  while (p + 8 <= fim) {
    var tam = bd.getUint32(p);
    var cab = 8;
    if (tam == 1) {
      if (p + 16 > fim) return null;
      tam = bd.getUint64(p + 8);
      cab = 16;
    } else if (tam == 0) {
      tam = fim - p;
    }
    if (tam < cab || p + tam > fim) return null;
    out.add(_Caixa(_tipo(b, p), p, tam, cab));
    p += tam;
  }
  return p == fim ? out : null;
}

/// Soma [delta] em todos os endereços de amostra (stco/co64) do moov. Falso se não dá (moov comprimido, estouro).
bool _ajustar(Uint8List moov, int delta) {
  final bd = ByteData.sublistView(moov);
  bool anda(int ini, int fim) {
    final cs = _caixas(moov, ini, fim);
    if (cs == null) return false;
    for (final c in cs) {
      final corpo = c.inicio + c.cabecalho;
      if (_containers.contains(c.tipo)) {
        if (!anda(corpo, c.inicio + c.tamanho)) return false;
      } else if (c.tipo == 'stco') {
        final n = bd.getUint32(corpo + 4);
        if (corpo + 8 + 4 * n > c.inicio + c.tamanho) return false;
        for (var k = 0; k < n; k++) {
          final o = corpo + 8 + 4 * k;
          final v = bd.getUint32(o) + delta;
          if (v > 0xFFFFFFFF) return false;
          bd.setUint32(o, v);
        }
      } else if (c.tipo == 'co64') {
        final n = bd.getUint32(corpo + 4);
        if (corpo + 8 + 8 * n > c.inicio + c.tamanho) return false;
        for (var k = 0; k < n; k++) {
          final o = corpo + 8 + 8 * k;
          bd.setUint64(o, bd.getUint64(o) + delta);
        }
      } else if (c.tipo == 'cmov') {
        return false;
      }
    }
    return true;
  }

  return anda(0, moov.length);
}

/// Puro (testável): o MP4 com o "moov" antes do primeiro "mdat". Nulo quando não precisa (já está no começo) ou
/// quando não dá para fazer com segurança — aí fica o arquivo como veio.
Uint8List? moverMoovParaFrente(Uint8List b) {
  final cs = _caixas(b, 0, b.length);
  if (cs == null) return null;
  final im = cs.indexWhere((c) => c.tipo == 'moov');
  final imd = cs.indexWhere((c) => c.tipo == 'mdat');
  if (im < 0 || imd < 0 || im < imd) return null;
  final m = cs[im];
  final moov = Uint8List.fromList(b.sublist(m.inicio, m.inicio + m.tamanho));
  // tudo o que estava entre o primeiro mdat e o moov anda o tamanho do moov para frente
  if (!_ajustar(moov, m.tamanho)) return null;
  final out = BytesBuilder(copy: false);
  for (var k = 0; k < imd; k++) {
    out.add(Uint8List.sublistView(b, cs[k].inicio, cs[k].inicio + cs[k].tamanho));
  }
  out.add(moov);
  for (var k = imd; k < cs.length; k++) {
    if (k == im) continue;
    out.add(Uint8List.sublistView(b, cs[k].inicio, cs[k].inicio + cs[k].tamanho));
  }
  final r = out.takeBytes();
  return r.length == b.length ? r : null;
}

/// Reescreve o vídeo em [caminho] com faststart (num arquivo ao lado e troca no fim). Qualquer falha: deixa o vídeo
/// como veio — nunca perde a gravação.
Future<void> aplicarFaststart(String caminho) async {
  try {
    final f = File(caminho);
    final novo = await compute(moverMoovParaFrente, await f.readAsBytes());
    if (novo == null) return;
    final tmp = File('$caminho.faststart');
    await tmp.writeAsBytes(novo, flush: true);
    await tmp.rename(caminho);
  } catch (e) {
    debugPrint('faststart: ficou como gravado ($e)');
  }
}
