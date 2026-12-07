import 'package:url_launcher/url_launcher.dart';

/// Abre o destino no aplicativo de mapa que o vistoriador tiver (Waze, Google Maps…).
///
/// Usa o endereço `geo:` do Android: com mais de um aplicativo de mapa instalado e nenhum definido como padrão,
/// o próprio Android mostra a lista para escolher ("Abrir com"), com "Só uma vez" ou "Sempre". Se nenhum
/// aplicativo atender, cai no Google Maps pelo navegador, como era antes.
Future<bool> abrirMapa({double? lat, double? lng, required String endereco}) async {
  final temPonto = lat != null && lng != null;
  final destino = temPonto ? '$lat,$lng' : endereco;
  final geo = Uri.parse(temPonto ? 'geo:$lat,$lng?q=$lat,$lng' : 'geo:0,0?q=${Uri.encodeComponent(endereco)}');
  try {
    if (await launchUrl(geo, mode: LaunchMode.externalApplication)) return true;
  } catch (_) {
    // sem aplicativo de mapa para "geo:": segue para o endereço da web
  }
  final web = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(destino)}');
  try {
    return await launchUrl(web, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
