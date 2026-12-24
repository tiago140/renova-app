import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/lentes.dart';
import 'package:renova_vistoria/dominio/vez_da_camera.dart';

void main() {
  group('VezDaCamera', () {
    test('a nova câmera só abre depois de a antiga soltar', () async {
      final vez = VezDaCamera();
      final ordem = <String>[];
      final soltou = Completer<void>();
      final a = vez.fazer(() async {
        await soltou.future;
        ordem.add('soltou');
      });
      final b = vez.fazer(() async => ordem.add('abriu'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ordem, isEmpty);
      soltou.complete();
      await Future.wait([a, b]);
      expect(ordem, ['soltou', 'abriu']);
    });

    test('erro em uma não derruba a próxima', () async {
      final vez = VezDaCamera();
      final ruim = vez.fazer<int>(() async => throw StateError('x'));
      final boa = vez.fazer(() async => 7);
      await expectLater(ruim, throwsStateError);
      expect(await boa, 7);
    });

    test('câmera travada não prende a fila para sempre', () async {
      final vez = VezDaCamera(esperaMaxima: const Duration(milliseconds: 40));
      unawaited(vez.fazer(() => Completer<void>().future));
      expect(await vez.fazer(() async => 'abriu').timeout(const Duration(seconds: 2)), 'abriu');
    });
  });

  group('zoom guardado (abre direto na lente certa)', () {
    test('vai e volta', () {
      final z = zoomGuardado(zoomParaGuardar(0.5, 10))!;
      expect(z.minimo, 0.5);
      expect(z.maximo, 10);
    });
    test('estragado ou vazio: mede de novo', () {
      for (final t in [null, '', '1', 'a|b', '2|1', '0|4', 'NaN|4', '1|Infinity']) {
        expect(zoomGuardado(t), isNull, reason: '$t');
      }
    });
    test('Samsung com a grande-angular separada: 0,6, 1 e 2; Xiaomi que esconde: só 1 e 2', () {
      final samsung = opcoesDeLente(temUltraWideSeparada: true, zoomMinimo: 1, zoomMaximo: 4, rotuloGrande: '0,6');
      expect(samsung.map((l) => l.rotulo), ['0,6', '1', '2']);
      expect(samsung.first.modo, ModoLente.cameraUltraWide);
      final xiaomi = opcoesDeLente(temUltraWideSeparada: false, zoomMinimo: 1, zoomMaximo: 10);
      expect(xiaomi.map((l) => l.rotulo), ['1', '2']);
    });
  });
}
