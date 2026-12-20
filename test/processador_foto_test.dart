import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/desempenho.dart';
import 'package:renova_vistoria/dados/processador_foto.dart';
import 'package:renova_vistoria/dominio/repetidas.dart';

/// Miniatura de teste: degradê com listras (nítida) ou lisa (borrada).
Uint8List _mini({bool listras = true, int largura = 240, int altura = 320}) {
  final i = img.Image(width: largura, height: altura);
  for (final p in i) {
    final v = listras ? ((p.x ~/ 6).isEven ? 230 : 30) : (p.x * 255 ~/ largura);
    p
      ..r = v
      ..g = v
      ..b = v;
  }
  return Uint8List.fromList(img.encodeJpg(i, quality: 90));
}

class _RegistroMemoria implements RegistroFotos {
  final fotos = <FotoSalva>[];
  @override
  Future<void> inserir(FotoSalva foto) async => fotos.add(foto);
  @override
  Future<List<FotoSalva>> pendentesDeEnvio(String vistoriaId) async => fotos;
  @override
  Future<void> excluir(String id) async => fotos.removeWhere((f) => f.id == id);
}

FotoSalva _foto(String id, int segundo) => FotoSalva(
  id: id,
  vistoriaId: 'v',
  ambiente: 'Sala',
  item: 'Teto',
  itemId: 'i',
  caminho: '/x/$id.jpg',
  sha256: '',
  bytes: 1,
  capturadaEm: DateTime(2026, 1, 1, 10, 0, segundo),
  lente: '1',
);

