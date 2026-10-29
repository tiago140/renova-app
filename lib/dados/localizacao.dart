import 'package:geolocator/geolocator.dart';

class Posicao {
  final double latitude;
  final double longitude;
  final double precisao;

  const Posicao(this.latitude, this.longitude, this.precisao);
}

/// Lê o GPS do celular, pedindo permissão quando precisar.
/// Lança [ErroLocalizacao] com mensagem simples quando não dá.
Future<Posicao> posicaoAtual() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const ErroLocalizacao('Ligue a localização (GPS) do celular.');
  }
  var permissao = await Geolocator.checkPermission();
  if (permissao == LocationPermission.denied) permissao = await Geolocator.requestPermission();
  if (permissao == LocationPermission.denied || permissao == LocationPermission.deniedForever) {
    throw const ErroLocalizacao('Permita o acesso à localização para concluir a vistoria.');
  }
  final p = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
  );
  return Posicao(p.latitude, p.longitude, p.accuracy);
}

class ErroLocalizacao implements Exception {
  final String mensagem;

  const ErroLocalizacao(this.mensagem);

  @override
  String toString() => mensagem;
}
