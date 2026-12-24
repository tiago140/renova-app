import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/medida_envio.dart';
import 'package:renova_vistoria/dados/relatorio_erros.dart';
import 'package:renova_vistoria/telas/desempenho_envio.dart';

void main() {
  test('velocidade em texto', () {
    expect(textoVelocidade(0), '—');
    expect(textoVelocidade(850), '850 kbit/s');
    expect(textoVelocidade(12400), '12,4 Mbit/s');
  });

  test('tempo desde', () {
    final agora = DateTime(2026, 12, 11, 12);
    expect(textoHa(null, agora), 'ainda não');
    expect(textoHa(agora.subtract(const Duration(seconds: 10)), agora), 'agora');
    expect(textoHa(agora.subtract(const Duration(minutes: 3)), agora), 'há 3 min');
    expect(textoHa(agora.subtract(const Duration(hours: 2)), agora), 'há 2 h');
    expect(textoHa(agora.subtract(const Duration(days: 1)), agora), 'há 1 dia');
    expect(textoHa(agora.subtract(const Duration(days: 4)), agora), 'há 4 dias');
  });

  test('tamanho e tempo por foto', () {
    expect(textoTamanho(500 * 1024), '500 KB');
    expect(textoTamanho(5 * 1048576), '5,0 MB');
    expect(textoTamanho(3 * 1073741824), '3,00 GB');
    expect(textoTempoPorFoto(null), isNull);
    expect(textoTempoPorFoto(const RodadaMedida(bytes: 1, fotos: 0, falhas: 0, duracao: Duration(seconds: 1))), isNull);
    expect(textoTempoPorFoto(const RodadaMedida(bytes: 1, fotos: 4, falhas: 0, duracao: Duration(seconds: 6))), '1,5 s');
  });

  test('resumo para copiar traz os números e o último erro', () {
    final m = MedidaEnvio()
      ..fotosTotal = 12
      ..bytesTotal = 6 * 1048576
      ..falhasTotal = 2
      ..kbpsMedio = 2500
      ..kbpsUltima = 1800
      ..ultimoErro = 'O servidor está ocupado';
    final t = resumoParaCopiar(medida: m, pendentes: 3, errosApp: 1, agora: DateTime(2026, 12, 11), versao: 'T1');
    expect(t, contains('Renova App T1'));
    expect(t, contains('2,5 Mbit/s'));
    expect(t, contains('Fotos enviadas: 12 (6,0 MB)'));
    expect(t, contains('Pendentes na fila: 3'));
    expect(t, contains('Último erro de envio: O servidor está ocupado'));
  });

  test('erro curto cabe em uma linha', () {
    expect(textoCurtoDoErro('a\n  b'), 'a b');
    expect(textoCurtoDoErro('x' * 300).length, 140);
    expect(textoCurtoDoErro('x' * 300), endsWith('…'));
  });

  test('registrar erro conta e guarda os últimos 10', () {
    final r = RelatorioErros.instancia;
    final antes = r.errosNaSessao;
    for (var i = 0; i < 12; i++) {
      r.registrar(StateError('erro $i'), null, origem: 'teste');
    }
    expect(r.errosNaSessao, antes + 12);
    expect(r.recentes.length, 10);
    expect(r.recentes.first.texto, contains('erro 11'));
  });

  test('falhas de rede seguidas contam uma queda só; as de 24 h ignoram as antigas', () {
    final m = MedidaEnvio();
    final t0 = DateTime(2026, 12, 24, 10);
    // 10 fotos em andamento caem juntas: 1 queda.
    for (var i = 0; i < 10; i++) {
      m.registrarFalha('Sem internet agora', agora: t0.add(Duration(milliseconds: 300 * i)), rede: true);
    }
    expect(m.falhasTotal, 1);
    // Outra queda 5 minutos depois: conta de novo.
    m.registrarFalha('Sem internet agora', agora: t0.add(const Duration(minutes: 5)), rede: true);
    expect(m.falhasTotal, 2);
    // Falha que não é de rede conta sempre.
    m.registrarFalha('Erro inesperado ao enviar', agora: t0.add(const Duration(minutes: 5, seconds: 1)));
    m.registrarFalha('Erro inesperado ao enviar', agora: t0.add(const Duration(minutes: 5, seconds: 2)));
    expect(m.falhasTotal, 4);
    expect(m.falhasNasUltimas24h(t0.add(const Duration(hours: 1))), 4);
    // Um dia e meio depois, as de 24 h zeram, mas o total continua.
    expect(m.falhasNasUltimas24h(t0.add(const Duration(hours: 36))), 0);
    expect(m.falhasTotal, 4);
  });

  test('falhas recentes sobrevivem ao salvar e carregar (e as muito velhas são descartadas)', () {
    final m = MedidaEnvio();
    final agora = DateTime.now();
    m.registrarFalha('x', agora: agora.subtract(const Duration(hours: 2)));
    final j = m.paraJson();
    (j['falhas_recentes'] as List).add(agora.subtract(const Duration(days: 5)).toUtc().toIso8601String());
    final outro = MedidaEnvio()..aplicarJson(j);
    expect(outro.falhasRecentes.length, 1);
    expect(outro.falhasNasUltimas24h(agora), 1);
  });
}
