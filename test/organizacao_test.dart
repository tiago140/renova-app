import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dominio/catalogo.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/organizacao.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Vistoria _v(String id, DateTime quando, {StatusVistoria status = StatusVistoria.agendada, String endereco = 'Rua A'}) =>
    Vistoria(id: id, endereco: endereco, tipo: TipoVistoria.entrada, agendadaPara: quando, status: status);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('próximo pendente', () {
    const a1 = Ambiente(id: 'a1', vistoriaId: 'v', nome: 'Sala', ordem: 0);
    const a2 = Ambiente(id: 'a2', vistoriaId: 'v', nome: 'Cozinha', ordem: 1);

    test('entrada: sem texto ou sem foto, na ordem dos ambientes', () {
      final itens = {
        'a1': const [
          Item(id: 'i1', ambienteId: 'a1', nome: 'Teto', ordem: 0, descricao: 'Laje'),
          Item(id: 'i2', ambienteId: 'a1', nome: 'Piso', ordem: 1, descricao: 'Cerâmica'),
        ],
        'a2': const [Item(id: 'i3', ambienteId: 'a2', nome: 'Teto', ordem: 0)],
      };
      final r = itensPendentes([a1, a2], itens, {'i1': ['Canto 1']}, saida: false);
      expect([for (final (_, i) in r) i.id], ['i2', 'i3']);
    });

    test('entrada: teto, portas, janelas e piso pedem 4 fotos; os outros, 1', () {
      expect(fotosMinimasDoItem('Teto'), 4);
      expect(fotosMinimasDoItem('Portas'), 4);
      expect(fotosMinimasDoItem('Porta de entrada'), 4);
      expect(fotosMinimasDoItem('Janelas'), 4);
      expect(fotosMinimasDoItem('Piso'), 4);
      expect(fotosMinimasDoItem('Portão'), 1);
      expect(fotosMinimasDoItem('Paredes'), 1);
      final itens = {
        'a1': const [
          Item(id: 'i1', ambienteId: 'a1', nome: 'Teto', ordem: 0, descricao: 'Laje'),
          Item(id: 'i2', ambienteId: 'a1', nome: 'Paredes', ordem: 1, descricao: 'Alvenaria'),
          Item(id: 'i3', ambienteId: 'a1', nome: 'Piso', ordem: 2, descricao: 'Cerâmica'),
        ],
      };
      final fotos = {
        'i1': ['a', 'b', 'c'],
        'i2': ['a'],
        'i3': ['a', 'b', 'c', 'd'],
      };
      final f = faltasDeFotosEntrada([a1], itens, fotos);
      expect(f, hasLength(1));
      expect(f.single.descricao, 'Teto: 3 de 4 fotos');
      expect([for (final (_, i) in itensPendentes([a1], itens, fotos, saida: false, entrada: true)) i.id], ['i1']);
      expect(itensPendentes([a1], itens, fotos, saida: false), isEmpty);
    });

    test('saída: não verificado ou alteração sem foto', () {
      final itens = {
        'a1': const [
          Item(id: 'i1', ambienteId: 'a1', nome: 'Teto', ordem: 0, situacao: 'igual'),
          Item(id: 'i2', ambienteId: 'a1', nome: 'Piso', ordem: 1, situacao: 'alterado', descricao: 'Riscado'),
          Item(id: 'i3', ambienteId: 'a1', nome: 'Porta', ordem: 2),
        ],
      };
      final r = itensPendentes([a1], itens, const {}, saida: true);
      expect([for (final (_, i) in r) i.id], ['i2', 'i3']);
    });
  });

  test('grupos do início do dia', () {
    final agora = DateTime(2026, 10, 26, 9);
    final g = agruparAgenda([
      _v('ontem', DateTime(2026, 10, 25, 14)),
      _v('hoje', DateTime(2026, 10, 26, 15)),
      _v('amanha', DateTime(2026, 10, 27, 8)),
      _v('depois', DateTime(2026, 10, 30, 8)),
      _v('andando', DateTime(2026, 10, 26, 8), status: StatusVistoria.emAndamento),
      _v('feita', DateTime(2026, 10, 20), status: StatusVistoria.enviada),
    ], agora);
    expect(g[GrupoAgenda.andamento]!.map((v) => v.id), ['andando']);
    expect(g[GrupoAgenda.hoje]!.map((v) => v.id), ['ontem', 'hoje']);
    expect(g[GrupoAgenda.amanha]!.map((v) => v.id), ['amanha']);
    expect(g[GrupoAgenda.proximos]!.map((v) => v.id), ['depois']);
    expect(g[GrupoAgenda.concluidas]!.map((v) => v.id), ['feita']);

    final busca = agruparAgenda([_v('x', agora, endereco: 'Rua das Acácias, 214'), _v('y', agora)], agora, busca: 'acacias');
    expect(busca[GrupoAgenda.hoje]!.map((v) => v.id), ['x']);
  });

  test('busca do histórico: começo do endereço, sem acento', () {
    expect(buscaDoImovel('Rua das Acácias, 214 · Ap 32'), 'rua das acacias, 214');
    expect(buscaDoImovel('Avenida Presidente Juscelino Kubitschek, 1000').length, lessThanOrEqualTo(20));
  });

  test('senha nova: rv + 6, sem letras confusas', () {
    final s = gerarSenha(Random(1));
    expect(s, matches(RegExp(r'^rv[a-z2-9]{6}$')));
    expect(s.substring(2), isNot(matches(RegExp(r'[01loi]'))));
    expect(ehGestor('Ana@RenovaVistoria.com.br'), isTrue);
    expect(ehGestor('ana@gmail.com'), isFalse);
  });

  test('nomes de ambientes padronizados', () {
    expect(normalizarNomeAmbiente('  cozinha '), 'Cozinha');
    expect(normalizarNomeAmbiente('area de servico'), 'Área de serviço');
    expect(normalizarNomeAmbiente('sala de  tv'), 'Sala de tv');
    expect(normalizarNomeAmbiente('DESPENSA'), 'Despensa');
    final lista = listaDeAmbientes(['Sala', 'Hall', 'Banheiro suíte', 'Chaves', 'Escadaria']);
    expect(lista.take(3), ['Sala', 'Sala de jantar', 'Cozinha']);
    expect(lista, contains('Banheiro suíte'));
    expect(lista, isNot(contains('Hall')));
    expect(lista, isNot(contains('Chaves')));
    expect(tipoDoModelo('Hall de entrada'), 'Hall');
  });

  test('duplicar ambiente: estrutura ou com textos, logo abaixo; reordenar', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2025));
    final dorm = await b.adicionarAmbiente(
        vistoriaId: v.id, tipo: 'Dormitório', itens: const [ItemModelo('Teto'), ItemModelo('Paredes', cantos: true)]);
    final banh = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Banheiro', itens: const [ItemModelo('Teto')]);
    final paredes = (await b.itens(dorm.id)).firstWhere((i) => i.nome == 'Paredes');
    await b.salvarItem(paredes.copyWith(descricao: 'Alvenaria branca', material: 'alvenaria', ficha: '{"x":1}'));
    await b.adicionarItem(dorm.id, 'Planejados', paiId: paredes.id);

    final vazio = await b.duplicarAmbiente(dorm.id);
    expect(vazio.nome, 'Dormitório 2');
    final itensVazio = await b.itens(vazio.id);
    expect(itensVazio.map((i) => i.nome), ['Teto', 'Paredes', 'Planejados']);
    expect(itensVazio.every((i) => i.descricao.isEmpty && i.ficha.isEmpty), isTrue);
    expect(itensVazio[1].cantos, isTrue);
    expect(itensVazio[2].paiId, itensVazio[1].id);

    final comTexto = await b.duplicarAmbiente(dorm.id, comTextos: true);
    expect(comTexto.nome, 'Dormitório 3');
    final p = (await b.itens(comTexto.id)).firstWhere((i) => i.nome == 'Paredes');
    expect((p.descricao, p.material, p.ficha), ('Alvenaria branca', 'alvenaria', '{"x":1}'));
    expect(await b.fotosDoItem(p.id), isEmpty);

    // Cópia entra logo depois do original; o Banheiro vai para o fim.
    expect((await b.ambientes(v.id)).map((a) => a.nome), ['Dormitório', 'Dormitório 3', 'Dormitório 2', 'Banheiro']);

    await b.reordenarAmbientes([banh.id, dorm.id, vazio.id, comTexto.id]);
    expect((await b.ambientes(v.id)).map((a) => a.nome), ['Banheiro', 'Dormitório', 'Dormitório 2', 'Dormitório 3']);

    // Com outro nome: a cópia do Dormitório vira Suíte (ou o nome digitado), com os mesmos itens.
    final suite = await b.duplicarAmbiente(dorm.id, nome: 'SUÍTE');
    expect(suite.nome, 'Suíte');
    expect((await b.itens(suite.id)).map((i) => i.nome), ['Teto', 'Paredes', 'Planejados']);
    final banh2 = await b.duplicarAmbiente(dorm.id, nome: 'Banheiro');
    expect(banh2.nome, 'Banheiro 2');
    expect((await b.duplicarAmbiente(dorm.id, nome: '  ')).nome, 'Dormitório 4');
  });
}
