import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/faststart.dart';

/// Tipos das caixas de primeiro nível do MP4, na ordem.
List<String> topo(Uint8List b) {
  final bd = ByteData.sublistView(b);
  final out = <String>[];
  var p = 0;
  while (p + 8 <= b.length) {
    out.add(String.fromCharCodes(b.sublist(p + 4, p + 8)));
    p += bd.getUint32(p);
  }
  return out;
}

void main() {
  // video_sem_faststart.mp4: 1 s gerado pelo ffmpeg (moov no fim, como o Android grava);
  // video_com_faststart.mp4: o mesmo arquivo com o moov na frente, feito pelo mesmo algoritmo e conferido no ffmpeg
  // (decodifica quadro a quadro igual ao original).
  final semFast = File('test/fixtures/video_sem_faststart.mp4').readAsBytesSync();
  final comFast = File('test/fixtures/video_com_faststart.mp4').readAsBytesSync();

  test('moov vai para antes do mdat e os endereços das amostras andam junto (igual ao conferido no ffmpeg)', () {
    expect(topo(semFast), ['ftyp', 'free', 'mdat', 'moov']);
    final r = moverMoovParaFrente(semFast);
    expect(r, isNotNull);
    expect(topo(r!), ['ftyp', 'free', 'moov', 'mdat']);
    expect(r.length, semFast.length);
    expect(r, comFast);
  });

  test('arquivo que já está com faststart, ou que não é MP4, fica como veio', () {
    expect(moverMoovParaFrente(comFast), isNull);
    expect(moverMoovParaFrente(Uint8List.fromList(List.filled(40, 7))), isNull);
    expect(moverMoovParaFrente(Uint8List(0)), isNull);
  });

  test('aplicarFaststart troca o arquivo no lugar; falha não apaga a gravação', () async {
    final dir = Directory.systemTemp.createTempSync('faststart_');
    final f = File('${dir.path}/v.mp4')..writeAsBytesSync(semFast);
    await aplicarFaststart(f.path);
    expect(f.readAsBytesSync(), comFast);
    final lixo = File('${dir.path}/x.mp4')..writeAsBytesSync([1, 2, 3]);
    await aplicarFaststart(lixo.path);
    expect(lixo.readAsBytesSync(), [1, 2, 3]);
    await aplicarFaststart('${dir.path}/nao_existe.mp4'); // sem exceção
  });
}
