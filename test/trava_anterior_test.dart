import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/trava_conclusao.dart';

final _desde = DateTime(2026, 12, 23, 8);

Vistoria v(String id, {StatusVistoria status = StatusVistoria.emAndamento, DateTime? inicio, String? agenda}) => Vistoria(
    id: id, endereco: 'Rua $id, 1', tipo: TipoVistoria.entrada, agendadaPara: _desde, status: status,
    inicio: inicio ?? _desde.add(const Duration(hours: 1)), agendaId: agenda ?? 'rv-$id');

Item i(String nome, {String texto = '', String situacao = ''}) =>
    Item(id: nome, ambienteId: 'a', nome: nome, descricao: texto, situacao: situacao, ordem: 0);

void main() {
  final nova = v('nova', status: StatusVistoria.agendada);
  String? falta(List<Vistoria> l, Map<String, int> f, {Set<String> ignorar = const {}, Vistoria? alvo}) =>
      vistoriaSemFinalizar([...l, nova], f, alvo: alvo ?? nova, desde: _desde, ignorar: ignorar)?.id;

  test('fotografada e não concluída trava a próxima; concluída libera', () {
    expect(falta([v('a')], {'a': 80}), 'a');
    expect(falta([v('a', status: StatusVistoria.finalizadaAguardandoEnvio)], {'a': 80}), isNull);
    expect(falta([v('a', status: StatusVistoria.enviada)], {'a': 80}), isNull);
  });
  test('só aberta, sem foto, não trava', () => expect(falta([v('a')], {'a': 0}), isNull));
  test('as antigas, de antes da regra, não param a equipe', () {
    expect(falta([v('a', inicio: _desde.subtract(const Duration(days: 9)))], {'a': 300}), isNull);
  });
  test('duas abertas: pede a mais antiga; liberada no escritório não conta', () {
    final b = v('b', inicio: _desde.add(const Duration(minutes: 5)));
    expect(falta([v('a'), b], {'a': 5, 'b': 5}), 'b');
    expect(falta([v('a'), b], {'a': 5, 'b': 5}, ignorar: {'b'}), 'a');
  });
  test('treino não trava nem é travado', () {
    expect(falta([v('a', agenda: 'treino-1')], {'a': 5}), isNull);
    expect(falta([v('a')], {'a': 5}, alvo: v('t', agenda: 'treino-2')), isNull);
  });
  test('entrada: todo item precisa de descrição; saída: situação e o que mudou', () {
    const amb = Ambiente(id: 'a', vistoriaId: 'v', nome: 'Sala', ordem: 0);
    List<String> sem(List<Item> l, {bool saida = false}) => itensSemTexto([amb], {'a': l}, saida: saida);
    expect(sem([i('Teto'), i('Piso', texto: 'Cerâmica branca em bom estado')]), hasLength(1));
    expect(sem([i('Teto', situacao: 'igual')], saida: true), isEmpty);
    expect(sem([i('Teto')], saida: true).single, contains('falta marcar se mudou'));
    expect(sem([i('Teto', situacao: 'alterado')], saida: true).single, contains('falta escrever o que mudou'));
    expect(sem([i('Teto', situacao: 'alterado', texto: 'Mancha de umidade no canto')], saida: true), isEmpty);
  });
}
