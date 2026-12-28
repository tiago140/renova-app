import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/fila_envio.dart';
import 'package:renova_vistoria/dados/sincronizacao.dart';
import 'package:renova_vistoria/dominio/faixa_envio.dart';

FaixaEnvio? f({
  bool logado = true,
  bool registrada = true,
  int total = 40,
  int confirmadas = 38,
  bool textos = true,
  bool completo = false,
  bool semRede = false,
  bool wifi = false,
  bool falhou = false,
}) =>
    faixaEnvio(
        logado: logado,
        registrada: registrada,
        total: total,
        confirmadas: confirmadas,
        textosNoSistema: textos,
        completo: completo,
        semRede: semRede,
        esperandoWifi: wifi,
        falhou: falhou);

void main() {
  test('sem login aparece sempre, mesmo sem nada na fila (caso do Reginaldo, 22/12/2026)', () {
    for (final r in [true, false]) {
      final x = f(logado: false, registrada: r)!;
      expect(x.tom, TomFaixa.semLogin);
      expect(x.acao, AcaoFaixa.entrar);
      expect(x.titulo, contains('NÃO ESTÁ SUBINDO'));
    }
  });
  test('subindo, tudo no sistema e textos', () {
    expect(f()!.titulo, 'Subindo: 38 de 40 fotos');
    expect(f(textos: false)!.apoio, contains('Textos subindo'));
    expect(f(confirmadas: 40, textos: false)!.titulo, 'Subindo os textos');
    expect(f(confirmadas: 40, completo: true)!.titulo, 'Tudo no sistema');
    expect(f(registrada: false), isNull);
  });
  test('parado diz o motivo e nunca aparece como enviado', () {
    expect(f(confirmadas: 0, semRede: true)!.titulo, 'Sem sinal');
    expect(f(confirmadas: 39, semRede: true)!.titulo, 'Sem sinal');
    expect(f(confirmadas: 40, textos: false, semRede: true)!.titulo, 'Sem sinal');
    expect(f(confirmadas: 0, semRede: true)!.tom, TomFaixa.semSinal);
    expect(f(confirmadas: 39, semRede: true)!.apoio, '1 foto no celular, sobe sozinho');
    expect(f(wifi: true)!.titulo, 'ESPERANDO WI-FI: 2 fotos');
    expect(f(falhou: true)!.acao, AcaoFaixa.tentar);
  });
  test('sem sinal, o app tenta de novo em no máximo 30 s (antes chegava a 30 min)', () {
    expect(esperaRede(0), Duration.zero);
    expect(esperaRede(1), const Duration(seconds: 10));
    for (var n = 1; n < 500; n++) {
      expect(esperaRede(n), lessThanOrEqualTo(const Duration(seconds: 30)));
      expect(esperaRede(n), greaterThan(Duration.zero));
    }
  });
  test('o resumo da fila leva a falta de internet e a espera do Wi-Fi', () {
    Map<String, Object?> l(String tipo, String estado, int n) => {'vistoria_id': 'v', 'tipo': tipo, 'estado': estado, 'n': n};
    final fila = [l(TipoFila.foto, EstadoFila.aguardando, 3), l(TipoFila.dados, EstadoFila.confirmado, 1)];
    expect(resumirFila(fila, const [], logado: true, semRede: true)['v']!.semRede, isTrue);
    expect(resumirFila(fila, const [], logado: true, soWifi: true)['v']!.esperandoWifi, isTrue);
    expect(resumirFila(fila, const [], logado: true)['v']!.esperandoWifi, isFalse);
    // com tudo confirmado, a queda de sinal não vira aviso
    final ok = [l(TipoFila.foto, EstadoFila.confirmado, 3), l(TipoFila.dados, EstadoFila.confirmado, 1)];
    expect(resumirFila(ok, const [], logado: true, semRede: true)['v']!.semRede, isFalse);
  });
}
