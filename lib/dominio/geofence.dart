import 'dart:math' as math;

import 'modelos.dart';

/// Distância em metros entre dois pontos (fórmula de haversine).
double distanciaMetros(double lat1, double lon1, double lat2, double lon2) {
  const raioTerra = 6371000.0;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * raioTerra * math.asin(math.min(1, math.sqrt(a)));
}

enum MotivoLocal { dentroDoRaio, excecaoDoGestor, semCoordenadas, foraDoRaio }

class ResultadoLocal {
  final bool permitido;
  final MotivoLocal motivo;
  final double? distancia;

  const ResultadoLocal(this.permitido, this.motivo, [this.distancia]);

  String get mensagem => switch (motivo) {
        MotivoLocal.dentroDoRaio => 'No endereço do imóvel (${formatarDistancia(distancia!)}).',
        MotivoLocal.excecaoDoGestor => 'Liberado pelo gestor para concluir fora do endereço.',
        MotivoLocal.semCoordenadas => 'Imóvel sem localização cadastrada: trava de endereço desligada.',
        MotivoLocal.foraDoRaio =>
          'Você está a ${formatarDistancia(distancia!)} do imóvel. Concluir e sincronizar só no endereço.',
      };
}

/// Trava de conclusão: só no endereço (raio da vistoria, padrão 300 m).
///
/// A [precisao] do GPS (metros) é descontada, para um sinal ruim dentro do
/// imóvel não bloquear o vistoriador; limitada a 100 m para não abrir brecha.
ResultadoLocal verificarLocal(Vistoria v, {required double latitude, required double longitude, double precisao = 0}) {
  if (v.excecaoLocal) return const ResultadoLocal(true, MotivoLocal.excecaoDoGestor);
  if (!v.temLocal) return const ResultadoLocal(true, MotivoLocal.semCoordenadas);
  final d = distanciaMetros(latitude, longitude, v.latitude!, v.longitude!);
  final folga = math.min(precisao, 100);
  return d - folga <= v.raioMetros
      ? ResultadoLocal(true, MotivoLocal.dentroDoRaio, d)
      : ResultadoLocal(false, MotivoLocal.foraDoRaio, d);
}

String formatarDistancia(double metros) => metros < 1000
    ? '${metros.round()} m'
    : '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
