import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/processador_foto.dart';
import 'package:renova_vistoria/dominio/foto_preta.dart';

Uint8List _jpeg(int r, int g, int b, {bool pontoClaro = false}) {
  final i = img.Image(width: 120, height: 90);
  img.fill(i, color: img.ColorRgb8(r, g, b));
  if (pontoClaro) img.fillRect(i, x1: 0, y1: 0, x2: 40, y2: 40, color: img.ColorRgb8(240, 240, 240));
  return Uint8List.fromList(img.encodeJpg(i, quality: 72));
}

void main() {
  test('foto toda preta é recusada', () {
    final (m, p) = brilhoDaMiniatura(_jpeg(3, 3, 3))!;
    expect(fotoPreta(media: m, p95: p), isTrue);
  });
  test('parede branca lisa (miniatura pequena) não é recusada', () {
    final (m, p) = brilhoDaMiniatura(_jpeg(225, 222, 215))!;
    expect(fotoPreta(media: m, p95: p), isFalse);
  });
  test('ambiente escuro com uma janela clara não é recusado', () {
    final (m, p) = brilhoDaMiniatura(_jpeg(10, 10, 12, pontoClaro: true))!;
    expect(fotoPreta(media: m, p95: p), isFalse);
  });
  test('sem medida não recusa', () {
    expect(fotoPreta(media: null, p95: null), isFalse);
    expect(brilhoDaMiniatura(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
