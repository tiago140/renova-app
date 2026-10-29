import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/aceite_agenda.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/novidades_agenda.dart';
import 'package:renova_vistoria/dados/painel_remoto.dart';

AgendaItem item(String id, {String aceite = 'aceita'}) => AgendaItem(
      id: id,
      dia: DateTime(2026, 10, 28),
      inicio: '2026-10-28T10:30',
      tipo: TipoAgenda.entrada,
      endereco: 'Rua das Flores, 10',
      codigo: 'RV-2026-00012',
      aceite: aceite,
    );

RespostaAceite resp(String id, bool aceitar, {String? motivo}) =>
    RespostaAceite(agendaId: id, aceitar: aceitar, motivo: motivo, em: DateTime(2026, 10, 26, 9));

void main() {
  group('Aceite: estado da agenda', () {
    test('o servidor manda aceite; sem o campo (atribuição antiga) conta como aceita', () {
      final l = lerAgenda(jsonEncode([
        {'id': 'a', 'dia': '2026-10-28', 'aceite': 'pendente'},
        {'id': 'b', 'dia': '2026-10-28', 'aceite': 'aceita'},
        {'id': 'c', 'dia': '2026-10-28'},
      ]));
      expect(l.map((a) => a.pendenteAceite), [true, false, false]);
      // Ida e volta no cache mantém o pendente.
      final volta = lerAgenda(jsonEncode([for (final a in l) a.toJson()]));
      expect(volta.map((a) => a.pendenteAceite), [true, false, false]);
    });

    test('pendentes ficam separadas da agenda normal', () {
      final itens = [item('a', aceite: 'pendente'), item('b'), item('c', aceite: 'pendente')];
      expect(pendentesDeAceite(itens).map((a) => a.id), ['a', 'c']);
      expect(somenteAceitas(itens).map((a) => a.id), ['b']);
    });

    test('aceitar leva para a agenda; recusar some da lista', () {
      final itens = [item('a', aceite: 'pendente'), item('b', aceite: 'pendente')];
      final depois = aplicarRespostas(itens, [resp('a', true), resp('b', false, motivo: 'Longe')]);
      expect(depois.map((a) => a.id), ['a']);
      expect(depois.single.pendenteAceite, isFalse);
      expect(depois.single.codigo, 'RV-2026-00012', reason: 'o resto do item fica igual');
    });

    test('resposta para agendamento que não está na lista não muda nada', () {
      final itens = [item('a')];
      expect(aplicarResposta(itens, resp('zzz', false)).length, 1);
    });
  });

  group('Aceite: fila offline', () {
    test('última resposta de um agendamento vale; ida e volta em JSON', () {
      var fila = enfileirar(const [], resp('a', false, motivo: 'Agenda cheia'));
      fila = enfileirar(fila, resp('b', true));
      fila = enfileirar(fila, resp('a', true));
      expect(fila.map((r) => '${r.agendaId}:${r.aceitar}'), ['b:true', 'a:true']);
      final volta = filaDeJson(jsonDecode(jsonEncode(filaParaJson('Ana@X.com', fila))));
      expect(volta.length, 2);
      expect(volta.last.agendaId, 'a');
      expect(volta.last.aceitar, isTrue);
      expect(filaParaJson('Ana@X.com', fila)['email'], 'ana@x.com');
      expect(filaDeJson({'fila': [{'agenda_id': '', 'aceitar': true}, {'agenda_id': 'x', 'aceitar': 'sim'}]}), isEmpty);
      expect(filaDeJson('lixo'), isEmpty);
    });

    test('só erro de rede fica na fila; erro de regra não', () {
      expect(erroTemporario(const ErroPainel('Sem internet.', temporario: true)), isTrue);
      expect(erroTemporario(const ErroPainel('Sem conexão com o painel.', temporario: true)), isTrue);
      expect(erroTemporario(const ErroPainel('O painel demorou para responder.', temporario: true)), isTrue);
      expect(erroTemporario(const ErroPainel('x', indisponivel: true)), isTrue);
      expect(erroTemporario(const ErroPainel('Esta vistoria não está atribuída a você.')), isFalse);
      expect(erroTemporario(const ErroPainel('Vistoria já aceita. Para devolver, fale com o escritório.')), isFalse);
      // Pelo código do servidor, não pelo texto da mensagem.
      expect(erroTemporario(erroDoPainel(503, '')), isTrue);
      expect(erroTemporario(erroDoPainel(400, '{"message":"Sem internet no texto, mas é regra"}')), isFalse);
    });

    test('motivo: opção, texto ou os dois', () {
      expect(montarMotivo('Agenda cheia', ''), 'Agenda cheia');
      expect(montarMotivo('Longe', ' 60 km '), 'Longe — 60 km');
      expect(montarMotivo('Outro', 'Consulta médica'), 'Consulta médica');
      expect(montarMotivo('Outro', ''), 'Outro');
      expect(montarMotivo(null, ''), isNull);
    });

    test('resposta chama a RPC certa', () async {
      final chamadas = <String>[];
      PainelRemoto.rpcDeTeste = (nome, p) async {
        chamadas.add('$nome ${p['agenda_id']} ${p['motivo'] ?? ''}'.trim());
        return {'ok': true};
      };
      addTearDown(() => PainelRemoto.rpcDeTeste = null);
      await PainelRemoto.aceitar('a1');
      await PainelRemoto.recusar('a2', 'Longe');
      expect(chamadas, ['rv_app_aceitar a1', 'rv_app_recusar a2 Longe']);
    });
  });

  group('Aceite: notificação', () {
    test('pendente de aceite pede a resposta', () {
      final n = NovidadeAgenda.deItem(item('a', aceite: 'pendente'));
      expect(n.pendenteAceite, isTrue);
      expect(textoNovidade(n, hoje: DateTime(2026, 10, 28)),
          'Entrada · Rua das Flores, 10 · Hoje 10:30 (RV-2026-00012) — toque para aceitar ou recusar');
      expect(tituloNovidades(1, pendente: true), 'Nova vistoria agendada');
      expect(tituloNovidades(2, pendente: true), '2 novas vistorias agendadas');
      // Já aceita (ou atribuição antiga): texto de antes.
      expect(textoNovidade(NovidadeAgenda.deItem(item('a')), hoje: DateTime(2026, 10, 28)),
          'Entrada · Rua das Flores, 10 · Hoje 10:30 (RV-2026-00012)');
      expect(tituloNovidades(1), 'Nova vistoria');
    });
  });
}