void main() {
  group('análise numa passada', () {
    test('a miniatura dá impressão digital e nitidez; a foto, o SHA-256', () {
      final mini = _mini();
      final foto = Uint8List.fromList(List.generate(4000, (i) => i % 251));
      final a = analisarFoto((mini: mini, foto: foto));
      expect(a.sha256, sha256.convert(foto).toString());
      expect(a.hash, isNot(0));
      expect(a.nitidez, greaterThan(0));
      // Mesma miniatura = mesma assinatura (repetida).
      expect(distancia(a.hash, assinaturaDaMiniatura(mini).$1), 0);
    });

    test('listras são mais nítidas que degradê liso', () {
      expect(assinaturaDaMiniatura(_mini()).$2, greaterThan(assinaturaDaMiniatura(_mini(listras: false)).$2));
    });

    test('sem miniatura ou miniatura inválida: sem assinatura, mas com SHA-256', () {
      final foto = Uint8List.fromList([1, 2, 3]);
      final a = analisarFoto((mini: null, foto: foto));
      expect(a.hash, 0);
      expect(a.sha256, sha256.convert(foto).toString());
      expect(assinaturaDaMiniatura(Uint8List.fromList([9, 9, 9])), (0, 0.0));
    });
  });

  group('captura', () {
    test('captura sempre com o sensor inteiro (max, 4:3) em todo nível', () {
      // Tiago, 20/12/2026 (Samsung A17): ultraHigh/veryHigh/high são 16:9 e cortavam o sensor 4:3.
      for (final n in Nivel.values) {
        expect(presetCaptura(n), ResolutionPreset.max);
      }
      expect(presetCaptura(), ResolutionPreset.max);
      expect(ladoMenorDoPreset(presetCaptura()), greaterThanOrEqualTo(2160));
    });

    test('foto em pé e sem giro no EXIF fica como a câmera gravou; com giro, regrava sem reduzir', () {
      expect(precisaRegravar(rotacao: 0, orientacaoExif: null), isFalse);
      expect(precisaRegravar(rotacao: 0, orientacaoExif: 1), isFalse);
      expect(precisaRegravar(rotacao: 360, orientacaoExif: 1), isFalse);
      expect(precisaRegravar(rotacao: 90, orientacaoExif: 1), isTrue);
      expect(precisaRegravar(rotacao: 0, orientacaoExif: 6), isTrue);
      expect(precisaRegravar(rotacao: 0, orientacaoExif: 3), isTrue);
      // Regravação: o compressor só reduz se a foto for maior que o "lado mínimo"; nenhum sensor chega lá.
      expect(ladoSemReducao, greaterThan(16384));
      expect(qualidadeFotoCheia, greaterThanOrEqualTo(95));
    });

    test('lê a orientação do EXIF sem decodificar a foto', () {
      final semExif = Uint8List.fromList(img.encodeJpg(img.Image(width: 8, height: 6)));
      expect(orientacaoExif(semExif), isNull);
      final comGiro = img.Image(width: 8, height: 6)..exif.imageIfd.orientation = 6;
      expect(orientacaoExif(Uint8List.fromList(img.encodeJpg(comGiro))), 6);
      expect(orientacaoExif(Uint8List.fromList([1, 2, 3])), isNull);
    });

    test('estabilizador dispara no máximo em 1,2 s', () {
      expect(deveDisparar(estavel: true, esperando: Duration.zero), isTrue);
      expect(deveDisparar(estavel: false, esperando: const Duration(milliseconds: 1100)), isFalse);
      expect(deveDisparar(estavel: false, esperando: const Duration(milliseconds: 1200)), isTrue);
    });

    test('estabilizador mais tolerante: mão quase parada já conta como firme', () {
      final d = detectorDeDisparo();
      final t0 = DateTime(2026);
      for (var ms = 0; ms <= 300; ms += 20) {
        final t = t0.add(Duration(milliseconds: ms));
        d.aceleracao(0.45, 0, 0, t);
        d.giro(0.15, 0, 0, t);
      }
      expect(d.estavel(t0.add(const Duration(milliseconds: 300))), isTrue);
      d.aceleracao(1.5, 0, 0, t0.add(const Duration(milliseconds: 320)));
      expect(d.estavel(t0.add(const Duration(milliseconds: 330))), isFalse);
    });
  });

  group('lista da tela sem reler o banco', () {
    test('acrescenta no fim, na ordem de captura, e substitui a mesma id', () {
      var l = [_foto('a', 1), _foto('b', 5)];
      l = acrescentarFoto(l, _foto('c', 9));
      expect(l.map((f) => f.id), ['a', 'b', 'c']);
      l = acrescentarFoto(l, _foto('d', 3));
      expect(l.map((f) => f.id), ['a', 'd', 'b', 'c']);
      l = acrescentarFoto(l, _foto('b', 5));
      expect(l, hasLength(4));
      expect(acrescentarFoto(const [], _foto('x', 0)).single.id, 'x');
    });
  });

  group('cofre com miniatura e hash prontos', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('proc_'));
    tearDown(() async => tmp.delete(recursive: true));

    test('grava a miniatura recebida e usa o hash pronto', () async {
      final dados = Uint8List.fromList(List.generate(3000, (i) => i % 200));
      final mini = _mini();
      final cofre = CofreFotos(raiz: tmp, registro: _RegistroMemoria());
      final hash = sha256.convert(dados).toString();
      final foto = await cofre.guardar(
        dados: dados,
        miniatura: mini,
        hashPronto: hash,
        id: 'f1',
        vistoriaId: 'v1',
        ambiente: 'Sala',
        item: 'Teto',
        itemId: 'i1',
        lente: '1',
      );
      expect(foto.sha256, hash);
      expect(await File(nomeMiniatura(foto.caminho)).readAsBytes(), mini);
      expect(foto.temMiniatura, isTrue);
      expect(await CofreFotos.integra(foto), isTrue);
      expect(await File('${nomeMiniatura(foto.caminho)}.parcial').exists(), isFalse);
    });
  });

  group('câmera na sessão', () {
    test('consulta uma vez; falha ou lista vazia não ficam guardadas', () async {
      var chamadas = 0;
      var resposta = <String>[];
      Object? erro;
      final c = UmaVezPorSessao<List<String>>(() async {
        chamadas++;
        final e = erro;
        if (e != null) throw e;
        return resposta;
      }, valido: (l) => l.isNotEmpty);

      expect(await c(), isEmpty); // vazia: não guarda
      expect(chamadas, 1);
      resposta = ['traseira'];
      expect(await c(), ['traseira']);
      expect(await c(), ['traseira']);
      expect(chamadas, 2); // a terceira veio da memória
      // Chamadas ao mesmo tempo dividem a mesma consulta.
      c.esquecer();
      await Future.wait([c(), c(), c()]);
      expect(chamadas, 3);

      c.esquecer();
      erro = StateError('sem câmera');
      await expectLater(c(), throwsStateError);
      erro = null;
      expect(await c(), ['traseira']); // tentou de novo depois da falha
      expect(chamadas, 5);
    });
  });
}
