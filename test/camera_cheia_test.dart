// Câmera com o sensor inteiro, foto direta e aviso da 0,5 (Tiago, 20/12/2026, Samsung A17).
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/telemetria.dart';
import 'package:renova_vistoria/dominio/alerta_foto.dart';
import 'package:renova_vistoria/dominio/foto_preta.dart';
import 'package:renova_vistoria/dominio/lentes.dart';
import 'package:renova_vistoria/dominio/mao_na_foto.dart';
import 'package:renova_vistoria/telas/visor_camera.dart';

void main() {
  group('visor = enquadramento da foto', () {
    test('proporção em pé a partir do tamanho deitado da prévia', () {
      expect(proporcaoDoVisor(const Size(1440, 1080)), closeTo(0.75, 1e-9)); // 4:3
      expect(proporcaoDoVisor(const Size(1080, 1440)), closeTo(0.75, 1e-9));
      expect(proporcaoDoVisor(const Size(1920, 1080)), closeTo(0.5625, 1e-9)); // vídeo 16:9
      expect(proporcaoDoVisor(null), closeTo(0.75, 1e-9));
      expect(proporcaoDoVisor(Size.zero), closeTo(0.75, 1e-9));
    });

    test('a prévia 4:3 cabe inteira na tela comprida (faixas em cima e embaixo, nada cortado)', () {
      const tela = Size(400, 880); // ~20:9
      final q = quadroDoVisor(tela, 0.75);
      expect(q.largura, 400);
      expect(q.altura, closeTo(533.33, 0.01));
      expect(q.topo, closeTo((880 - 533.33) / 2, 0.01));
      expect(q.esquerda, 0);
      // Tela mais larga que a foto: faixas dos lados.
      final l = quadroDoVisor(const Size(900, 600), 0.75);
      expect(l.altura, 600);
      expect(l.largura, 450);
      expect(l.esquerda, 225);
    });

    test('toque vira ponto dentro da foto, descontando as faixas', () {
      const tela = Size(400, 880);
      final centro = pontoNoVisor(const Offset(200, 440), tela, 0.75);
      expect(centro.dx, closeTo(0.5, 1e-9));
      expect(centro.dy, closeTo(0.5, 1e-9));
      final naFaixa = pontoNoVisor(const Offset(10, 5), tela, 0.75);
      expect(naFaixa.dy, 0);
    });
  });

  group('foto direta: nada é recusado, só sinalizado', () {
    test('preta, vazia, mão e tremida viram alerta com aviso curto', () {
      expect(alertaDaFoto(), isNull);
      expect(alertaDaFoto(recusa: const RecusaFoto('Foto preta', mensagemFotoPreta))!.codigo, 'preta');
      expect(alertaDaFoto(recusa: const RecusaFoto('Foto vazia', mensagemFotoVazia))!.codigo, 'vazia');
      expect(alertaDaFoto(recusa: const RecusaFoto('Mão na foto', mensagemMaoNaFoto))!.codigo, 'mao');
      final t = alertaDaFoto(tremida: true)!;
      expect(t.codigo, 'tremida');
      for (final a in [t, alertaDaFoto(recusa: const RecusaFoto('Foto preta', ''))!]) {
        expect(a.aviso, startsWith('Foto guardada'));
        expect(a.aviso.toLowerCase(), isNot(contains('não foi guardada')));
      }
    });
  });

  test('aviso da 0,5 no texto pedido', () {
    expect(avisoSemGrandeAngular,
        'Este celular não libera a lente 0,5 para outros apps. Para grande-angular, use o botão Câmera do celular: '
        'as fotos entram sozinhas na vistoria.');
  });

  test('medida no formato de rv_app_desempenho_registrar', () {
    final m = medida('camera_lentes', extra: {'zoom_min': 0.6, 'traseiras': 3}, em: DateTime.utc(2026, 12, 20, 22));
    expect(m['tipo'], 'camera_lentes');
    expect(m['em'], '2026-12-20T22:00:00.000Z');
    expect(m.containsKey('ms'), isFalse);
    expect(m.containsKey('vistoria'), isFalse);
    expect((m['extra'] as Map)['zoom_min'], 0.6);
  });
}
