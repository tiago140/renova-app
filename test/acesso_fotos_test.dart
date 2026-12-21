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

    test('Android 14+ em "Selecionar fotos": só VISUAL_USER_SELECTED concedida = parcial', () {
      // Defeito de 21/12/2026 (Xiaomi do Tiago, versão 339): o Android nega READ_MEDIA_IMAGES nesse modo,
      // e o app lia "sem acesso nenhum" e ia para as configurações.
      expect(
          decidirAcessoFotos(nativaConcedida: false, nativaSelecionadas: true, plugin: EstadoGaleria.limitado),
          AcessoFotos.parcial);
      // Vale mesmo que o plugin não tenha respondido.
      expect(decidirAcessoFotos(nativaConcedida: false, nativaSelecionadas: true, plugin: null), AcessoFotos.parcial);
      expect(decidirAcessoFotos(nativaConcedida: null, nativaSelecionadas: true, plugin: null), AcessoFotos.parcial);
    });

    test('"só algumas fotos" de verdade continua sem acesso total', () {
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: EstadoGaleria.limitado), AcessoFotos.parcial);
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: EstadoGaleria.limitado), AcessoFotos.parcial);
    });

    test('negada no Android e sem seleção = negado', () {
      expect(decidirAcessoFotos(nativaConcedida: false, nativaSelecionadas: false, plugin: EstadoGaleria.negado),
          AcessoFotos.negado);
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: null), AcessoFotos.negado);
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: EstadoGaleria.negado), AcessoFotos.negado);
      // Plugin dizendo "autorizado" contra o Android dizendo "negada": vale o Android.
      expect(decidirAcessoFotos(nativaConcedida: false, plugin: EstadoGaleria.autorizado), AcessoFotos.negado);
    });

    test('sem a leitura do Android, vale o plugin', () {
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: EstadoGaleria.autorizado), AcessoFotos.total);
      expect(decidirAcessoFotos(nativaConcedida: null, plugin: null), AcessoFotos.desconhecido);
    });
  });

  group('a câmera do celular nunca trava (regra de 21/12/2026)', () {
    test('abre em QUALQUER acesso, inclusive negado', () {
      // Produção parada em 21/12/2026: com "parcial"/"negado" o 0,6× só abria "Informações do app".
      for (final a in AcessoFotos.values) {
        expect(abreCameraDoCelular(a), isTrue, reason: '$a');
      }
    });

    test('só pede a permissão antes quando não há nada concedido', () {
      expect(pedePermissaoAntes(AcessoFotos.negado), isTrue);
      expect(pedePermissaoAntes(AcessoFotos.total), isFalse);
      expect(pedePermissaoAntes(AcessoFotos.parcial), isFalse);
      expect(pedePermissaoAntes(AcessoFotos.desconhecido), isFalse);
    });
  });

  group('avisoDepoisDaCamera', () {
    test('entraram fotos: não avisa nada', () {
      for (final a in AcessoFotos.values) {
        expect(avisoDepoisDaCamera(acesso: a, novas: 1), isNull, reason: '$a');
      }
    });

    test('nenhuma foto nova e acesso parcial/negado: aviso fixo', () {
      expect(avisoDepoisDaCamera(acesso: AcessoFotos.parcial, novas: 0), contains('Selecionar fotos'));
      expect(avisoDepoisDaCamera(acesso: AcessoFotos.negado, novas: 0), contains('sem acesso às fotos'));
    });

    test('nenhuma foto nova mas o acesso está bom: nada a avisar aqui', () {
      // Pode ter sido só uma saída sem tirar foto; quem fala é o aviso curto da tela.
      expect(avisoDepoisDaCamera(acesso: AcessoFotos.total, novas: 0), isNull);
      expect(avisoDepoisDaCamera(acesso: AcessoFotos.desconhecido, novas: 0), isNull);
    });
  });

  group('conferirAcessoFotos', () {
    test('já concedida: total sem pedir nada ao plugin', () async {
      var pediu = false;
      final l = await conferirAcessoFotos(
        nativa: () async => (imagens: true, selecionadas: false),
        pedir: () async {
          pediu = true;
          return EstadoGaleria.limitado;
        },
      );
      expect(l.acesso, AcessoFotos.total);
      expect(pediu, isFalse);
      expect(l.pluginTexto, 'nao_consultado');
    });

    test('o vistoriador permite na pergunta do sistema: total', () async {
      var concedida = false;
      final l = await conferirAcessoFotos(
        nativa: () async => (imagens: concedida, selecionadas: false),
        pedir: () async {
          concedida = true;
          // Mesmo que o plugin responda errado, vale o Android.
          return EstadoGaleria.limitado;
        },
      );
      expect(l.acesso, AcessoFotos.total);
    });

    test('"Selecionar fotos": parcial, e a leitura leva o estado real para a telemetria', () async {
      final l = await conferirAcessoFotos(
        nativa: () async => (imagens: false, selecionadas: true),
        pedir: () async => EstadoGaleria.limitado,
      );
      expect(l.acesso, AcessoFotos.parcial);
      final t = l.paraTelemetria(importadas: 0, momento: 'volta');
      expect(t['nativa_imagens'], isFalse);
      expect(t['visual_user_selected'], isTrue);
      expect(t['plugin'], 'limitado');
      expect(t['acesso'], 'parcial');
      expect(t['importadas'], 0);
      expect(t['momento'], 'volta');
    });

    test('negou: negado', () async {
      final l = await conferirAcessoFotos(
        nativa: () async => (imagens: false, selecionadas: false),
        pedir: () async => EstadoGaleria.negado,
      );
      expect(l.acesso, AcessoFotos.negado);
      expect(pedePermissaoAntes(l.acesso), isTrue);
    });

    test('plugin falha mas o Android responde: decide pelo Android', () async {
      final l = await conferirAcessoFotos(
        nativa: () async => (imagens: false, selecionadas: false),
        pedir: () async => throw StateError('x'),
      );
      expect(l.acesso, AcessoFotos.negado);
      expect(l.pluginTexto, 'falhou');
    });

    test('tudo falha: desconhecido (a câmera abre), nunca lança erro', () async {
      final l = await conferirAcessoFotos(
        nativa: () async => throw StateError('canal'),
        pedir: () async => throw StateError('plugin'),
      );
      expect(l.acesso, AcessoFotos.desconhecido);
      expect(abreCameraDoCelular(l.acesso), isTrue);
      final vazio = await conferirAcessoFotos(
        nativa: () async => (imagens: null, selecionadas: null),
        pedir: () async => null,
      );
      expect(vazio.acesso, AcessoFotos.desconhecido);
    });
  });
}
