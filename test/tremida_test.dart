import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/processador_foto.dart' as processador;
import 'package:renova_vistoria/dominio/tremida.dart';

void main() {
  const parado = MovimentoDisparo(giro: 0.04, aceleracao: 0.15);
  const mexeuPouco = MovimentoDisparo(giro: 0.3, aceleracao: 0.4);
  const mexeuForte = MovimentoDisparo(giro: 0.9, aceleracao: 0.6);

  DecisaoTremida decidir(double nitidez, MovimentoDisparo? m, {int recusadas = 0}) =>
      decidirTremida(nitidez: nitidez, movimento: m, recusadasSeguidas: recusadas);

  group('decisão da foto tremida', () {
    test('sem nitidez medida: aceita', () {
      expect(decidir(0, mexeuForte), DecisaoTremida.aceitar);
    });

    test('nítida: aceita mesmo com o celular mexendo (disparo rápido, luz boa)', () {
      expect(decidir(nitidezMinima + 1, mexeuForte), DecisaoTremida.aceitar);
      expect(decidir(300, parado), DecisaoTremida.aceitar);
    });

    test('pouca nitidez e celular mexendo forte: recusa', () {
      expect(decidir(nitidezMinima - 1, mexeuForte), DecisaoTremida.refazer);
      expect(decidir(3, mexeuForte), DecisaoTremida.refazer);
    });

    test('parede ou teto liso com o celular parado: nunca recusa, nem avisa', () {
      expect(decidir(1.5, parado), DecisaoTremida.aceitar);
      expect(decidir(nitidezCritica - 1, parado), DecisaoTremida.aceitar);
      expect(decidir(nitidezMinima - 1, parado), DecisaoTremida.aceitar);
    });

    test('nitidez muito abaixo do mínimo e celular mexendo um pouco: recusa', () {
      expect(decidir(nitidezCritica - 1, mexeuPouco), DecisaoTremida.refazer);
    });

    test('pouca nitidez (não muito) e celular mexendo um pouco: só avisa', () {
      expect(decidir(nitidezMinima - 5, mexeuPouco), DecisaoTremida.avisar);
    });

    test('sem sensor (câmera do celular, galeria): só avisa, nunca recusa', () {
      expect(decidir(1, null), DecisaoTremida.avisar);
      expect(decidir(nitidezMinima - 1, null), DecisaoTremida.avisar);
      expect(decidir(nitidezMinima + 1, null), DecisaoTremida.aceitar);
    });

    test('só um dos sensores: vale o que veio', () {
      expect(decidir(10, const MovimentoDisparo(aceleracao: aceleracaoForte + 0.5)), DecisaoTremida.refazer);
      expect(decidir(10, const MovimentoDisparo(giro: giroForte)), DecisaoTremida.refazer);
      expect(decidir(10, const MovimentoDisparo(giro: 0.05)), DecisaoTremida.aceitar);
    });

    test('aceleração só conta quando é forte (em celular simples ela oscila à toa)', () {
      expect(decidir(3, const MovimentoDisparo(giro: 0.05, aceleracao: 1.2)), DecisaoTremida.aceitar);
      expect(decidir(3, const MovimentoDisparo(aceleracao: 1.2)), DecisaoTremida.aceitar);
      expect(decidir(3, const MovimentoDisparo(giro: 0.05, aceleracao: aceleracaoForte)), DecisaoTremida.refazer);
    });

    test('tremida de novo no mesmo item: pergunta (dá para manter a parede lisa)', () {
      expect(decidir(5, mexeuForte, recusadas: recusasAntesDeManter), DecisaoTremida.perguntar);
      expect(decidir(5, mexeuForte, recusadas: 5), DecisaoTremida.perguntar);
      // A seguinte nítida entra normal.
      expect(decidir(200, mexeuForte, recusadas: 3), DecisaoTremida.aceitar);
    });

    test('aviso suave e limites continuam visíveis por processador_foto', () {
      expect(processador.nitidezMinima, nitidezMinima);
      expect(processador.fotoTalvezTremida(0), isFalse);
      expect(processador.fotoTalvezTremida(nitidezMinima - 1), isTrue);
    });
  });

  group('movimento em volta do disparo', () {
    final t0 = DateTime(2026, 10, 30, 10);
    DateTime ms(int n) => t0.add(Duration(milliseconds: n));

    test('média de cada sensor só dentro da janela do disparo', () {
      final r = RegistroMovimento();
      r.giro(0, 0, 3, ms(-500)); // virando para a foto: fora da janela
      r.giro(0, 0.1, 0, ms(-50));
      r.giro(0, 0.3, 0, ms(60));
      r.giro(0, 0, 2, ms(400)); // virando para a próxima: fora da janela
      r.aceleracao(3, 4, 0, ms(100)); // módulo 5
      final m = r.noDisparo(t0)!;
      expect(m.giro, closeTo(0.2, 1e-9));
      expect(m.aceleracao, closeTo(5, 1e-9));
    });

    test('sem leitura na janela: desconhecido (nulo)', () {
      final r = RegistroMovimento();
      expect(r.noDisparo(t0), isNull);
      r.giro(1, 1, 1, ms(-2000));
      expect(r.noDisparo(t0), isNull);
    });

    test('um sensor só: o outro fica nulo', () {
      final r = RegistroMovimento()..aceleracao(0, 0, 0.2, ms(0));
      final m = r.noDisparo(t0)!;
      expect(m.giro, isNull);
      expect(m.aceleracao, closeTo(0.2, 1e-9));
    });

    test('leituras velhas saem do registro', () {
      final r = RegistroMovimento(guarda: const Duration(seconds: 1))..giro(0, 0, 5, ms(0));
      r.giro(0, 0, 0.1, ms(1500));
      expect(r.entre(ms(-10), ms(10)), isNull);
      expect(r.entre(ms(1400), ms(1600))!.giro, closeTo(0.1, 1e-9));
    });
  });

  group('recusas seguidas por item', () {
    test('conta por item; foto guardada zera', () {
      final t = TremidasSeguidas();
      expect(t.de('i1'), 0);
      t.recusou('i1');
      t.recusou('i1');
      t.recusou('i2');
      expect(t.de('i1'), 2);
      expect(t.de('i2'), 1);
      t.guardou('i1');
      expect(t.de('i1'), 0);
      expect(t.de('i2'), 1);
    });

    test('fluxo: 1ª tremida recusa, 2ª pergunta, guardou volta ao normal', () {
      final t = TremidasSeguidas();
      const item = 'teto';
      DecisaoTremida tirar(double nitidez, MovimentoDisparo m) {
        final d = decidirTremida(nitidez: nitidez, movimento: m, recusadasSeguidas: t.de(item));
        if (d == DecisaoTremida.refazer) t.recusou(item);
        if (d == DecisaoTremida.aceitar || d == DecisaoTremida.avisar) t.guardou(item);
        return d;
      }

      expect(tirar(4, mexeuForte), DecisaoTremida.refazer);
      expect(tirar(4, mexeuForte), DecisaoTremida.perguntar);
      t.guardou(item); // "Manter assim mesmo"
      expect(tirar(4, mexeuForte), DecisaoTremida.refazer);
    });
  });
}
