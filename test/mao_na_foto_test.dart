import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/mao_na_foto.dart';

void main() {
  test('joinha: mão com confiança alta é recusada', () {
    expect(maoNaFoto([('Room', 0.9), ('Hand', 0.88)]), isTrue);
  });
  test('dedo na lente: unha com confiança alta é recusada', () {
    expect(maoNaFoto([('Nail', 0.85)]), isTrue);
  });
  test('cômodo sem mão passa', () {
    expect(maoNaFoto([('Room', 0.95), ('Floor', 0.8), ('Door', 0.7)]), isFalse);
  });
  test('mão com pouca confiança passa (evita recusar foto boa)', () {
    expect(maoNaFoto([('Hand', 0.6), ('Nail', 0.7)]), isFalse);
  });
  test('sem rótulos (detector indisponível) não recusa', () {
    expect(maoNaFoto(const []), isFalse);
  });
}
