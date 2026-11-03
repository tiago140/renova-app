import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/entrada_saida.dart';
import 'package:renova_vistoria/dados/laudo_para_saida.dart';
import 'package:renova_vistoria/dados/leitor_laudo.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/reparos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('saída nasce da entrada: mesmos ambientes, itens, subitens e textos', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final e = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2025));
    final sala = await b.adicionarAmbiente(
        vistoriaId: e.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Paredes')]);
    final itens = await b.itens(sala.id);
    await b.salvarItem(itens[1].copyWith(descricao: 'Alvenaria com pintura nova na cor branca.'));
    await b.adicionarItem(sala.id, 'Planejados', paiId: itens[1].id);
    await b.salvarChaves(e.id, comChaves: true, quantidade: 4, descricao: 'simples');
    await b.salvarMedidor(Medidor(vistoriaId: e.id, tipo: TipoMedidor.agua, leitura: '1.234', ligado: true));

    final s = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026));
    await b.montarSaidaDaEntrada(s.id, e.id);

    final ambs = await b.ambientes(s.id);
    expect(ambs.single.nome, 'Sala');
    final novos = await b.itens(ambs.single.id);
    expect(novos.map((i) => i.nome), ['Teto', 'Paredes', 'Planejados']);
    expect(novos[1].entradaTexto, 'Alvenaria com pintura nova na cor branca.');
    expect(novos[2].paiId, novos[1].id);
    expect(novos[1].situacao, '');

    final r = (await b.resumoEntrada(s.id))!;
    expect(r.quantidadeChaves, 4);
    expect(r.medidor(TipoMedidor.agua)!.leitura, '1.234');
    expect(consumo('1.234', '1.398'), 164);

    await b.salvarItem(novos[1].copyWith(situacao: 'alterado', descricao: 'Com manchas de sujeira, fazer pintura.',
        classificacao: 'dano', reparo: 'Fazer pintura'));
    final salvo = (await b.itens(ambs.single.id))[1];
    expect(salvo.verificado, isTrue);
    expect(Classificacao.de(salvo.classificacao), Classificacao.dano);
  });

  test('saída a partir de laudo lido, com subitem pelo número', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final s = await b.criarVistoria(endereco: 'Rua B', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026));
    await b.montarSaidaDeEstrutura(s.id, const [
      AmbienteEntrada('Cozinha', [
        ItemEntrada(numero: '5.1', nome: 'Teto', texto: 'Gesso.'),
        ItemEntrada(numero: '5.2', nome: 'Paredes', texto: 'Alvenaria.'),
        ItemEntrada(numero: '5.2.1', nome: 'Armário', texto: 'MDF.', paiNumero: '5.2'),
      ]),
    ], const ResumoEntrada(origem: 'laudo', empresa: 'Outra'));
    final itens = await b.itens((await b.ambientes(s.id)).single.id);
    expect(itens.last.paiId, itens[1].id);
    expect((await b.resumoEntrada(s.id))!.origem, 'laudo');
  });

  test('revistoria nasce da saída só com os apontamentos e as faxinas', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final s = await b.criarVistoria(endereco: 'Rua C', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026));
    final sala = await b.adicionarAmbiente(
        vistoriaId: s.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Paredes')]);
    final itens = await b.itens(sala.id);
    await b.salvarItem(itens[0].copyWith(situacao: 'igual'));
    await b.salvarItem(itens[1].copyWith(
        situacao: 'alterado', descricao: 'Com manchas de sujeira.', reparo: 'Fazer pintura', classificacao: 'dano'));
    await b.salvarFaxina(sala.id, true, '');
    final r = await b.criarVistoria(endereco: 'Rua C', tipo: TipoVistoria.revistoria, agendadaPara: DateTime(2026));
    await b.montarRevistoriaDaSaida(r.id, s.id);
    final novos = await b.itens((await b.ambientes(r.id)).single.id);
    expect(novos.map((i) => i.nome), ['Faxina', 'Paredes']);
    expect(novos.last.entradaTexto, 'Com manchas de sujeira. (Fazer pintura)');
    await b.salvarItem(novos.last.copyWith(situacao: 'aprovado'));
    expect((await b.itens(novos.last.ambienteId)).last.verificado, isTrue);
  });

  test('revistoria a partir do laudo da saída em PDF: só apontamentos, faxina primeiro', () async {
    const laudo = LaudoLido(tipo: 'saida', data: '2026-10-01', vistoriador: 'Fulano', empresa: 'Outra', ambientes: [
      AmbienteLido(nome: 'Sala', itens: [
        ItemLido(numero: '1.1', nome: 'Teto', texto: 'Sem alterações.'),
        ItemLido(numero: '1.2', nome: 'Paredes', texto: 'Com manchas de sujeira. Reparo: fazer pintura.'),
        ItemLido(numero: '1.2.1', nome: 'Rodapé', texto: 'Solto.', subitem: true, pai: '1.2'),
        ItemLido(numero: '1.3', nome: 'Piso', texto: ''),
        ItemLido(numero: '1.4', nome: 'Faxina', texto: 'Necessária'),
      ]),
      AmbienteLido(nome: 'Cozinha', itens: [
        ItemLido(nome: 'Pia', texto: 'Conforme entrada.'),
        ItemLido(nome: 'Limpeza', texto: 'Não necessária.'),
      ]),
      AmbienteLido(nome: 'Banheiro', itens: [
        ItemLido(nome: 'Faxina', texto: 'Realizar faxina completa no box e nos azulejos, com remoção de limo.'),
      ]),
    ]);
    final estrutura = estruturaRevistoriaDoLaudo(laudo);
    expect(estrutura.map((a) => a.nome), ['Sala', 'Banheiro']);
    expect(estrutura.first.itens.map((i) => i.nome), ['Faxina', 'Paredes', 'Rodapé']);
    expect(estrutura.first.itens.first.texto, textoFaxinaPadrao);
    expect(estrutura.first.itens.every((i) => i.paiNumero.isEmpty), isTrue);
    expect(estrutura.last.itens.single.texto, contains('remoção de limo'));

    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final r = await b.criarVistoria(endereco: 'Rua C', tipo: TipoVistoria.revistoria, agendadaPara: DateTime(2026));
    await b.montarSaidaDeEstrutura(r.id, estrutura, resumoRevistoriaDoLaudo(laudo));
    final ambs = await b.ambientes(r.id);
    final itens = await b.itens(ambs.first.id);
    expect(itens.map((i) => i.nome), ['Faxina', 'Paredes', 'Rodapé']);
    expect(itens[1].entradaTexto, 'Com manchas de sujeira. Reparo: fazer pintura.');
    expect(itens.every((i) => i.situacao == '' && i.paiId == null), isTrue);
    final resumo = (await b.resumoEntrada(r.id))!;
    expect(resumo.origem, 'laudo');
    expect(resumo.vistoriador, 'Fulano');
  });

  test('origem indicada pelo painel fica guardada na vistoria (banco v8)', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final o = OrigemIndicada(id: 'abc', tipo: 'entrada', data: DateTime(2026, 10, 3, 9), vistoriador: 'Fulano');
    final v = await b.criarVistoria(
        endereco: 'Rua D', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026), origemRemota: o.paraTexto());
    expect(OrigemIndicada.ler(v.origemRemota)!.rotulo, 'Entrada de 03/10/2026 · Fulano');
    await b.salvarOrigemRemota(v.id, OrigemIndicada(id: 'xyz', tipo: 'constatacao').paraTexto());
    final lida = OrigemIndicada.ler((await b.vistoria(v.id)).origemRemota)!;
    expect(lida.id, 'xyz');
    expect(lida.tipoVistoria, TipoVistoria.constatacao);
    expect(OrigemIndicada.ler('quebrado'), isNull);
    expect(OrigemIndicada.ler(null), isNull);
  });

  test('visita frustrada: vistoria vazia sai do celular; com foto, não', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final v = await b.criarVistoria(endereco: 'Rua B, 2', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026), agendaId: 'ag-1');
    await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Teto')]);
    await b.excluirVistoriaVazia(v.id);
    expect(await b.ambientes(v.id), isEmpty);
    expect(await b.vistoriaDaAgenda('ag-1'), isNull);
  });

  test('reordenar os itens principais leva os subitens junto', () async {
    final b = await Banco.abrir(caminho: inMemoryDatabasePath);
    final v = await b.criarVistoria(endereco: 'Rua C, 3', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final a = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Paredes'), ItemModelo('Piso')]);
    var itens = await b.itens(a.id);
    await b.adicionarItem(a.id, 'Sofá', paiId: itens[2].id);
    itens = await b.itens(a.id);
    final principais = itens.where((i) => i.paiId == null).toList();
    await b.reordenarItens([principais[2].id, principais[0].id, principais[1].id]);
    expect((await b.itens(a.id)).map((i) => i.nome), ['Piso', 'Sofá', 'Teto', 'Paredes']);
  });
}

