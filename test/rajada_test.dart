// Rajada de fotos (Tiago, 21/12/2026: "um clique atrás do outro sem parar").
// Cobre as três partes da mudança: a regra do disparo livre (dominio/rajada.dart),
// o custo de memória do preparo (dados/processador_foto.dart) e a fila que nunca
// perde foto (dados/fila_fotos.dart).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/fila_fotos.dart';
import 'package:renova_vistoria/dados/processador_foto.dart';
import 'package:renova_vistoria/dominio/rajada.dart';

class _RegistroMemoria implements RegistroFotos {
  final fotos = <FotoSalva>[];
  @override
  Future<void> inserir(FotoSalva foto) async => fotos.add(foto);
  @override
  Future<List<FotoSalva>> pendentesDeEnvio(String vistoriaId) async =>
      fotos.where((f) => f.vistoriaId == vistoriaId).toList();
  @override
  Future<void> excluir(String id) async => fotos.removeWhere((f) => f.id == id);
}

Uint8List _jpeg({int largura = 40, int altura = 30}) {
  final i = img.Image(width: largura, height: altura);
  for (final p in i) {
    p
      ..r = p.x % 255
      ..g = 120
      ..b = 60;
  }
  return Uint8List.fromList(img.encodeJpg(i, quality: 85));
}

