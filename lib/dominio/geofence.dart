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

/// Trava de INÍCIO (Tiago, 17/12/2026): quem a equipe marcou só inicia a vistoria a até [raioMetros] (150 m) do
/// endereço. A equipe pode liberar um caso. Sem coordenadas do imóvel, não trava (o servidor ainda vai localizar).
enum MotivoInicio { liberado, semCoordenadas, semGps, dentroDoRaio, foraDoRaio }

class ResultadoInicio {
  final bool permitido;
  final MotivoInicio motivo;
  final double? distancia;

  const ResultadoInicio(this.permitido, this.motivo, [this.distancia]);

  String get mensagem => switch (motivo) {
        MotivoInicio.liberado => 'Liberado pela equipe para iniciar fora do endereço.',
        MotivoInicio.semCoordenadas => 'Imóvel sem localização cadastrada: trava de endereço desligada.',
        MotivoInicio.semGps => 'Não foi possível saber onde você está. Ligue a localização do celular e tente de novo.',
        MotivoInicio.dentroDoRaio => 'No endereço do imóvel (${formatarDistancia(distancia!)}).',
        MotivoInicio.foraDoRaio => 'Você está a ${formatarDistancia(distancia!)} do imóvel. Para iniciar, chegue a até 150 m do endereço da vistoria.',
      };
}

/// Puro: confere o início. A [precisao] do GPS é descontada (no máximo 100 m), como na trava de conclusão.
ResultadoInicio verificarInicio({
  required bool liberado,
  required double? alvoLatitude,
  required double? alvoLongitude,
  required double? latitude,
  required double? longitude,
  double precisao = 0,
  int raioMetros = 150,
}) {
  if (liberado) return const ResultadoInicio(true, MotivoInicio.liberado);
  if (alvoLatitude == null || alvoLongitude == null) return const ResultadoInicio(true, MotivoInicio.semCoordenadas);
  if (latitude == null || longitude == null) return const ResultadoInicio(false, MotivoInicio.semGps);
  final d = distanciaMetros(latitude, longitude, alvoLatitude, alvoLongitude);
  final folga = math.min(precisao, 100);
  return d - folga <= raioMetros
      ? ResultadoInicio(true, MotivoInicio.dentroDoRaio, d)
      : ResultadoInicio(false, MotivoInicio.foraDoRaio, d);
}
