import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/geofence.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

void main() {
  group('trava de GPS ao iniciar', () {
    test('liberado pela equipe sempre pode', () {
      final r = verificarInicio(liberado: true, alvoLatitude: -23.5, alvoLongitude: -47.4, latitude: -22.0, longitude: -47.0);
      expect(r.permitido, isTrue);
      expect(r.motivo, MotivoInicio.liberado);
    });

    test('sem coordenadas do imóvel não trava', () {
      final r = verificarInicio(liberado: false, alvoLatitude: null, alvoLongitude: null, latitude: -23.5, longitude: -47.4);
      expect(r.permitido, isTrue);
      expect(r.motivo, MotivoInicio.semCoordenadas);
    });

    test('sem GPS do celular trava', () {
      final r = verificarInicio(liberado: false, alvoLatitude: -23.5, alvoLongitude: -47.4, latitude: null, longitude: null);
      expect(r.permitido, isFalse);
      expect(r.motivo, MotivoInicio.semGps);
    });

    test('dentro de 150 m passa e fora trava', () {
      final perto = verificarInicio(liberado: false, alvoLatitude: -23.5, alvoLongitude: -47.4, latitude: -23.5005, longitude: -47.4);
      expect(perto.permitido, isTrue);
      final longe = verificarInicio(liberado: false, alvoLatitude: -23.5, alvoLongitude: -47.4, latitude: -23.52, longitude: -47.4);
      expect(longe.permitido, isFalse);
      expect(longe.motivo, MotivoInicio.foraDoRaio);
    });

    test('a precisão do GPS é descontada, no máximo 100 m', () {
      // ~222 m do alvo: com precisão de 100 m passa (222 - 100 <= 150); com 20 m não.
      final impreciso = verificarInicio(liberado: false, alvoLatitude: -23.5, alvoLongitude: -47.4, latitude: -23.502, longitude: -47.4, precisao: 100);
      expect(impreciso.permitido, isTrue);
      final preciso = verificarInicio(liberado: false, alvoLatitude: -23.5, alvoLongitude: -47.4, latitude: -23.502, longitude: -47.4, precisao: 20);
      expect(preciso.permitido, isFalse);
    });
  });

  group('medidor obrigatório ao iniciar', () {
    final medidores = [
      for (final t in TipoMedidor.values) Medidor(vistoriaId: 'v1', tipo: t),
    ];

    test('sem foto nenhuma faltam os três', () {
      expect(faltasInicioMedidores(medidores, (_) => 0).length, 3);
    });

    test('uma foto em cada (medidor ou comprovação) basta', () {
      expect(faltasInicioMedidores(medidores, (_) => 1), isEmpty);
    });

    test('falta só o de gás', () {
      final f = faltasInicioMedidores(medidores, (id) => id.endsWith(':gas') ? 0 : 1);
      expect(f.map((x) => x.tipo), [TipoMedidor.gas]);
    });
  });
}