void main() {
  group('disparo livre', () {
    test('a primeira foto espera o celular firmar; as da rajada não', () {
      // Nenhuma foto ainda: espera firmar.
      expect(esperarFirmar(estabilizador: true, desdeUltimaFoto: null), isTrue);
      // Logo depois de uma foto: dispara na hora.
      expect(esperarFirmar(estabilizador: true, desdeUltimaFoto: const Duration(milliseconds: 300)), isFalse);
      expect(esperarFirmar(estabilizador: true, desdeUltimaFoto: janelaRajada - const Duration(milliseconds: 1)),
          isFalse);
      // Parou de fotografar: a próxima volta a esperar firmar.
      expect(esperarFirmar(estabilizador: true, desdeUltimaFoto: janelaRajada), isTrue);
      expect(esperarFirmar(estabilizador: true, desdeUltimaFoto: const Duration(seconds: 30)), isTrue);
    });

    test('sem estabilizador nunca espera', () {
      expect(esperarFirmar(estabilizador: false, desdeUltimaFoto: null), isFalse);
      expect(esperarFirmar(estabilizador: false, desdeUltimaFoto: const Duration(seconds: 30)), isFalse);
    });

    test('toques guardados: 10 fotos seguidas cabem, mas não acumula sem fim', () {
      expect(cabeMaisUmDisparo(0), isTrue);
      expect(cabeMaisUmDisparo(maximoDisparosGuardados - 1), isTrue);
      expect(cabeMaisUmDisparo(maximoDisparosGuardados), isFalse);
      // A rajada do teste de aparelho são 10 fotos: com 8 toques guardados e as
      // que já saíram, nenhum toque do vistoriador é ignorado.
      expect(maximoDisparosGuardados, greaterThanOrEqualTo(8));
    });

    test('quantas fotos são preparadas ao mesmo tempo', () {
      expect(fotosEmPreparo(celularRapido: true), 2);
      expect(fotosEmPreparo(celularRapido: false), 1);
    });

    test('a meta do botão livre é de 300 ms', () => expect(metaBotaoLivre.inMilliseconds, 300));
  });

  group('custo de memória do preparo', () {
    test('lê os lados do JPEG sem decodificar', () {
      final bytes = _jpeg(largura: 123, altura: 77);
      expect(ladosDoJpeg(bytes), (123, 77));
    });

    test('o cabeçalho basta: não precisa do arquivo inteiro', () {
      final bytes = _jpeg(largura: 200, altura: 150);
      // Só o começo do arquivo (como o app lê: os primeiros KB).
      expect(ladosDoJpeg(Uint8List.sublistView(bytes, 0, 600)), (200, 150));
    });

    test('o que não é JPEG, ou vem cortado antes do SOF, devolve nulo', () {
      expect(ladosDoJpeg(Uint8List.fromList([0, 1, 2, 3])), isNull);
      expect(ladosDoJpeg(Uint8List.fromList([0xFF, 0xD8])), isNull);
      expect(ladosDoJpeg(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x40])), isNull);
    });

    test('um JPEG dentro do EXIF não é confundido com a foto', () {
      final foto = _jpeg(largura: 300, altura: 400);
      final dentro = _jpeg(largura: 16, altura: 12);
      // APP1 com o JPEG pequeno dentro, entre o SOI e o resto da foto.
      final tamanho = dentro.length + 2;
      final montado = <int>[
        0xFF, 0xD8,
        0xFF, 0xE1, (tamanho >> 8) & 0xFF, tamanho & 0xFF, ...dentro,
        ...foto.sublist(2),
      ];
      expect(ladosDoJpeg(Uint8List.fromList(montado)), (300, 400));
    });

    test('inSampleSize: reduz na decodificação sem deixar a foto menor que o alvo', () {
      // Sensor de 50 MP (8160×6120) com alvo de 1600 px: decodifica pela metade
      // (bitmap de ~200 MB cai para ~50 MB) e ainda sobra folga sobre os 1600.
      expect(amostragemPara(ladoMenor: 6120, alvo: 1600), 2);
      expect(6120 ~/ 2, greaterThan(1600));
      // Sensor de 12 MP (4000×3000): reduzir já deixaria a foto abaixo de 1600 px.
      expect(amostragemPara(ladoMenor: 3000, alvo: 1600), 1);
      // Sensor de 108 MP.
      expect(amostragemPara(ladoMenor: 9000, alvo: 1600), 2);
      // Foto que já é pequena, e valores sem sentido: decodifica inteiro.
      expect(amostragemPara(ladoMenor: 1200, alvo: 1600), 1);
      expect(amostragemPara(ladoMenor: 0, alvo: 1600), 1);
      expect(amostragemPara(ladoMenor: 3000, alvo: 0), 1);
    });

    test('a amostragem sai sempre em potência de 2 (o que o BitmapFactory aceita)', () {
      for (var lado = 600; lado <= 12000; lado += 137) {
        final n = amostragemPara(ladoMenor: lado, alvo: 1600);
        expect(n & (n - 1), 0, reason: 'inSampleSize $n (lado $lado) não é potência de 2');
        // Nunca reduz abaixo do alvo.
        if (lado >= 1600) expect(lado ~/ n, greaterThanOrEqualTo(1600), reason: 'lado $lado, inSampleSize $n');
      }
    });

    test('arquivo ilegível ou que não é JPEG: decodifica inteiro (como antes)', () async {
      final tmp = await Directory.systemTemp.createTemp('amostra_');
      try {
        final naoJpeg = File('${tmp.path}/x.jpg')..writeAsBytesSync([1, 2, 3, 4, 5]);
        expect(await amostragemDoArquivo(naoJpeg.path, 1600), 1);
        expect(await amostragemDoArquivo('${tmp.path}/nao_existe.jpg', 1600), 1);
      } finally {
        await tmp.delete(recursive: true);
      }
    });
  });

  group('bilhete da foto pendente', () {
    test('vai e volta com o que o preparo precisa; o que é só da sessão não vai', () {
      final pedido = PedidoFoto(
        id: 'abc',
        caminho: '/app/fotos_pendentes/abc.jpg',
        vistoriaId: 'v1',
        ambiente: 'Cozinha',
        item: 'Pia/Gabinete',
        itemId: 'i1',
        lente: '0,6',
        graus: 90,
        capturadaEm: DateTime(2026, 12, 21, 10, 25),
        marcacao: 'Canto 1',
        msLivre: 88,
      );
      final m = pedido.paraMapa();
      expect(m['item_id'], 'i1');
      expect(m['graus'], 90);
      expect(m['marcacao'], 'Canto 1');
      // O tempo do botão é desta sessão: não faz sentido guardar no bilhete.
      expect(m.containsKey('ms_livre'), isFalse);
      final lido = PedidoFoto.deMapa((jsonDecode(jsonEncode(m)) as Map).cast<String, Object?>())!;
      expect(lido.id, 'abc');
      expect(lido.vistoriaId, 'v1');
      expect(lido.item, 'Pia/Gabinete');
      expect(lido.lente, '0,6');
      expect(lido.graus, 90);
      expect(lido.marcacao, 'Canto 1');
      expect(lido.msLivre, isNull);
      expect(lido.movimento, isNull);
      expect(lido.capturadaEm, DateTime(2026, 12, 21, 10, 25));
    });

    test('bilhete sem id ou sem caminho não vira foto', () {
      expect(PedidoFoto.deMapa({'caminho': '/x.jpg'}), isNull);
      expect(PedidoFoto.deMapa({'id': 'a'}), isNull);
      expect(PedidoFoto.deMapa({'id': '', 'caminho': '/x.jpg'}), isNull);
    });
  });

  group('fila de fotos: nunca perder foto', () {
    late Directory tmp;
    late _RegistroMemoria registro;
    late CofreFotos cofre;
    late FilaFotos fila;
    late List<(PedidoFoto, FotoSalva?, FimDaFoto)> terminadas;
    late List<String> avisos;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('fila_');
      registro = _RegistroMemoria();
      cofre = CofreFotos(raiz: tmp, registro: registro);
      terminadas = [];
      avisos = [];
      fila = FilaFotos(
        cofre: cofre,
        agrupar: (_) async => 0,
        pasta: Directory('${tmp.path}/fotos_pendentes'),
      );
      fila.aoTerminar = (pedido, foto, fim) {
        terminadas.add((pedido, foto, fim));
      };
      fila.aoAvisar = avisos.add;
    });
    tearDown(() async => tmp.delete(recursive: true));

    Future<File> daCamera(String nome) async {
      final f = File('${tmp.path}/cache/$nome');
      await f.parent.create(recursive: true);
      await f.writeAsBytes(_jpeg(), flush: true);
      return f;
    }

    test('entrar tira o cru do cache da câmera e põe na pasta do app', () async {
      final cru = await daCamera('IMG_1.jpg');
      final pedido = await fila.entrar(
        caminhoDaCamera: cru.path,
        vistoriaId: 'v1',
        ambiente: 'Cozinha',
        item: 'Pia/Gabinete',
        itemId: 'i1',
        lente: '0,6',
        graus: 90,
        capturadaEm: DateTime(2026, 12, 21, 10, 25),
        marcacao: 'Canto 1',
        msLivre: 88,
      );
      // O cache do sistema pode ser limpo a qualquer hora: o cru não fica lá.
      expect(await cru.exists(), isFalse);
      expect(pedido.caminho, startsWith(fila.pasta.path));
      expect(pedido.msLivre, 88);
      await fila.aoEsvaziar();
    });

    test('preparo que falha guarda a foto CRUA no cofre e avisa o revisor', () async {
      // Sem o compressor nativo (não existe no teste), o preparo falha: a foto
      // tem de entrar na vistoria assim mesmo, byte por byte como veio.
      final cru = await daCamera('IMG_2.jpg');
      final bytes = await cru.readAsBytes();
      await fila.entrar(
        caminhoDaCamera: cru.path,
        vistoriaId: 'v1',
        ambiente: 'Sala',
        item: 'Teto',
        itemId: 'i2',
        lente: '1',
        graus: 0,
        capturadaEm: DateTime(2026, 12, 21, 10, 26),
      );
      await fila.aoEsvaziar();

      expect(terminadas, hasLength(1));
      expect(terminadas.single.$3, FimDaFoto.crua);
      expect(terminadas.single.$1.itemId, 'i2');
      final foto = terminadas.single.$2!;
      expect(registro.fotos.map((f) => f.id), [foto.id]);
      expect(await File(foto.caminho).readAsBytes(), bytes, reason: 'nenhum byte da foto se perde');
      expect(await CofreFotos.integra(foto), isTrue);
      expect(avisos.single, contains('sem o tratamento'));
      // Nada fica para trás na pasta de pendentes.
      expect(await fila.pasta.list().isEmpty, isTrue);
      expect(fila.naFila, 0);
    });

    test('app fechado no meio: retomar acha o que ficou e termina o serviço', () async {
      // Simula o que fica no disco quando o app morre depois do `entrar`.
      await fila.pasta.create(recursive: true);
      final cru = File('${fila.pasta.path}/abc.jpg');
      await cru.writeAsBytes(_jpeg(), flush: true);
      await File('${fila.pasta.path}/abc.json').writeAsString(jsonEncode({
        'id': 'abc',
        'caminho': cru.path,
        'vistoria_id': 'v9',
        'ambiente': 'Quarto',
        'item': 'Janela',
        'item_id': 'i9',
        'lente': '1',
        'marcacao': null,
        'graus': 0,
        'capturada_em': DateTime(2026, 12, 20, 9).toUtc().toIso8601String(),
      }));

      expect(await fila.retomar(), 1);
      await fila.aoEsvaziar();

      expect(registro.fotos.single.id, 'abc');
      expect(registro.fotos.single.itemId, 'i9');
      expect(await fila.pasta.list().isEmpty, isTrue);
    });

    test('bilhete sem a foto (já guardada antes) só é limpo, sem repetir a foto', () async {
      await fila.pasta.create(recursive: true);
      await File('${fila.pasta.path}/sumiu.json').writeAsString(jsonEncode({
        'id': 'sumiu',
        'caminho': '${fila.pasta.path}/sumiu.jpg',
        'vistoria_id': 'v1',
        'item_id': 'i1',
      }));
      await File('${fila.pasta.path}/estragado.json').writeAsString('{ isto não é json');

      expect(await fila.retomar(), 0);
      expect(await File('${fila.pasta.path}/sumiu.json').exists(), isFalse);
      expect(registro.fotos, isEmpty);
    });

    test('uma rajada de 10 fotos entra inteira na vistoria', () async {
      for (var n = 0; n < 10; n++) {
        final cru = await daCamera('IMG_r$n.jpg');
        await fila.entrar(
          caminhoDaCamera: cru.path,
          vistoriaId: 'v1',
          ambiente: 'Sala',
          item: 'Paredes',
          itemId: 'i1',
          lente: '1',
          graus: 0,
          capturadaEm: DateTime(2026, 12, 21, 10, 30, n),
        );
      }
      await fila.aoEsvaziar();
      expect(registro.fotos, hasLength(10));
      expect(registro.fotos.map((f) => f.id).toSet(), hasLength(10));
      expect(await fila.pasta.list().isEmpty, isTrue);
      expect(fila.ocupada, isFalse);
    });
  });
}
