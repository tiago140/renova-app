import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/rastreio.dart';

void main() {
  test('a tarefa só repete a posição se o app não mandou há pouco', () {
    final agora = DateTime.utc(2027, 1, 1, 12);
    expect(posicaoRecente('2027-01-01T11:59:00Z', agora), isTrue);
    expect(posicaoRecente('2027-01-01T11:55:00Z', agora), isFalse);
    expect(posicaoRecente('', agora), isFalse);
    // Relógio do celular adiantado e depois corrigido: não pode calar a posição por horas.
    expect(posicaoRecente('2027-01-01T15:00:00Z', agora), isFalse);
  });
}
