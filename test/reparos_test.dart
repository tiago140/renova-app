import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/reparos.dart';

void main() {
  const sala = Ambiente(id: 'a1', vistoriaId: 'v', nome: 'Sala', ordem: 0);
  const coz = Ambiente(id: 'a2', vistoriaId: 'v', nome: 'Cozinha', ordem: 1);
  Item it(String id, String amb, String nome, String desc, {String? pai}) =>
      Item(id: id, ambienteId: amb, nome: nome, descricao: desc, ordem: 0, paiId: pai, subitem: pai != null);

  final itens = {
    'a1': [
      it('t', 'a1', 'Teto', 'Laje com pintura nova na cor branca, sem manchas.'),
      it('p', 'a1', 'Paredes', 'Alvenaria com pintura nova, uma mancha próxima ao rodapé; duas tomadas funcionando.'),
      it('pl', 'a1', 'Planejados', 'Rack em MDF com porta quebrada.', pai: 'p'),
    ],
    'a2': [it('l', 'a2', 'Teto', 'Laje; lâmpada não acende.')],
  };

  test('numeração com subitem no 3º nível', () {
    final n = numeracao([sala, coz], itens);
    expect(n['t'], '1.1');
    expect(n['p'], '1.2');
    expect(n['pl'], '1.2.1');
    expect(n['l'], '2.1');
  });

  test('lista cada defeito com trecho e reparo; "sem manchas" não entra', () {
    final r = sugestaoDeReparos([sala, coz], itens, {
      'p': ['Defeito: furo'],
    });
    expect(r.map((x) => '${x.numero} ${x.reparo}'), [
      '1.2 Fazer pintura',
      '1.2 Fazer reparo e pintura',
      '1.2.1 Fazer substituição',
      '2.1 Trocar a lâmpada',
    ]);
    expect(r.first.defeito, 'uma mancha próxima ao rodapé');
    expect(r[1].defeito, 'furo (ver foto)');
  });

  test('componente danificado, defeito da IA, ajuste e manual entram sem repetir', () {
    var r = comComponentes({}, [const Componente(nome: 'tomada', estado: 'danificado')]);
    r = guardarDefeitosIa(r, [
      (descricao: 'mancha próxima ao rodapé', reparo: 'Fazer pintura'),
      (descricao: 'tomada danificada', reparo: 'Fazer substituição'),
    ]);
    r = ajustarReparo(r, 'ia:mancha próxima ao rodapé', reparo: 'Fazer pintura na mesma cor');
    r = reparoManual(r, descricao: 'rodapé solto', reparo: 'Fazer reparo');
    final item = Item(id: 'x', ambienteId: 'a1', nome: 'Paredes', descricao: 'Alvenaria.', ordem: 0, ficha: respostasParaJson(r));
    final lista = sugestaoDeReparos([sala], {'a1': [item]}, {});
    expect(lista.map((x) => '${x.defeito} → ${x.reparo}'), [
      'mancha próxima ao rodapé → Fazer pintura na mesma cor',
      'tomada danificada → Fazer substituição',
      'rodapé solto → Fazer reparo',
    ]);
    expect(lista.first.editado, isTrue);

    final removido = ajustarReparo(r, 'ia:tomada danificada', removido: true);
    final item2 = Item(id: 'x', ambienteId: 'a1', nome: 'Paredes', descricao: '', ordem: 0, ficha: respostasParaJson(removido));
    expect(sugestaoDeReparos([sala], {'a1': [item2]}, {}).length, 2);
    expect(sugestaoDeReparos([sala], {'a1': [item2]}, {}, incluirRemovidos: true).where((x) => x.removido).length, 1);
  });

  test('saída com "Estrutura · locador": o reparo sai a cargo do locador', () {
    Item saida(String id, String classificacao, String reparo) => Item(
        id: id, ambienteId: 'a1', nome: 'Teto', descricao: 'Com infiltração no canto.', ordem: 0,
        entradaItemId: 'e$id', entradaTexto: 'Laje.', situacao: 'alterado', classificacao: classificacao, reparo: reparo);
    final r = sugestaoDeReparos([sala], {
      'a1': [saida('1', 'manutencao', ''), saida('2', 'manutencao', 'A cargo do locador: revisar o telhado/laje'), saida('3', 'dano', 'Fazer reparo')],
    }, {});
    expect(r.map((x) => x.reparo), [
      'A cargo do locador: fazer reparo (verificar infiltração) e pintura',
      'A cargo do locador: revisar o telhado/laje',
      'Fazer reparo',
    ]);
  });
}
