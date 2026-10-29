import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dominio/conferencia.dart';
import 'package:renova_vistoria/dominio/repetidas.dart';
import 'package:renova_vistoria/telas/editor_foto_page.dart';

Marca _marca(Ferramenta tipo, List<Offset> pontos, {String? texto}) =>
    Marca(tipo: tipo, cor: Colors.red, espessura: 8, pontos: pontos, texto: texto);

void main() {
  const imagem = Size(2000, 1500);
  bool acerta(Marca m, Offset p) => acertaMarca(m, p, 20, ladoMaior: 2000, imagem: imagem);

  group('toque → pixel da imagem', () {
    test('divide pela escala e não sai da foto', () {
      expect(toqueParaImagem(const Offset(100, 50), 0.5, imagem), const Offset(200, 100));
      expect(toqueParaImagem(const Offset(-10, 900), 0.5, imagem), const Offset(0, 1500));
      expect(toqueParaImagem(const Offset(5000, 10), 2, imagem), const Offset(2000, 5));
    });
  });

  group('tamanho final', () {
    test('mantém o tamanho da origem até 2048 e gira as medidas', () {
      expect(tamanhoFinal(const Size(1920, 1440), 0), (1920, 1440, 1.0));
      expect(tamanhoFinal(const Size(1920, 1440), 1), (1440, 1920, 1.0));
      final (l, a, f) = tamanhoFinal(const Size(4096, 3072), 0);
      expect((l, a), (2048, 1536));
      expect(f, 0.5);
    });
  });

  group('acerto de marca por toque', () {
    test('círculo pega pela borda, não pelo meio', () {
      final c = _marca(Ferramenta.circulo, [const Offset(100, 100), const Offset(300, 300)]);
      expect(acerta(c, const Offset(300, 200)), isTrue); // borda direita
      expect(acerta(c, const Offset(200, 105)), isTrue); // perto da borda de cima
      expect(acerta(c, const Offset(200, 200)), isFalse); // centro: dá para desenhar dentro
    });

    test('retângulo, seta e caneta pela linha', () {
      final r = _marca(Ferramenta.retangulo, [const Offset(0, 0), const Offset(400, 200)]);
      expect(acerta(r, const Offset(200, 5)), isTrue);
      expect(acerta(r, const Offset(200, 100)), isFalse);
      final s = _marca(Ferramenta.seta, [const Offset(0, 0), const Offset(100, 100)]);
      expect(acerta(s, const Offset(50, 55)), isTrue);
      expect(acerta(s, const Offset(100, 0)), isFalse);
      final caneta = _marca(Ferramenta.caneta, [const Offset(0, 0), const Offset(100, 0), const Offset(100, 100)]);
      expect(acerta(caneta, const Offset(102, 60)), isTrue);
      expect(acerta(caneta, const Offset(40, 60)), isFalse);
    });

    test('defeito pega pela área toda e pela etiqueta', () {
      final d = _marca(Ferramenta.defeito, [const Offset(500, 500), const Offset(600, 500)], texto: 'Mancha');
      expect(acerta(d, const Offset(520, 510)), isTrue);
      expect(acerta(d, const Offset(500, 630)), isTrue); // etiqueta logo abaixo
      expect(acerta(d, const Offset(800, 800)), isFalse);
    });

    test('a marca de cima ganha; fora de tudo dá null', () {
      final a = _marca(Ferramenta.seta, [const Offset(0, 50), const Offset(200, 50)]);
      final b = _marca(Ferramenta.seta, [const Offset(100, 0), const Offset(100, 200)]);
      expect(marcaNoPonto([a, b], const Offset(100, 50), 20, ladoMaior: 2000, imagem: imagem), 1);
      expect(marcaNoPonto([a, b], const Offset(10, 50), 20, ladoMaior: 2000, imagem: imagem), 0);
      expect(marcaNoPonto([a, b], const Offset(900, 900), 20, ladoMaior: 2000, imagem: imagem), isNull);
    });

    test('borda do defeito redimensiona, meio move', () {
      final d = _marca(Ferramenta.defeito, [const Offset(500, 500), const Offset(600, 500)], texto: 'Furo');
      expect(naBordaDoDefeito(d, const Offset(598, 500), 20), isTrue);
      expect(naBordaDoDefeito(d, const Offset(510, 500), 20), isFalse);
    });

    test('distância ao segmento', () {
      expect(distanciaAoSegmento(const Offset(5, 3), Offset.zero, const Offset(10, 0)), 3);
      expect(distanciaAoSegmento(const Offset(13, 4), Offset.zero, const Offset(10, 0)), 5);
      expect(distanciaAoSegmento(const Offset(3, 4), Offset.zero, Offset.zero), 5);
    });
  });

  test('mover e girar marcações', () {
    final m = _marca(Ferramenta.seta, [const Offset(10, 20), const Offset(30, 40)]);
    expect(m.deslocada(const Offset(5, -5)).pontos, [const Offset(15, 15), const Offset(35, 35)]);
    // 90° horário numa imagem de altura 100: (x, y) → (100 - y, x).
    expect(girarMarcas([m], 100).single.pontos, [const Offset(80, 10), const Offset(60, 30)]);
  });

  group('marcação de defeito', () {
    Edicao edicao(List<Marca> marcas) =>
        Edicao(bytes: Uint8List(0), tamanhoOriginal: imagem, giro: 0, marcas: marcas);
    final mancha = _marca(Ferramenta.defeito, [Offset.zero, const Offset(10, 0)], texto: 'Mancha');
    final infiltracao = _marca(Ferramenta.defeito, [Offset.zero, const Offset(10, 0)], texto: 'Infiltração');

    test('usa o formato da janela de marcação', () {
      expect(edicao([mancha, mancha]).defeitos, ['mancha']);
      expect(marcacaoDaEdicao(null, ['mancha']), 'Defeito: mancha');
      expect(marcacoesDeDefeito, contains(marcacaoDaEdicao('Tomada', ['trinca'])));
      // Infiltração é "umidade" na conferência (o texto "infiltração" cita umidade).
      expect(edicao([infiltracao]).defeitos, ['umidade']);
      expect(citadosNoTexto('infiltração no teto'), contains(marcacaoDaEdicao(null, ['umidade'])));
    });

    test('sem atalho mantém; canto continua canto', () {
      expect(marcacaoDaEdicao('Tomada', []), 'Tomada');
      expect(marcacaoDaEdicao('Canto 2', ['furo']), 'Canto 2');
    });

    test('todos os atalhos viram defeitos conhecidos', () {
      for (final (_, chave) in atalhosDefeito) {
        expect(marcacoesDeDefeito, contains('Defeito: $chave'));
      }
    });
  });

  group('codificação', () {
    test('BMP 24 bits de baixo para cima, linhas alinhadas', () {
      // 3×2: linha de cima vermelha, de baixo azul.
      final rgba = Uint8List.fromList([
        for (var i = 0; i < 3; i++) ...[255, 0, 0, 255],
        for (var i = 0; i < 3; i++) ...[0, 0, 255, 255],
      ]);
      final bmp = bmpDeRgba(rgba, 3, 2);
      expect(bmp.length, 54 + 12 * 2);
      expect(String.fromCharCodes(bmp.sublist(0, 2)), 'BM');
      final lida = img.decodeBmp(bmp)!;
      expect((lida.width, lida.height), (3, 2));
      expect(lida.getPixel(0, 0).r, 255);
      expect(lida.getPixel(2, 1).b, 255);
      expect(lida.getPixel(2, 1).r, 0);
    });

    test('impressão digital igual para a mesma imagem e diferente para outra', () {
      Uint8List degrade(bool invertido) {
        final out = Uint8List(90 * 80 * 4);
        for (var y = 0; y < 80; y++) {
          for (var x = 0; x < 90; x++) {
            final v = invertido ? 255 - x * 2 : x * 2;
            out.setAll((y * 90 + x) * 4, [v, v, v, 255]);
          }
        }
        return out;
      }

      final a = dHashDeRgba(degrade(false), 90, 80);
      expect(dHashDeRgba(degrade(false), 90, 80), a);
      expect(distancia(a, dHashDeRgba(degrade(true), 90, 80)), greaterThan(limiteRepetida));
    });
  });
}
