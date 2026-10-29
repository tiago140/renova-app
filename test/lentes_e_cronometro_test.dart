import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/cronometro.dart';
import 'package:renova_vistoria/dominio/lentes.dart';

void main() {
  group('lentes', () {
    test('iPhone com ultra-wide separada: 0,5× troca de câmera', () {
      final o = opcoesDeLente(temUltraWideSeparada: true, zoomMinimo: 1, zoomMaximo: 10);
      expect(o.map((e) => e.rotulo), ['0,5', '1', '2']);
      expect(o.first.modo, ModoLente.cameraUltraWide);
    });

    test('Android com câmera lógica (zoom mínimo 0,6): 0,5× por zoom', () {
      final o = opcoesDeLente(temUltraWideSeparada: false, zoomMinimo: 0.6, zoomMaximo: 8);
      expect(o.first.rotulo, '0,5');
      expect(o.first.modo, ModoLente.zoom);
      expect(o.first.zoom, 0.6);
    });

    test('aparelho que não libera ultra-wide: sem 0,5×', () {
      final o = opcoesDeLente(temUltraWideSeparada: false, zoomMinimo: 1, zoomMaximo: 1.5);
      expect(o.map((e) => e.rotulo), ['1']);
    });
  });

  group('cronômetro', () {
    test('calcula pelo início gravado', () {
      final inicio = DateTime(2026, 10, 25, 9, 0, 0);
      final c = Cronometro(inicio: inicio);
      expect(Cronometro.formatar(c.decorrido(DateTime(2026, 10, 25, 9, 42, 18))), '42:18');
      expect(Cronometro.formatar(c.decorrido(DateTime(2026, 10, 25, 10, 12, 40))), '1:12:40');
    });

    test('para no fim', () {
      final c = Cronometro(inicio: DateTime(2026, 1, 1, 8), fim: DateTime(2026, 1, 1, 9, 30));
      expect(c.decorrido(DateTime(2026, 1, 1, 18)), const Duration(hours: 1, minutes: 30));
    });
  });
}
