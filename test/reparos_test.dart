import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/conferencia.dart';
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

  // Reparo pelo que o defeito descreve (Tiago, 30/10/2026) — os mesmos casos de tools/test_reparos_coerentes.py.
  group('reparo coerente com o defeito', () {
    List<String> rep(String nome, String texto, [List<String?> marcas = const []]) => sugestaoDeReparos(
          [sala],
          {'a1': [it('x', 'a1', nome, texto)]},
          {'x': marcas},
        ).map((x) => '${x.defeito} → ${x.reparo}').toList();

    test('ventilador no teto não é lâmpada; oração sem sujeito ganha o componente', () {
      expect(rep('Teto', 'Laje com pintura em bom estado; um ventilador de teto com três pás que não funciona.'),
          ['um ventilador de teto com três pás que não funciona → Fazer reparo']);
      expect(rep('Teto', 'Laje em bom estado; um ventilador de teto na cor branca, com quatro pás, sem lâmpada, não funciona.'),
          ['um ventilador de teto na cor branca, com quatro pás, sem lâmpada, não funciona → Fazer reparo']);
      expect(rep('Teto', 'Laje em bom estado; um plafon de plástico com lâmpada que não acende.').single, endsWith('→ Trocar a lâmpada'));
    });

    test('vidro troca o vidro; tanque, calçada e piso sem pintura; parede com pintura', () {
      expect(rep('Portas', 'De madeira em bom estado; vidro ondulado com trinca na área próxima à maçaneta.'),
          ['vidro ondulado com trinca na área próxima à maçaneta → Trocar o vidro']);
      expect(rep('Paredes', 'Alvenaria em bom estado; tanque na cor verde com trincas na parte interna da cuba.').single,
          endsWith('→ Fazer reparo'));
      expect(rep('Calçada', 'Cimentado com vários pontos de rachaduras.').single, endsWith('→ Fazer reparo'));
      expect(rep('Piso', 'Duas peças de cerâmica trincadas perto do ralo.').single, endsWith('→ Trocar as peças danificadas'));
      expect(rep('Paredes', 'Alvenaria com pintura em bom estado, com uma trinca acima da porta.').single,
          endsWith('→ Fazer reparo e pintura'));
    });

    test('foto marcada com o mesmo defeito do texto não repete', () {
      expect(rep('Calçada', 'Concreto em bom estado, com vários pontos de rachaduras.', ['Defeito: Trinca']),
          ['com vários pontos de rachaduras → Fazer reparo']);
      expect(categoriaDaMarcacao('Defeito: Trinca'), 'trinca');
    });

    test('texto livre e reparo da IA que contradiz o defeito', () {
      expect(reparoParaTexto('Chuveiro elétrico não funciona', 'Paredes'), 'Fazer reparo');
      expect(reparoParaTexto('Torneira pingando, com vazamento', 'Pia'), 'Trocar torneira');
      expect(reparoParaTexto('Tomada danificada', 'Paredes'), 'Fazer substituição');
      expect(reparoParaTexto('Puxador faltando', 'Armário'), 'Fazer substituição');
      expect(reparoCoerente('Trocar a lâmpada', 'Ventilador de teto não funciona', 'Teto'), 'Fazer reparo');
      expect(reparoCoerente('Fazer reparo e pintura', 'Vidro da janela trincado', 'Janelas'), 'Trocar o vidro');
      expect(reparoCoerente('Trocar a lâmpada', 'Lâmpada queimada', 'Teto'), 'Trocar a lâmpada');
    });

    test('ajuste antigo do vistoriador (trecho sem sujeito) continua valendo', () {
      final r = ajustarReparo({}, 'texto:não funciona', reparo: 'Trocar o ventilador');
      final item = Item(id: 'x', ambienteId: 'a1', nome: 'Teto', descricao: 'Laje em bom estado; um ventilador de teto, não funciona.',
          ordem: 0, ficha: respostasParaJson(r));
      expect(sugestaoDeReparos([sala], {'a1': [item]}, {}).map((x) => '${x.defeito} → ${x.reparo}'),
          ['um ventilador de teto, não funciona → Trocar o ventilador']);
    });
  });

  test('"sem riscos nem manchas" não é defeito (nem/ou ligam a negação)', () {
    expect(defeitosNoTexto('box de vidro novo, sem riscos nem manchas nos vidros'), isEmpty);
    expect(defeitosNoTexto('sem nenhum risco ou manchas'), isEmpty);
    expect(defeitosNoTexto('com manchas e riscos'), ['mancha', 'risco']);
    expect(defeitosNoTexto('sem espelho quebrado'), ['quebrado']);
  });
}
