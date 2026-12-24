// Foto sem imagem refeita sozinha (pedido do Tiago, 24/12/2026): a regra pura, a vez do disparo e a troca na fila.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/fila_fotos.dart';
import 'package:renova_vistoria/dados/processador_foto.dart';
import 'package:renova_vistoria/dominio/foto_refeita.dart';

Uint8List _lisa(int r, int g, int b) {
  final i = img.Image(width: 120, height: 90);
  img.fill(i, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodeJpg(i, quality: 72));
}

Uint8List _comImagem({int base = 40, int passo = 15}) {
  final i = img.Image(width: 120, height: 90);
  for (final p in i) {
    p
      ..r = base + (p.x ~/ 8) * passo
      ..g = base + (p.y ~/ 8) * passo
      ..b = base;
  }
  return Uint8List.fromList(img.encodeJpg(i, quality: 90));
}

class _Registro implements RegistroFotos {
  final fotos = <FotoSalva>[];
  final escondidas = <String>{};
  Iterable<FotoSalva> get aVista => fotos.where((f) => !f.oculta && !escondidas.contains(f.id));
  @override
  Future<void> inserir(FotoSalva foto) async => fotos.add(foto);
  @override
  Future<List<FotoSalva>> pendentesDeEnvio(String vistoriaId) async => fotos;
  @override
  Future<void> excluir(String id) async => fotos.removeWhere((f) => f.id == id);
}

