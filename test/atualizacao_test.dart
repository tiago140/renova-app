import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/versao_minima.dart';

void main() {
  AoAbrir d({String play = 'nova', bool abaixo = false, bool andamento = false, bool enviar = false, bool ligado = true}) =>
      decidirAoAbrir(play: play, abaixoDaMinima: abaixo, vistoriaEmAndamento: andamento, algoPorEnviar: enviar, ligado: ligado);

  test('versão nova na Play: só abre depois de atualizar', () => expect(d(), AoAbrir.atualizarPelaPlay));
  test('em dia ou sem resposta da Play: abre', () {
    expect(d(play: 'em_dia'), AoAbrir.seguir);
    expect(d(play: 'sem_play'), AoAbrir.seguir);
  });
  test('vistoria em andamento ou fotos por enviar: abre e espera', () {
    expect(d(andamento: true), AoAbrir.seguir);
    expect(d(enviar: true), AoAbrir.seguir);
  });
  test('instalado por APK e abaixo da mínima: pede para instalar', () {
    expect(d(play: 'sem_play', abaixo: true), AoAbrir.instalarNaMao);
    // na Play e em dia, a mínima não segura: não há versão mais nova para baixar
    expect(d(play: 'em_dia', abaixo: true), AoAbrir.seguir);
  });
  test('desligado no escritório: abre', () => expect(d(ligado: false), AoAbrir.seguir));
  test('vistoria esquecida há dias não conta como em andamento', () {
    final agora = DateTime(2026, 12, 23, 9);
    expect(vistoriaDeHoje(agora.subtract(const Duration(hours: 2)), agora), isTrue);
    expect(vistoriaDeHoje(agora.subtract(const Duration(days: 3)), agora), isFalse);
    expect(vistoriaDeHoje(null, agora), isFalse);
  });
}
