import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/fechamento.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

// Conferências antes de concluir (Tiago, 11/11/2026): os três medidores como
// "não possui", revistoria aprovada sem foto e nome de ambiente curto demais.
void main() {
  Medidor m(TipoMedidor t, {bool naoPossui = false}) =>
      Medidor(vistoriaId: 'v1', tipo: t, naoPossui: naoPossui, numero: 'A123', leitura: '00456');

  group('os três medidores como "não possui"', () {
    test('energia, água e gás sem medidor pede confirmação', () {
      expect(todosMedidoresNaoPossui([for (final t in TipoMedidor.values) m(t, naoPossui: true)]), isTrue);
    });

    test('basta um medidor existir (ou não ter sido informado) para não perguntar', () {
      expect(
          todosMedidoresNaoPossui([
            m(TipoMedidor.energia),
            m(TipoMedidor.agua, naoPossui: true),
            m(TipoMedidor.gas, naoPossui: true),
          ]),
          isFalse);
      expect(todosMedidoresNaoPossui([m(TipoMedidor.agua, naoPossui: true), m(TipoMedidor.gas, naoPossui: true)]),
          isFalse);
      expect(todosMedidoresNaoPossui(const []), isFalse);
    });
  });

  group('revistoria: aprovado sem foto', () {
    const sala = Ambiente(id: 'a1', vistoriaId: 'v1', nome: 'Sala', ordem: 0);
    Item item(String id, String situacao) =>
        Item(id: id, ambienteId: 'a1', nome: 'Item $id', ordem: 0, situacao: situacao);

    test('lista só os aprovados que não têm foto', () {
      final itens = {
        'a1': [item('1', 'aprovado'), item('2', 'aprovado'), item('3', 'reprovado'), item('4', '')],
      };
      final lista = aprovadosSemFoto([sala], itens, {
        '2': [null],
      });
      expect([for (final (a, i) in lista) '${a.titulo} › ${i.nome}'], ['Sala › Item 1']);
    });

    test('todos com foto: nada a avisar', () {
      final itens = {
        'a1': [item('1', 'aprovado')],
      };
      expect(
          aprovadosSemFoto([sala], itens, {
            '1': [null, 'Defeito: Trinca'],
          }),
          isEmpty);
    });
  });

  group('nome de ambiente curto', () {
    test('menos de 3 letras pede confirmação', () {
      expect(nomeDeAmbienteCurto('Ha'), isTrue);
      expect(nomeDeAmbienteCurto('Ha 2'), isTrue);
      expect(nomeDeAmbienteCurto('Á'), isTrue);
      expect(nomeDeAmbienteCurto(''), isTrue);
    });

    test('nomes normais e a sigla WC passam', () {
      expect(nomeDeAmbienteCurto('Hall'), isFalse);
      expect(nomeDeAmbienteCurto('Bar'), isFalse);
      expect(nomeDeAmbienteCurto('Suíte 1'), isFalse);
      expect(nomeDeAmbienteCurto('WC'), isFalse);
      expect(nomeDeAmbienteCurto('Wc 2'), isFalse);
    });
  });
}