void main() {
  group('toda de uma cor só', () {
    test('preta, branca, verde ou cinza: sem imagem', () {
      for (final f in [_lisa(0, 0, 0), _lisa(255, 255, 255), _lisa(0, 135, 0), _lisa(128, 128, 128)]) {
        expect(miniaturaDeUmaCorSo(f), isTrue);
      }
    });
    test('foto apenas escura, com variação, tem imagem', () {
      expect(miniaturaDeUmaCorSo(_comImagem(base: 2, passo: 1)), isFalse);
    });
    test('um ponto de luz no escuro já é imagem', () {
      expect(umaCorSo([for (var i = 0; i < 500; i++) (2, 2, 2), (30, 30, 30)]), isFalse);
    });
    test('a folga do arquivo comprimido não conta como imagem', () {
      expect(umaCorSo([(10, 10, 10), (11, 9, 10), (10, 11, 11)]), isTrue);
    });
    test('na dúvida, tem imagem', () {
      expect(umaCorSo(const []), isFalse);
      expect(miniaturaDeUmaCorSo(Uint8List.fromList([1, 2, 3])), isFalse);
      expect(analisarFoto((mini: null, foto: _lisa(0, 0, 0))).semImagem, isFalse);
    });
  });

  group('quando tirar outra', () {
    bool deve({
      int feitas = 0,
      Duration desde = const Duration(seconds: 1),
      bool aberta = true,
      bool item = true,
      bool lente = true,
      bool video = false,
      bool trocando = false,
    }) =>
        deveRefazer(
            tentativasFeitas: feitas,
            desdeOToque: desde,
            cameraAberta: aberta,
            mesmoItem: item,
            mesmaLente: lente,
            modoVideo: video,
            trocandoDeLente: trocando);

    test('no máximo 2 novas tentativas', () {
      expect(deve(), isTrue);
      expect(deve(feitas: 1), isTrue);
      expect(deve(feitas: 2), isFalse);
    });
    test('câmera fechada, outro item, outra lente, vídeo ou troca de lente: não refaz', () {
      expect(deve(aberta: false), isFalse);
      expect(deve(item: false), isFalse);
      expect(deve(lente: false), isFalse);
      expect(deve(video: true), isFalse);
      expect(deve(trocando: true), isFalse);
    });
    test('demorou demais: não refaz', () => expect(deve(desde: prazoParaRefazer), isFalse));

    test('a foto do vistoriador passa na frente', () async {
      var ocupada = true, livre = false;
      final vez = esperarVezDeRefazer(
          pode: () => true, ocupada: () => ocupada, passo: const Duration(milliseconds: 5))
        ..then((_) => livre = true).ignore();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(livre, isFalse);
      ocupada = false;
      expect(await vez, isTrue);
    });
    test('a condição caiu enquanto esperava: desiste', () async {
      var pode = true;
      final vez = esperarVezDeRefazer(
          pode: () => pode, ocupada: () => true, passo: const Duration(milliseconds: 5));
      pode = false;
      expect(await vez, isFalse);
    });
  });

  group('a troca na fila', () {
    late Directory tmp;
    late _Registro registro;
    late FilaFotos fila;
    late List<String> avisos;
    late List<(PedidoFoto, FotoSalva?, FimDaFoto)> fins;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('refeita_');
      registro = _Registro();
      avisos = [];
      fins = [];
      fila = FilaFotos(
        cofre: CofreFotos(raiz: tmp, registro: registro),
        agrupar: (_) async => 0,
        pasta: Directory('${tmp.path}/fotos_pendentes'),
        esconder: (id) async => registro.escondidas.add(id),
        processar: (caminho, {rotacao = 0}) async {
          final bytes = await File(caminho).readAsBytes();
          final a = analisarFoto((mini: bytes, foto: bytes));
          return FotoProcessada(bytes, a.hash, a.nitidez,
              miniatura: bytes, sha256: a.sha256, brilho: a.brilho, claro: a.claro, semImagem: a.semImagem);
        },
      )
        ..aoAvisar = avisos.add
        ..aoTerminar = (p, f, fim) => fins.add((p, f, fim));
    });
    tearDown(() async => tmp.delete(recursive: true));

    var n = 0;
    Future<PedidoFoto> entrar(Uint8List bytes, {PedidoFoto? refaz}) async {
      final f = File('${tmp.path}/cache/CAP${n++}.jpg');
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: true);
      return fila.entrar(
        caminhoDaCamera: f.path,
        vistoriaId: 'v1',
        ambiente: 'Sala',
        item: 'Paredes',
        itemId: 'i1',
        lente: '1',
        graus: 0,
        capturadaEm: refaz?.capturadaEm ?? DateTime.now(),
        marcacao: 'Canto 1',
        refazId: refaz == null ? null : refaz.refazId ?? refaz.id,
        tentativa: refaz == null ? 0 : refaz.tentativa + 1,
      );
    }

    /// A câmera do teste: devolve [novas], uma por tentativa, com a regra de verdade para o limite.
    void camera(List<Uint8List> novas) {
      fila.aoSairSemImagem = (p) {
        final vai = deveRefazer(
            tentativasFeitas: p.tentativa,
            desdeOToque: Duration.zero,
            cameraAberta: true,
            mesmoItem: true,
            mesmaLente: true,
            modoVideo: false,
            trocandoDeLente: false);
        if (vai) entrar(novas.removeAt(0), refaz: p).ignore();
        return vai;
      };
    }

    Future<void> terminar(int quantas) async {
      final fim = DateTime.now().add(const Duration(seconds: 20));
      while (fins.length < quantas && DateTime.now().isBefore(fim)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await fila.aoEsvaziar();
      expect(fins, hasLength(quantas));
    }

    test('saiu boa: entra no lugar, com a mesma marcação e hora; a vazia fica guardada, escondida e sem aviso', () async {
      camera([_comImagem()]);
      final vazia = await entrar(_lisa(0, 0, 0));
      await terminar(2);
      final boa = registro.aVista.single;
      expect(boa.id, isNot(vazia.id));
      expect(boa.marcacao, 'Canto 1');
      expect(boa.capturadaEm, vazia.capturadaEm);
      expect(fins.last.$1.refazId, vazia.id);
      expect(registro.escondidas, {vazia.id});
      final guardada = registro.fotos.firstWhere((f) => f.id == vazia.id);
      expect(await CofreFotos.integra(guardada), isTrue, reason: 'a foto vazia nunca é apagada');
      expect(avisos, isEmpty);
    });

    test('boa só na segunda: a primeira e a primeira tentativa ficam escondidas', () async {
      camera([_lisa(0, 0, 0), _comImagem()]);
      await entrar(_lisa(0, 0, 0));
      await terminar(3);
      expect(registro.fotos, hasLength(3));
      expect(registro.aVista.single.id, fins.last.$2!.id);
      expect(avisos, isEmpty);
    });

    test('nenhuma saiu: para em 2, a primeira continua à vista, um aviso só, nada apagado', () async {
      final novas = [_lisa(0, 0, 0), _lisa(0, 0, 0), _comImagem()];
      camera(novas);
      final vazia = await entrar(_lisa(0, 0, 0));
      await terminar(3);
      expect(novas, hasLength(1), reason: 'não houve terceira tentativa');
      expect(registro.aVista.single.id, vazia.id);
      expect(registro.fotos, hasLength(3));
      for (final f in registro.fotos) {
        expect(await CofreFotos.integra(f), isTrue);
      }
      expect(avisos, hasLength(1));
    });

    test('sem câmera para tirar outra: como sempre foi, guardada e com o aviso na hora', () async {
      final vazia = await entrar(_lisa(0, 0, 0));
      await terminar(1);
      expect(registro.aVista.single.id, vazia.id);
      expect(avisos, hasLength(1));
    });

    test('a câmera aceitou e depois desistiu: o aviso sai uma vez', () async {
      fila.aoSairSemImagem = (_) => true;
      final vazia = await entrar(_lisa(0, 0, 0));
      await terminar(1);
      expect(avisos, isEmpty);
      fila.desistirDeRefazer(vazia);
      fila.desistirDeRefazer(vazia);
      expect(avisos, hasLength(1));
    });

    test('foto apenas escura não pede outra', () async {
      var pediu = false;
      fila.aoSairSemImagem = (_) => pediu = true;
      await entrar(_comImagem(base: 2, passo: 1));
      await terminar(1);
      expect(pediu, isFalse);
      expect(registro.aVista, hasLength(1));
    });

    test('o bilhete guarda a troca: app fechado no meio termina na próxima abertura', () async {
      await fila.pasta.create(recursive: true);
      final pedido = PedidoFoto(
        id: 'nova',
        caminho: '${fila.pasta.path}/nova.jpg',
        vistoriaId: 'v1',
        ambiente: 'Sala',
        item: 'Paredes',
        itemId: 'i1',
        lente: '1',
        graus: 0,
        capturadaEm: DateTime(2026, 12, 24, 18),
        refazId: 'vazia',
        tentativa: 1,
      );
      await File(pedido.caminho).writeAsBytes(_comImagem(), flush: true);
      await File('${fila.pasta.path}/nova.json').writeAsString(jsonEncode(pedido.paraMapa()));
      expect(await fila.retomar(), 1);
      await terminar(1);
      expect(fins.single.$1.tentativa, 1);
      expect(registro.escondidas, {'vazia'});
      expect(registro.aVista.single.id, 'nova');
    });
  });
}
