import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/preparo_video.dart';

void main() {
  test('só tenta comprimir vídeo grande', () {
    expect(deveComprimirVideo(8 * 1024 * 1024), isFalse);
    expect(deveComprimirVideo(limiteVideoParaComprimir), isFalse);
    expect(deveComprimirVideo(limiteVideoParaComprimir + 1), isTrue);
  });

  test('a cópia leve só serve se ficou pelo menos 10% menor', () {
    expect(videoComprimidoServe(original: 100, comprimido: 90), isTrue);
    expect(videoComprimidoServe(original: 100, comprimido: 91), isFalse);
    expect(videoComprimidoServe(original: 100, comprimido: 0), isFalse);
  });

  group('PreparoVideo.paraEnvio', () {
    late Directory pasta;
    setUp(() => pasta = Directory.systemTemp.createTempSync('preparo_video'));
    tearDown(() {
      PreparoVideo.compressorDeTeste = null;
      pasta.deleteSync(recursive: true);
    });

    File video(int bytes) => File('${pasta.path}/v.mp4')..writeAsBytesSync(List.filled(bytes, 1));

    test('vídeo leve sobe como está (compressor nem é chamado)', () async {
      var chamou = false;
      PreparoVideo.compressorDeTeste = (o, d) async {
        chamou = true;
        return null;
      };
      final v = video(1000);
      expect((await PreparoVideo.paraEnvio(v)).path, v.path);
      expect(chamou, isFalse);
    });

    test('vídeo grande vira a cópia leve e o original fica intacto', () async {
      PreparoVideo.compressorDeTeste = (o, d) async {
        File(d).writeAsBytesSync(List.filled(1000, 2));
        return d;
      };
      final v = video(limiteVideoParaComprimir + 10);
      final r = await PreparoVideo.paraEnvio(v);
      expect(r.path, caminhoCopiaLeve(v.path));
      expect(r.lengthSync(), 1000);
      expect(v.existsSync(), isTrue);
      // Recomeço do envio: reaproveita a mesma cópia, sem comprimir de novo.
      PreparoVideo.compressorDeTeste = (o, d) async => fail('não devia comprimir de novo');
      expect((await PreparoVideo.paraEnvio(v)).path, r.path);
      await PreparoVideo.limpar(v.path);
      expect(r.existsSync(), isFalse);
    });

    test('compressão que falha ou não reduz: sobe o original', () async {
      final v = video(limiteVideoParaComprimir + 10);
      PreparoVideo.compressorDeTeste = (o, d) async => null;
      expect((await PreparoVideo.paraEnvio(v)).path, v.path);
      PreparoVideo.compressorDeTeste = (o, d) async {
        File(d).writeAsBytesSync(List.filled(limiteVideoParaComprimir + 10, 3));
        return d;
      };
      expect((await PreparoVideo.paraEnvio(v)).path, v.path);
      PreparoVideo.compressorDeTeste = (o, d) async => throw StateError('quebrou');
      expect((await PreparoVideo.paraEnvio(v)).path, v.path);
    });
  });
}
