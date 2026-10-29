import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';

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

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('cofre_'));
  tearDown(() async => tmp.delete(recursive: true));

  test('grava, registra com hash e remove o arquivo da câmera', () async {
    final origem = File('${tmp.path}/camera_tmp.jpg');
    final dados = List<int>.generate(5000, (i) => i % 256);
    await origem.writeAsBytes(dados);
    final registro = _RegistroMemoria();
    final cofre = CofreFotos(raiz: tmp, registro: registro);

    final foto = await cofre.guardar(
      origem: origem, id: 'f1', vistoriaId: 'v1', ambiente: 'Sala', item: 'Teto', itemId: 'i1', lente: '0,5');

    expect(await File(foto.caminho).readAsBytes(), dados);
    expect(foto.sha256, sha256.convert(dados).toString());
    expect(foto.caminho, endsWith('vistorias${Platform.pathSeparator}v1${Platform.pathSeparator}fotos${Platform.pathSeparator}f1.jpg'));
    expect(await origem.exists(), isFalse);
    expect(await File('${foto.caminho}.parcial').exists(), isFalse);
    expect(await registro.pendentesDeEnvio('v1'), hasLength(1));
    expect(await CofreFotos.integra(foto), isTrue);
  });

  test('foto importada da galeria não é apagada de lá; excluir remove arquivo e registro', () async {
    final origem = File('${tmp.path}/galeria.jpg')..writeAsBytesSync([7, 7, 7]);
    final registro = _RegistroMemoria();
    final cofre = CofreFotos(raiz: tmp, registro: registro);
    final foto = await cofre.guardar(
        origem: origem, id: 'g1', vistoriaId: 'v1', ambiente: 'Sala', item: 'Paredes', itemId: 'i3',
        lente: 'celular', origemFoto: 'galeria', origemId: 'asset-9', marcacao: 'Tomada', apagarOrigem: false);
    expect(await origem.exists(), isTrue);
    expect(foto.paraMapa()['origem_id'], 'asset-9');
    expect(foto.paraMapa()['marcacao'], 'Tomada');
    await cofre.excluir(foto);
    expect(await File(foto.caminho).exists(), isFalse);
    expect(registro.fotos, isEmpty);
  });

  test('integridade detecta arquivo alterado', () async {
    final origem = File('${tmp.path}/c.jpg')..writeAsBytesSync([1, 2, 3]);
    final foto = await CofreFotos(raiz: tmp, registro: _RegistroMemoria()).guardar(
        origem: origem, id: 'f2', vistoriaId: 'v1', ambiente: 'Sala', item: 'Piso', itemId: 'i2', lente: '1');
    await File(foto.caminho).writeAsBytes([9, 9, 9]);
    expect(await CofreFotos.integra(foto), isFalse);
  });
}
