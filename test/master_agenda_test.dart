import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/novidades_agenda.dart';
import 'package:renova_vistoria/dados/painel_remoto.dart';
import 'package:renova_vistoria/dados/sobreposicao_agenda.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

NovidadeAgenda nov(String id, {String inicio = '2026-10-28T10:30', String codigo = ''}) => NovidadeAgenda(
      id: id,
      dia: DateTime(2026, 10, 28),
      inicio: inicio,
      tipo: TipoAgenda.entrada,
      endereco: 'Rua das Flores, 10',
      codigo: codigo,
    );

String jwtCom(Map<String, Object?> payload) {
  String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${b({'alg': 'HS256'})}.${b(payload)}.assinatura';
}

void main() {
  group('Perfil (só o adm master cria vistoria pelo app)', () {
    test('rv_app_perfil → master pode criar; vistoriador padrão não', () {
      final master = PerfilApp.deJson({'master': true, 'gestor': true, 'pode_criar_vistoria': true});
      final padrao = PerfilApp.deJson({'master': false, 'gestor': false, 'pode_criar_vistoria': false});
      final gestorSemMaster = PerfilApp.deJson({'master': false, 'gestor': true, 'pode_criar_vistoria': false});
      expect(podeCriarVistoria(logado: true, perfil: master), isTrue);
      expect(podeCriarVistoria(logado: true, perfil: padrao), isFalse);
      expect(podeCriarVistoria(logado: true, perfil: gestorSemMaster), isFalse);
    });

    test('sem login, sem perfil ou resposta estranha → não cria', () {
      expect(podeCriarVistoria(logado: false, perfil: const PerfilApp(master: true, podeCriarVistoria: true)), isFalse);
      expect(podeCriarVistoria(logado: true, perfil: null), isFalse);
      expect(PerfilApp.deJson('x').podeCriarVistoria, isFalse);
      expect(PerfilApp.deJson({'master': 'true'}).podeCriarVistoria, isFalse);
      expect(PerfilApp.deJson({'master': true}).podeCriarVistoria, isTrue);
    });

    test('medidores no início: opção do painel, ligada sem resposta', () {
      expect(PerfilApp.deJson({'medidores_no_inicio': false}).medidoresNoInicio, isFalse);
      expect(PerfilApp.deJson({'medidores_no_inicio': true}).medidoresNoInicio, isTrue);
      expect(PerfilApp.deJson({'master': true}).medidoresNoInicio, isTrue); // servidor antigo: como era
      expect(PerfilApp.deJson('x').medidoresNoInicio, isTrue);
    });

    test('PainelRemoto.perfil chama rv_app_perfil e, sem servidor, usa a última resposta', () async {
      final chamadas = <String>[];
      PainelRemoto.rpcDeTeste = (nome, _) async {
        chamadas.add(nome);
        return {'master': true, 'gestor': true, 'pode_criar_vistoria': true};
      };
      addTearDown(() => PainelRemoto.rpcDeTeste = null);
      expect((await PainelRemoto.perfil())!.podeCriarVistoria, isTrue);
      expect(chamadas, ['rv_app_perfil']);

      PainelRemoto.rpcDeTeste = (_, _) async => throw const ErroPainel('Sem internet.', temporario: true);
      expect((await PainelRemoto.perfil())!.podeCriarVistoria, isTrue, reason: 'vale a última resposta guardada');
    });
  });

  group('Novidades da agenda (aviso "Nova vistoria")', () {
    final agora = DateTime(2026, 10, 26, 9);

    test('primeira conferência do usuário não avisa nada', () {
      final r = aplicarNovidades(null, 'Ana@X.com', [nov('a'), nov('b')], agora);
      expect(r.avisar, isEmpty);
      expect(r.estado.email, 'ana@x.com');
      expect(r.estado.conhecidos, {'a', 'b'});
      expect(r.estado.novos, isEmpty);
    });

    test('o que apareceu desde a última vez vira aviso e selo "Novo"', () {
      final antes = aplicarNovidades(null, 'ana@x.com', [nov('a')], agora).estado;
      final r = aplicarNovidades(antes, 'ana@x.com', [nov('a'), nov('b'), nov('c')], agora);
      expect(r.avisar.map((n) => n.id), ['b', 'c']);
      expect(r.estado.novos.keys, containsAll(['b', 'c']));
      // Conferir de novo sem nada novo: não repete o aviso, mantém o selo.
      final denovo = aplicarNovidades(r.estado, 'ana@x.com', [nov('a'), nov('b'), nov('c')], agora.add(const Duration(minutes: 15)));
      expect(denovo.avisar, isEmpty);
      expect(denovo.estado.novos.keys, containsAll(['b', 'c']));
    });

    test('selo "Novo" some depois de 3 dias ou quando o agendamento sai da lista', () {
      final antes = EstadoNovidades(email: 'ana@x.com', conhecidos: {'a', 'b'}, novos: {'a': agora, 'b': agora});
      final r = aplicarNovidades(antes, 'ana@x.com', [nov('a')], agora.add(const Duration(days: 1)));
      expect(r.estado.novos.keys, ['a']);
      final depois = aplicarNovidades(r.estado, 'ana@x.com', [nov('a')], agora.add(const Duration(days: 4)));
      expect(depois.estado.novos, isEmpty);
    });

    test('agendamento que some e volta não avisa de novo', () {
      final e1 = aplicarNovidades(null, 'ana@x.com', [nov('a')], agora).estado;
      final e2 = aplicarNovidades(e1, 'ana@x.com', const [], agora).estado;
      expect(aplicarNovidades(e2, 'ana@x.com', [nov('a')], agora).avisar, isEmpty);
    });

    test('outro usuário no mesmo celular começa do zero (sem aviso)', () {
      final e1 = aplicarNovidades(null, 'ana@x.com', [nov('a')], agora).estado;
      final r = aplicarNovidades(e1, 'bia@x.com', [nov('a'), nov('b')], agora);
      expect(r.avisar, isEmpty);
      expect(r.estado.email, 'bia@x.com');
    });

    test('estado ida e volta em JSON', () {
      final e = EstadoNovidades(email: 'ana@x.com', conhecidos: {'a'}, novos: {'a': agora.toUtc()});
      final l = EstadoNovidades.deJson(jsonDecode(jsonEncode(e.paraJson())))!;
      expect(l.email, 'ana@x.com');
      expect(l.conhecidos, {'a'});
      expect(l.novos['a'], agora.toUtc());
      expect(EstadoNovidades.deJson({'email': ''}), isNull);
    });

    test('texto da notificação', () {
      final hoje = DateTime(2026, 10, 28);
      expect(textoNovidade(nov('a', codigo: 'RV-2026-00012'), hoje: hoje), 'Entrada · Rua das Flores, 10 · Hoje 10:30 (RV-2026-00012)');
      expect(textoNovidade(nov('a', inicio: 'Manhã'), hoje: DateTime(2026, 10, 27)), 'Entrada · Rua das Flores, 10 · Amanhã Manhã');
      expect(tituloNovidades(1), 'Nova vistoria');
      expect(tituloNovidades(4), '4 novas vistorias');
    });

    test('lê a resposta leve da agenda-app', () {
      final l = lerNovidades(jsonEncode([
        {'id': 'x1', 'dia': '2026-10-28', 'inicio': '2026-10-28T10:30', 'tipo': 'SAIDA', 'endereco': 'Rua A, 1', 'codigo': 'RV-1'},
        {'id': '', 'dia': '2026-10-28'},
      ]));
      expect(l.single.id, 'x1');
      expect(l.single.tipo, TipoAgenda.saida);
      expect(l.single.codigo, 'RV-1');
    });

    test('e-mail do access_token (tarefa de segundo plano)', () {
      expect(emailDoToken(jwtCom({'email': 'Ana@X.com', 'sub': '1'})), 'ana@x.com');
      expect(emailDoToken('abc'), isNull);
      expect(emailDoToken(null), isNull);
      expect(emailDoToken(jwtCom({'sub': '1'})), isNull);
    });
  });

  group('Sobreposição do sistema (agenda manda no app)', () {
    final dia = DateTime(2026, 10, 28, 10, 30);
    AgendaItem item({String endereco = 'Rua A, 1', String inicio = '2026-10-28T10:30', String tipo = 'ENTRADA', String imob = 'Imob X', String obs = ''}) =>
        AgendaItem(id: 'ag1', dia: DateTime(2026, 10, 28), inicio: inicio, tipo: TipoAgenda.ler(tipo), imobiliaria: imob, endereco: endereco, obs: obs);
    Vistoria vist({DateTime? inicio, StatusVistoria status = StatusVistoria.agendada, String agendaId = 'ag1', DateTime? quando}) => Vistoria(
          id: 'v1',
          endereco: 'Rua A, 1',
          tipo: TipoVistoria.entrada,
          agendadaPara: quando ?? dia,
          solicitante: 'Imob X',
          agendaId: agendaId,
          inicio: inicio,
          status: status,
        );

    test('nada mudou → nenhum aviso', () {
      expect(camposMudados(vist(), item()), isEmpty);
      expect(planejarSobreposicao([vist()], [item()], deServidor: true, hoje: DateTime(2026, 10, 26)), isEmpty);
    });

    test('mudou endereço, hora, tipo e imobiliária', () {
      final c = camposMudados(vist(), item(endereco: 'Rua B, 2', inicio: '2026-10-28T14:00', tipo: 'SAIDA', imob: 'Outra'));
      expect(c, ['endereço', 'data e hora', 'tipo', 'imobiliária']);
      expect(juntarCampos(c), 'endereço, data e hora, tipo e imobiliária');
    });

    test('não começada → segue o sistema; começada → só aviso', () {
      final mudado = item(endereco: 'Rua B, 2');
      final a = planejarSobreposicao([vist()], [mudado], deServidor: true, hoje: DateTime(2026, 10, 26)).single;
      expect(a.aplicada, isTrue);
      expect(a.texto, contains('Atualizada pelo escritório'));
      final b = planejarSobreposicao([vist(inicio: dia, status: StatusVistoria.emAndamento)], [mudado],
              deServidor: true, hoje: DateTime(2026, 10, 26))
          .single;
      expect(b.aplicada, isFalse);
      expect(b.texto, contains('depois que a vistoria começou'));
    });

    test('saiu da agenda: avisa só com a lista do servidor e dentro da janela', () {
      expect(planejarSobreposicao([vist()], const [], deServidor: true, hoje: DateTime(2026, 10, 26)).single.saiuDaAgenda, isTrue);
      expect(planejarSobreposicao([vist()], const [], deServidor: false, hoje: DateTime(2026, 10, 26)), isEmpty);
      // Vistoria antiga (antes de ontem) não está mais na janela da agenda: sem aviso.
      expect(planejarSobreposicao([vist(quando: DateTime(2026, 10, 20))], const [], deServidor: true, hoje: DateTime(2026, 10, 26)), isEmpty);
    });

    test('concluída ou sem agendamento fica de fora', () {
      final concluida = vist(inicio: dia, status: StatusVistoria.enviada);
      expect(planejarSobreposicao([concluida], [item(endereco: 'Rua B')], deServidor: true, hoje: DateTime(2026, 10, 26)), isEmpty);
      final avulsa = Vistoria(id: 'v2', endereco: 'X', tipo: TipoVistoria.entrada, agendadaPara: dia);
      expect(planejarSobreposicao([avulsa], const [], deServidor: true, hoje: DateTime(2026, 10, 26)), isEmpty);
    });
  });

  group('Sobreposição no banco do celular', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('vistoria não começada segue o sistema; começada fica como está e ganha aviso', () async {
      final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      final dia = DateTime(2026, 10, 28, 10, 30);
      final a = await banco.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: dia, solicitante: 'Imob X', agendaId: 'ag1');
      final b = await banco.criarVistoria(endereco: 'Rua C, 3', tipo: TipoVistoria.entrada, agendadaPara: dia, solicitante: 'Imob X', agendaId: 'ag2');
      await banco.iniciar(b.id);
      final itens = [
        AgendaItem(id: 'ag1', dia: DateTime(2026, 10, 28), inicio: '2026-10-28T14:00', tipo: TipoAgenda.saida, imobiliaria: 'Imob Y', endereco: 'Rua B, 2'),
        AgendaItem(id: 'ag2', dia: DateTime(2026, 10, 28), inicio: '2026-10-28T10:30', imobiliaria: 'Imob X', endereco: 'Rua D, 4'),
      ];
      final avisos = await aplicarSobreposicao(banco, ResultadoAgenda(itens: itens), agora: DateTime(2026, 10, 26));
      final a2 = await banco.vistoria(a.id);
      expect(a2.endereco, 'Rua B, 2');
      expect(a2.tipo, TipoVistoria.saida);
      expect(a2.solicitante, 'Imob Y');
      expect(a2.agendadaPara.hour, 14);
      expect(avisos['ag1']!.aplicada, isTrue);
      final b2 = await banco.vistoria(b.id);
      expect(b2.endereco, 'Rua C, 3', reason: 'começada: o celular não troca sozinho');
      expect(avisos['ag2']!.aplicada, isFalse);
      expect(avisos['ag2']!.campos, ['endereço']);
      await banco.db.close();
    });
  });
}
