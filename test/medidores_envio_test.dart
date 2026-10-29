import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

void main() {
  const v = 'v1';
  Medidor m(TipoMedidor t, {bool naoPossui = false}) => Medidor(vistoriaId: v, tipo: t, naoPossui: naoPossui);

  test('sem medidores informados, não pode enviar', () {
    expect(faltasMedidores(const [], (_) => 0), isNotEmpty);
  });

  test('cada medidor precisa de 2 fotos; a lista diz quais faltam', () {
    final ms = [m(TipoMedidor.energia), m(TipoMedidor.agua), m(TipoMedidor.gas)];
    final fotos = {ms[0].itemId: 2, ms[1].itemId: 1};
    final f = faltasMedidores(ms, (id) => fotos[id] ?? 0);
    expect(f, hasLength(2));
    expect(f[0], contains('água: 1 de 2'));
    expect(f[1], contains('gás: 0 de 2'));
  });

  test('"não possui" dispensa as fotos', () {
    final ms = [m(TipoMedidor.energia), m(TipoMedidor.agua), m(TipoMedidor.gas, naoPossui: true)];
    expect(faltasMedidores(ms, (_) => 2), isEmpty);
  });
}
