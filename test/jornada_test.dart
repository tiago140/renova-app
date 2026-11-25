import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:renova_vistoria/dados/rastreio.dart';
import 'package:renova_vistoria/dominio/jornada.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

Vistoria _v(String id, DateTime agendada, {StatusVistoria status = StatusVistoria.agendada, DateTime? inicio, String? agenda}) => Vistoria(
      id: id,
      endereco: 'Rua das Acácias, 214',
      tipo: TipoVistoria.values.first,
      agendadaPara: agendada,
      status: status,
      inicio: inicio,
      agendaId: agenda,
    );

void main() {
  final dia = DateTime(2026, 10, 26);
  DateTime h(int hora, [int min = 0]) => DateTime(2026, 10, 26, hora, min);

  group('emExpediente', () {
    test('vistoria em andamento: compartilha', () {
      final vs = [_v('a', h(9), status: StatusVistoria.emAndamento, inicio: h(9, 5))];
      expect(emExpediente(vs, h(9, 30)), isTrue);
    });

    test('entre vistorias do dia: compartilha; depois da última concluída: para', () {
      final feita = _v('a', h(9), status: StatusVistoria.finalizadaAguardandoEnvio, inicio: h(9, 5));
      final proxima = _v('b', h(14));
      expect(emExpediente([feita, proxima], h(11)), isTrue);
      final tudoFeito = [feita, _v('b', h(14), status: StatusVistoria.enviada, inicio: h(14, 2))];
      expect(emExpediente(tudoFeito, h(16)), isFalse);
    });

    test('não começou nenhuma vistoria hoje: nada (mesmo com agenda)', () {
      expect(emExpediente([_v('a', h(9)), _v('b', h(14))], h(8, 30)), isFalse);
    });

    test('fora do horário (madrugada / noite) nunca compartilha', () {
      final vs = [_v('a', h(9), status: StatusVistoria.emAndamento, inicio: h(9))];
      expect(emExpediente(vs, DateTime(2026, 10, 26, 23, 10)), isFalse);
      expect(emExpediente(vs, DateTime(2026, 10, 27, 5, 59)), isFalse);
    });

    test('vistoria de ontem começada não liga o expediente de hoje', () {
      final ontem = _v('a', dia.subtract(const Duration(days: 1)), status: StatusVistoria.enviada, inicio: DateTime(2026, 10, 25, 10));
      expect(emExpediente([ontem, _v('b', h(15))], h(10)), isFalse);
    });

    test('vistoria esquecida aberta de outro dia não mantém o rastreio ligado', () {
      final esquecida = _v('a', DateTime(2026, 10, 20, 9), status: StatusVistoria.emAndamento, inicio: DateTime(2026, 10, 20, 9, 5));
      expect(emExpediente([esquecida], h(10)), isFalse);
      // Começada ontem à noite e ainda no começo da manhã seguinte: segue valendo (menos de 16 h).
      final noite = _v('b', DateTime(2026, 10, 25, 19), status: StatusVistoria.emAndamento, inicio: DateTime(2026, 10, 25, 19, 30));
      expect(emExpediente([noite], h(7)), isTrue);
      expect(emExpediente([noite], h(12)), isFalse);
    });

    test('vistoriaAtual = a em andamento mais recente', () {
      final vs = [
        _v('a', h(9), status: StatusVistoria.emAndamento, inicio: h(9)),
        _v('b', h(10), status: StatusVistoria.emAndamento, inicio: h(10, 30)),
        _v('c', h(11)),
      ];
      expect(vistoriaAtual(vs)?.id, 'b');
      expect(vistoriaAtual([_v('c', h(11))]), isNull);
    });
  });

  group('deveEnviarPosicao', () {
    PontoGps p(double lat, double lng, DateTime em) => PontoGps(latitude: lat, longitude: lng, em: em);
    final base = p(-23.5015, -47.4526, h(10));

    test('primeira leitura sempre vai', () => expect(deveEnviarPosicao(novo: base), isTrue));
    test('parado: só depois de 2 min', () {
      expect(deveEnviarPosicao(ultimo: base, novo: p(-23.5015, -47.4526, h(10, 1))), isFalse);
      expect(deveEnviarPosicao(ultimo: base, novo: p(-23.5015, -47.4526, h(10, 2))), isTrue);
    });
    test('andou mais de 100 m: uma por minuto (a partir de 55 s)', () {
      final longe = -23.5015 + 0.002; // ~220 m ao norte
      expect(deveEnviarPosicao(ultimo: base, novo: p(longe, -47.4526, h(10).add(const Duration(seconds: 30)))), isFalse);
      expect(deveEnviarPosicao(ultimo: base, novo: p(longe, -47.4526, h(10, 1))), isTrue);
      expect(deveEnviarPosicao(ultimo: base, novo: p(-23.5015 + 0.0005, -47.4526, h(10, 1))), isFalse);
    });
  });

  group('fila offline', () {
    test('ida e volta em JSON, descarta itens ruins e corta no limite', () {
      final ponto = PontoGps(latitude: -23.5, longitude: -47.45, em: DateTime.utc(2026, 10, 26, 13), precisao: 12.345, bateria: 80, agendaId: 'rv-1');
      var fila = <String>[];
      for (var i = 0; i < 5; i++) {
        fila = filaComPonto(fila, ponto, limite: 3);
      }
      expect(fila, hasLength(3));
      final lidos = lerFila([...fila, 'lixo', '{"lat": 1}']);
      expect(lidos, hasLength(3));
      expect(lidos.first.agendaId, 'rv-1');
      expect(lidos.first.precisao, 12.3);
      final json = lidos.first.paraJson();
      expect(json['em'], '2026-10-26T13:00:00.000Z');
      expect(json['bateria'], 80);
    });

    test('lotes de até 200', () {
      final pontos = List.generate(450, (i) => PontoGps(latitude: 0.1, longitude: 0.1, em: DateTime.utc(2026)));
      expect(lotes(pontos).map((l) => l.length), [200, 200, 50]);
    });
  });

  test('corpo do check-in no formato do rv_app_checkin', () {
    final c = corpoCheckin(agendaId: 'pmv123', tipo: 'fim', latitude: -23.5, longitude: -47.4, precisao: 8.04);
    expect(c, {'p_agenda_id': 'pmv123', 'p_tipo': 'fim', 'p_lat': -23.5, 'p_lng': -47.4, 'p_acc': 8.0, 'p_bateria': null});
    expect(jsonEncode(c), contains('"p_tipo":"fim"'));
    final comHora = corpoCheckin(agendaId: 'pmv123', tipo: 'inicio', latitude: 1, longitude: 2, em: DateTime.utc(2026, 10, 27, 12, 30));
    expect(comHora['p_em'], '2026-10-27T12:30:00.000Z');
  });

  test('check-in leva a bateria (0–100) e descarta valor inválido', () {
    final c = corpoCheckin(agendaId: 'pmv1', tipo: 'inicio', latitude: -23.5, longitude: -47.4, bateria: bateriaValida(73));
    expect(c['p_bateria'], 73);
    expect(bateriaValida(-1), isNull);
    expect(bateriaValida(101), isNull);
    expect(bateriaValida(null), isNull);
    expect(bateriaValida(0), 0);
  });

  group('estado da localização (Perfil)', () {
    test('permissão do sistema → Ativa / Ativa (aberto ou minimizado) / Desligada', () {
      expect(estadoDaPermissao(LocationPermission.always, gpsLigado: true), EstadoLocalizacao.ativa);
      expect(estadoDaPermissao(LocationPermission.whileInUse, gpsLigado: true), EstadoLocalizacao.soAppAberto);
      expect(estadoDaPermissao(LocationPermission.denied, gpsLigado: true), EstadoLocalizacao.desligada);
      expect(estadoDaPermissao(LocationPermission.deniedForever, gpsLigado: true), EstadoLocalizacao.desligada);
      expect(estadoDaPermissao(LocationPermission.unableToDetermine, gpsLigado: true), EstadoLocalizacao.desligada);
      // GPS desligado: desligada mesmo com "o tempo todo".
      expect(estadoDaPermissao(LocationPermission.always, gpsLigado: false), EstadoLocalizacao.desligada);
    });

    test('rótulos do Perfil', () {
      expect(EstadoLocalizacao.values.map(rotuloEstadoLocalizacao),
          ['Ativa', 'Ativa (com o app aberto ou minimizado)', 'Desligada']);
      expect(detalheEstadoLocalizacao(EstadoLocalizacao.soAppAberto), contains('Permitir o tempo todo'));
    });
  });

  group('serviço de segundo plano', () {
    AcaoServicoFundo decidir({bool expediente = true, EstadoLocalizacao estado = EstadoLocalizacao.ativa, bool rodando = false, bool tela = true}) =>
        decidirServicoFundo(expediente: expediente, estado: estado, rodando: rodando, primeiroPlano: tela);

    test('liga quando o expediente começa, com "o tempo todo" e o app na tela', () {
      expect(decidir(), AcaoServicoFundo.iniciar);
      // O Android não deixa ligar serviço de localização a partir do fundo.
      expect(decidir(tela: false), AcaoServicoFundo.manter);
    });

    test('só "durante o uso" também liga (app na tela) — vale com o app minimizado', () {
      expect(decidir(estado: EstadoLocalizacao.soAppAberto), AcaoServicoFundo.iniciar);
      expect(decidir(estado: EstadoLocalizacao.soAppAberto, tela: false), AcaoServicoFundo.manter);
      expect(decidir(estado: EstadoLocalizacao.soAppAberto, rodando: true, tela: false), AcaoServicoFundo.manter);
      expect(decidir(estado: EstadoLocalizacao.soAppAberto, rodando: true, expediente: false), AcaoServicoFundo.parar);
    });

    test('sem permissão ou GPS desligado não liga', () {
      expect(decidir(estado: EstadoLocalizacao.desligada), AcaoServicoFundo.manter);
    });

    test('desliga quando o expediente acaba ou a permissão é retirada; senão mantém', () {
      expect(decidir(rodando: true), AcaoServicoFundo.manter);
      expect(decidir(rodando: true, tela: false), AcaoServicoFundo.manter);
      expect(decidir(rodando: true, expediente: false), AcaoServicoFundo.parar);
      expect(decidir(rodando: true, expediente: false, tela: false), AcaoServicoFundo.parar);
      expect(decidir(rodando: true, estado: EstadoLocalizacao.desligada), AcaoServicoFundo.parar);
      expect(decidir(expediente: false), AcaoServicoFundo.manter);
    });

    test('jornada de ponta a ponta: liga na 1ª vistoria, segue entre vistorias, para na última e às 22h', () {
      AcaoServicoFundo em(List<Vistoria> vs, DateTime agora, bool rodando) =>
          decidir(expediente: emExpediente(vs, agora), rodando: rodando);
      final a = _v('a', h(9));
      final b = _v('b', h(14));
      expect(em([a, b], h(8), false), AcaoServicoFundo.manter); // antes de começar: nada
      final aAndando = _v('a', h(9), status: StatusVistoria.emAndamento, inicio: h(9, 5));
      expect(em([aAndando, b], h(9, 5), false), AcaoServicoFundo.iniciar);
      final aFeita = _v('a', h(9), status: StatusVistoria.finalizadaAguardandoEnvio, inicio: h(9, 5));
      expect(em([aFeita, b], h(12), true), AcaoServicoFundo.manter); // entre vistorias
      final bFeita = _v('b', h(14), status: StatusVistoria.enviada, inicio: h(14));
      expect(em([aFeita, bFeita], h(16), true), AcaoServicoFundo.parar); // última concluída
      final bEsquecida = _v('b', h(14), status: StatusVistoria.emAndamento, inicio: h(14));
      expect(em([aFeita, bEsquecida], h(21, 59), true), AcaoServicoFundo.manter);
      expect(em([aFeita, bEsquecida], h(22), true), AcaoServicoFundo.parar); // 22h
    });

    test('explicação: uma vez, no expediente, se ainda não está ativa', () {
      expect(deveMostrarExplicacao(expediente: true, estado: EstadoLocalizacao.soAppAberto, jaMostrada: false), isTrue);
      expect(deveMostrarExplicacao(expediente: true, estado: EstadoLocalizacao.desligada, jaMostrada: false), isTrue);
      expect(deveMostrarExplicacao(expediente: true, estado: EstadoLocalizacao.soAppAberto, jaMostrada: true), isFalse);
      expect(deveMostrarExplicacao(expediente: true, estado: EstadoLocalizacao.ativa, jaMostrada: false), isFalse);
      expect(deveMostrarExplicacao(expediente: false, estado: EstadoLocalizacao.soAppAberto, jaMostrada: false), isFalse);
    });

    test('fila: vai na hora, na tela ou no fundo (mapa em tempo real); vazia não envia', () {
      bool enviar(int n, {int minutos = 0, bool tela = false, bool expediente = true}) => deveEnviarFila(
          tamanho: n, maisAntigo: h(10).subtract(Duration(minutes: minutos)), agora: h(10), primeiroPlano: tela, expediente: expediente);
      expect(enviar(0, tela: true), isFalse);
      expect(enviar(0), isFalse);
      expect(enviar(1, tela: true), isTrue);
      expect(enviar(1), isTrue);
      expect(enviar(2, minutos: 9), isTrue);
      expect(enviar(3), isTrue);
      expect(enviar(1, expediente: false), isTrue);
    });

    test('última posição conhecida (WorkManager) só se recente', () {
      expect(ultimaConhecidaServe(h(9, 50), h(10)), isTrue);
      expect(ultimaConhecidaServe(h(9, 45), h(10)), isTrue);
      expect(ultimaConhecidaServe(h(9, 44), h(10)), isFalse);
      expect(ultimaConhecidaServe(h(10, 1), h(10)), isFalse);
    });

    test('notificação e aviso da LGPD', () {
      expect(tituloNotificacaoExpediente, 'Renova · expediente em andamento');
      expect(avisoLocalizacaoExpediente, contains('Fora do expediente nada é registrado'));
      expect(avisoLocalizacaoExpediente, contains('6h e 22h'));
    });
  });
}
