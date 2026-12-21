import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/acesso_fotos.dart';

void main() {
  group('decidirAcessoFotos', () {
    test('permissão das fotos concedida no Android = total, diga o plugin o que disser', () {
      // Defeito de 20/12/2026: sem a permissão de vídeo o plugin dizia "limitado" (Android 14+) ou
      // "negado" (Android 13) com as fotos liberadas.
      for (final p in [null, ...EstadoGaleria.values]) {
        expect(decidirAcessoFotos(nativaConcedida: true, plugin: p), AcessoFotos.total, reason: '$p');
      }
    });

    test('"só algumas fotos" de verdade continua sem acesso total', () {
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: EstadoGaleria.limitado), AcessoFotos.parcial);
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: EstadoGaleria.limitado), AcessoFotos.parcial);
    });

    test('sem permissão = negado', () {
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: EstadoGaleria.negado), AcessoFotos.negado);
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: null), AcessoFotos.negado);
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: EstadoGaleria.negado), AcessoFotos.negado);
      // O Android diz que não tem: não vale o "autorizado" do plugin.
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: EstadoGaleria.autorizado), AcessoFotos.negado);
    });

    test('sem a leitura do Android vale o plugin; sem nenhum dos dois, desconhecido', () {
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: EstadoGaleria.autorizado), AcessoFotos.total);
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: null), AcessoFotos.desconhecido);
    });
  });

  group('o que a tela faz', () {
    test('abre a câmera do celular com acesso total e também quando não deu para conferir', () {
      expect(abreCameraDoCelular(AcessoFotos.total), isTrue);
      expect(abreCameraDoCelular(AcessoFotos.desconhecido), isTrue);
      expect(abreCameraDoCelular(AcessoFotos.parcial), isFalse);
      expect(abreCameraDoCelular(AcessoFotos.negado), isFalse);
    });

    test('só manda às configurações quando se sabe que falta a permissão (sem laço)', () {
      expect(mandaParaConfiguracoes(AcessoFotos.total), isFalse);
      expect(mandaParaConfiguracoes(AcessoFotos.desconhecido), isFalse);
      expect(mandaParaConfiguracoes(AcessoFotos.parcial), isTrue);
      expect(mandaParaConfiguracoes(AcessoFotos.negado), isTrue);
      for (final a in AcessoFotos.values) {
        expect(abreCameraDoCelular(a), isNot(mandaParaConfiguracoes(a)), reason: '$a');
      }
    });

    test('avisos', () {
      expect(avisoAcessoFotos(AcessoFotos.total), isNull);
      expect(avisoAcessoFotos(AcessoFotos.parcial), contains('"Permitir todas" em Fotos e vídeos'));
      expect(avisoAcessoFotos(AcessoFotos.negado), contains('"Permitir todas" em Fotos e vídeos'));
      expect(avisoAcessoFotos(AcessoFotos.desconhecido), contains('importe depois'));
    });
  });

  group('conferirAcessoFotos', () {
    test('já concedida: total sem pedir nada ao plugin', () async {
      var pediu = false;
      final a = await conferirAcessoFotos(
        nativa: () async => true,
        pedir: () async {
          pediu = true;
          return EstadoGaleria.limitado;
        },
      );
      expect(a, AcessoFotos.total);
      expect(pediu, isFalse);
    });

    test('o vistoriador permite na pergunta do sistema: total', () async {
      var concedida = false;
      final a = await conferirAcessoFotos(
        nativa: () async => concedida,
        pedir: () async {
          concedida = true;
          // Mesmo que o plugin responda errado, vale o Android.
          return EstadoGaleria.limitado;
        },
      );
      expect(a, AcessoFotos.total);
    });

    test('escolheu "só algumas": parcial; negou: negado', () async {
      expect(
          await conferirAcessoFotos(nativa: () async => false, pedir: () async => EstadoGaleria.limitado),
          AcessoFotos.parcial);
      expect(
          await conferirAcessoFotos(nativa: () async => false, pedir: () async => EstadoGaleria.negado),
          AcessoFotos.negado);
    });

    test('plugin falha mas o Android responde: decide pelo Android', () async {
      expect(await conferirAcessoFotos(nativa: () async => false, pedir: () async => throw StateError('x')),
          AcessoFotos.negado);
    });

    test('tudo falha: desconhecido (a câmera abre), nunca lança erro', () async {
      final a = await conferirAcessoFotos(
        nativa: () async => throw StateError('canal'),
        pedir: () async => throw StateError('plugin'),
      );
      expect(a, AcessoFotos.desconhecido);
      expect(abreCameraDoCelular(a), isTrue);
      expect(await conferirAcessoFotos(nativa: () async => null, pedir: () async => null), AcessoFotos.desconhecido);
    });
  });
}
