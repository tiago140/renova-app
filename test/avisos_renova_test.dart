import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/avisos_renova.dart';

void main() {
  group('avisos da Renova (rv_app_avisos)', () {
    test('lê a lista do servidor', () {
      final l = lerAvisos('[{"id":"a1","titulo":"Lembrete","texto":"Fotografe as chaves.","em":"2026-11-25T21:00:00Z"}]');
      expect(l, hasLength(1));
      expect(l.single.id, 'a1');
      expect(l.single.titulo, 'Lembrete');
      expect(l.single.texto, 'Fotografe as chaves.');
    });

    test('sem título vira "Aviso da Renova"; sem id ou sem texto fica de fora', () {
      final l = lerAvisos('[{"id":"a1","texto":" Confira os medidores. "},{"id":"","texto":"x"},{"id":"a3","texto":"  "},7]');
      expect(l, hasLength(1));
      expect(l.single.titulo, 'Aviso da Renova');
      expect(l.single.texto, 'Confira os medidores.');
    });

    test('resposta que não é lista (erro do servidor, texto solto) não quebra', () {
      expect(lerAvisos('{"message":"erro"}'), isEmpty);
      expect(lerAvisos('não é json'), isEmpty);
      expect(lerAvisos(''), isEmpty);
    });
  });
}
