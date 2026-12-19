import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/desempenho.dart';
import 'package:renova_vistoria/dominio/lentes.dart';
import 'package:renova_vistoria/telas/preparar_celular_page.dart';

const _gb = 1024 * 1024 * 1024;

class _RegistroMemoria implements RegistroFotos {
  final fotos = <FotoSalva>[];
  @override
  Future<void> inserir(FotoSalva foto) async => fotos.add(foto);
  @override
  Future<List<FotoSalva>> pendentesDeEnvio(String vistoriaId) async => fotos;
  @override
  Future<void> excluir(String id) async => fotos.removeWhere((f) => f.id == id);
}

void main() {
  group('desempenho pelo aparelho', () {
    test('4 GB (o Android informa ~3,7 GB) → lento', () {
      expect(nivelPorAparelho(memoriaBytes: (3.7 * _gb).round(), nucleos: 8), Nivel.lento);
    });

    test('6 GB → médio; 8 GB → rápido', () {
      expect(nivelPorAparelho(memoriaBytes: (5.6 * _gb).round(), nucleos: 8), Nivel.medio);
      expect(nivelPorAparelho(memoriaBytes: (7.4 * _gb).round(), nucleos: 8), Nivel.rapido);
    });

    test('até 6 núcleos → lento mesmo com bastante memória', () {
      expect(nivelPorAparelho(memoriaBytes: 8 * _gb, nucleos: 6), Nivel.lento);
      expect(nivelPorAparelho(memoriaBytes: 8 * _gb, nucleos: 4), Nivel.lento);
    });

    test('valores desconhecidos não pesam', () {
      expect(nivelPorAparelho(memoriaBytes: 0, nucleos: 0), Nivel.rapido);
      expect(nivelPorAparelho(memoriaBytes: 0, nucleos: 8), Nivel.rapido);
      expect(nivelPorAparelho(memoriaBytes: 3 * _gb, nucleos: 0), Nivel.lento);
    });

    test('vale o pior entre o medido e o aparelho', () {
      expect(piorNivel(Nivel.rapido, Nivel.lento), Nivel.lento);
      expect(piorNivel(Nivel.medio, Nivel.rapido), Nivel.medio);
      expect(piorNivel(Nivel.rapido, Nivel.rapido), Nivel.rapido);
    });

    test('perfis de foto mais leves e paralelismo da importação', () {
      expect(perfilFoto(Nivel.rapido), (ladoMenor: 1600, qualidade: 80));
      expect(perfilFoto(Nivel.medio), (ladoMenor: 1080, qualidade: 80));
      expect(perfilFoto(Nivel.lento), (ladoMenor: 1080, qualidade: 77));
      expect(paralelismoImportacao(Nivel.rapido), 3);
      expect(paralelismoImportacao(Nivel.lento), 1);
    });
  });

  group('miniaturas', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('mini_'));
    tearDown(() async => tmp.delete(recursive: true));

    test('nome: mesmo nome base com .mini.jpg', () {
      expect(nomeMiniatura('/a/vistorias/v1/fotos/abc.jpg'), '/a/vistorias/v1/fotos/abc.mini.jpg');
      expect(nomeMiniatura('fotos/x.y.jpg'), 'fotos/x.y.mini.jpg');
    });

    test('guardar gera a miniatura; sem ela, miniatura = a própria foto', () async {
      final jpeg = Uint8List.fromList(img.encodeJpg(img.Image(width: 900, height: 1200), quality: 80));
      final cofre = CofreFotos(raiz: tmp, registro: _RegistroMemoria());
      final foto = await cofre.guardar(
          dados: jpeg, id: 'f1', vistoriaId: 'v1', ambiente: 'Sala', item: 'Teto', itemId: 'i1', lente: '1');

      expect(foto.miniatura, nomeMiniatura(foto.caminho));
      expect(foto.temMiniatura, isTrue);
      final mini = img.decodeJpg(await File(foto.miniatura).readAsBytes())!;
      expect(mini.width, ladoMiniatura); // lado menor
      expect(mini.height, 320);

      await cofre.excluir(foto);
      expect(await File(nomeMiniatura(foto.caminho)).exists(), isFalse);
    });

    test('arquivo que não é imagem: guarda a foto mesmo sem miniatura', () async {
      final cofre = CofreFotos(raiz: tmp, registro: _RegistroMemoria());
      final foto = await cofre.guardar(
          dados: Uint8List.fromList([1, 2, 3]), id: 'f2', vistoriaId: 'v1', ambiente: 'Sala', item: 'Piso', itemId: 'i2',
          lente: '1');
      expect(await File(foto.caminho).exists(), isTrue);
      expect(foto.miniatura, foto.caminho);
      expect(foto.temMiniatura, isFalse);
    });

    test('foto antiga ganha miniatura sob demanda', () async {
      final caminho = '${tmp.path}/antiga.jpg';
      await File(caminho).writeAsBytes(img.encodeJpg(img.Image(width: 1600, height: 1200)));
      expect(await CofreFotos.gerarMiniatura(caminho), isTrue);
      final mini = img.decodeJpg(await File(nomeMiniatura(caminho)).readAsBytes())!;
      expect(mini.height, ladoMiniatura); // paisagem: lado menor é a altura
    });
  });

  group('grande-angular', () {
    test('zoom mínimo < 1 na principal → por zoom', () {
      final g = avaliarGrandeAngular([const CameraTraseira('0', zoomMinimo: 0.6, focalEq: 26)]);
      expect(g.modo, ModoGrande.zoom);
      expect(g.exposta, isTrue);
      expect(g.rotulo, '0,6');
    });

    test('outra traseira mais aberta → troca de câmera; macro fica de fora', () {
      final g = avaliarGrandeAngular(const [
        CameraTraseira('0', focalEq: 26),
        CameraTraseira('2', focalEq: 30), // macro / profundidade
        CameraTraseira('3', focalEq: 15),
      ]);
      expect(g.modo, ModoGrande.outraCamera);
      expect(g.idCamera, '3');
      expect(g.idPrincipal, '0');
      expect(g.rotulo, '0,6');
    });

    test('Xiaomi que esconde a ultra-wide → câmera do celular', () {
      expect(avaliarGrandeAngular(const [CameraTraseira('0', focalEq: 26), CameraTraseira('2', focalEq: 28)]).exposta,
          isFalse);
      expect(avaliarGrandeAngular(const []).exposta, isFalse);
      expect(avaliarGrandeAngular(const [CameraTraseira('0'), CameraTraseira('1')]).exposta, isFalse);
    });

    test('guarda e lê de volta', () {
      const g = GrandeAngular(ModoGrande.outraCamera, idPrincipal: '0', idCamera: '3', fator: 0.55);
      final lido = GrandeAngular.deMapa(g.paraMapa());
      expect(lido.modo, ModoGrande.outraCamera);
      expect(lido.idCamera, '3');
      expect(lido.fator, 0.55);
      expect(GrandeAngular.deMapa(const {}).exposta, isFalse);
    });

    test('rótulo pelo fator', () {
      expect(rotuloFator(0.5), '0,5');
      expect(rotuloFator(0.58), '0,6');
      expect(rotuloFator(0.3), '0,5');
      expect(rotuloFator(0.95), '0,9');
      expect(opcoesDeLente(temUltraWideSeparada: false, zoomMinimo: 0.6, zoomMaximo: 8, rotuloGrande: '0,6').first.rotulo,
          '0,6');
    });
  });

  group('preparar o celular', () {
    test('itens da Xiaomi só em Xiaomi/Redmi/POCO', () {
      expect(liberacoesDoAparelho(xiaomi: false), isNot(contains(Liberacao.inicioAutomatico)));
      expect(liberacoesDoAparelho(xiaomi: false).length, 8);
      expect(liberacoesDoAparelho(xiaomi: true).last, Liberacao.janelasSegundoPlano);
      expect(liberacoesDoAparelho(xiaomi: true).length, 10);
    });

    test('faltando: verificáveis pelo estado, Xiaomi pela confirmação', () {
      final estado = {
        'camera': true,
        'microfone': true,
        'localizacao': false,
        'fotos': true,
        'notificacoes': true,
        'sobreposicao': true,
        'gerenciarMidia': true,
        'bateria': false,
      };
      expect(liberacoesQueFaltam(estado: estado, confirmadas: const {}, xiaomi: false),
          [Liberacao.localizacao, Liberacao.bateria]);
      expect(
          liberacoesQueFaltam(estado: estado, confirmadas: const {'inicioAutomatico'}, xiaomi: true),
          [Liberacao.localizacao, Liberacao.bateria, Liberacao.janelasSegundoPlano]);
    });
  });
}
