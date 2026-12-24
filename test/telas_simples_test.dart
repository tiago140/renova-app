import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/informativo.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/resumo_envio.dart';
import 'package:renova_vistoria/dominio/termo.dart';
import 'package:renova_vistoria/telas/envio_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

LinhaEnvio _l(int total, int ok, {bool textos = true, bool aberta = false}) =>
    LinhaEnvio(id: '$total-$ok', endereco: 'Rua A, 10', emAndamento: aberta, total: total, ok: ok, textos: textos);

Termo _termo({SituacaoTermo situacao = SituacaoTermo.compareceu}) => Termo.fechar(
    situacao: situacao,
    representante: false,
    nome: '  Maria   de Exemplo ',
    cpf: '529.982.247-25',
    emNomeDe: 'ignorado',
    tracos: const [
      [
        [0.1, 0.2],
        [0.3, 0.4]
      ]
    ],
    endereco: 'Rua A, 10',
    tipoVistoria: 'saida',
    em: DateTime.utc(2026, 12, 24, 19, 5),
    aparelho: 'teste',
    vistoriador: 'v');

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Envio', () {
    test('porcentagem só chega a 100 com as fotos e os textos', () {
      expect(_l(40, 38).porcento, 95);
      expect(_l(1000, 999).porcento, 99);
      expect(_l(40, 40, textos: false).porcento, 99);
      expect(_l(40, 40).porcento, 100);
      expect(_l(0, 0, textos: false).porcento, 0);
    });
    test('situação', () {
      SituacaoEnvio s(List<LinhaEnvio> l, {bool logado = true, bool semRede = false, bool falhou = false}) =>
          situacaoDoEnvio(l, logado: logado, semRede: semRede, falhou: falhou);
      expect(s([]), SituacaoEnvio.vazio);
      expect(s([_l(2, 2)]), SituacaoEnvio.completo);
      expect(s([_l(2, 1)]), SituacaoEnvio.enviando);
      expect(s([_l(2, 1)], semRede: true), SituacaoEnvio.semInternet);
      expect(s([_l(2, 1)], falhou: true), SituacaoEnvio.falha);
      expect(s([_l(2, 2)], logado: false), SituacaoEnvio.semLogin);
    });
    test('fotos no sistema', () {
      expect(fotosNoSistema(0, 0), '0 fotos');
      expect(fotosNoSistema(1, 1), '1 foto no sistema');
      expect(fotosNoSistema(8, 5), '8 fotos, 3 subindo');
    });
    for (final largura in [320.0, 411.0]) {
      for (final letra in [1.0, 1.6]) {
        testWidgets('tela sem estouro em $largura com letra $letra', (t) async {
          t.view.physicalSize = Size(largura, 700);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          await t.pumpWidget(MediaQuery(
            data: MediaQueryData(size: Size(largura, 700), textScaler: TextScaler.linear(letra)),
            child: MaterialApp(
              builder: (c, f) => MediaQuery(
                  data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: f!),
              home: Scaffold(
                body: EnvioVisual(
                  linhas: [_l(120, 37), _l(40, 40), _l(0, 0, textos: false, aberta: true)],
                  situacao: SituacaoEnvio.semInternet,
                ),
              ),
            ),
          ));
          expect(t.takeException(), isNull);
          expect(find.text('Tentar agora'), findsOneWidget);
          expect(find.text('30%'), findsOneWidget);
        });
      }
    }
  });

  group('Registros', () {
    test('reconhece Observação e Termo; com alteração vira item comum', () {
      expect(registroDoItem('Imóvel', 'Observação'), TipoRegistro.observacao);
      expect(registroDoItem('imovel', 'Observações'), TipoRegistro.observacao);
      expect(registroDoItem('Termo de comparecimento', 'Termo', ''), TipoRegistro.termo);
      expect(registroDoItem('Imóvel', 'Observação', 'alterado'), isNull);
      expect(registroDoItem('Sala', 'Observação'), isNull);
      expect(registroDoItem('Imóvel', 'Piso'), isNull);
    });
  });

  group('Termo', () {
    test('CPF', () {
      expect(formatarCpf('52998224725'), '529.982.247-25');
      expect(formatarCpf('5299'), '529.9');
      expect(cpfValido('529.982.247-25'), isTrue);
      expect(cpfValido('529.982.247-26'), isFalse);
      expect(cpfValido('111.111.111-11'), isFalse);
      expect(mascararCpf('52998224725'), '***.982.247-**');
    });
    test('o que falta, em ordem', () {
      expect(faltaNoTermo(nome: 'Maria', cpf: '', pontos: 0), 'Escreva o nome completo');
      expect(faltaNoTermo(nome: 'Maria Lima', cpf: '529', pontos: 0), 'Complete o CPF');
      expect(faltaNoTermo(nome: 'Maria Lima', cpf: '52998224726', pontos: 0), 'CPF inválido: confira os números');
      expect(faltaNoTermo(nome: 'Maria Lima', cpf: '52998224725', pontos: 3), 'Falta a assinatura');
      expect(faltaNoTermo(nome: 'Maria Lima', cpf: '52998224725', pontos: 30), '');
    });
    test('fechado com o SHA-256 do texto; ausente não leva nome, CPF nem assinatura', () {
      final t = _termo();
      expect(t.hash, sha256.convert(utf8.encode(t.dados)).toString());
      final d = t.ler()!;
      expect(d['nome'], 'Maria de Exemplo');
      expect(d['cpf'], '52998224725');
      expect(d['em'], '2026-12-24T19:05:00.000Z');
      expect('${d['declaracao']}', contains('à vistoria de saída do imóvel situado em Rua A, 10'));
      final a = _termo(situacao: SituacaoTermo.ausente).ler()!;
      expect([a['nome'], a['cpf'], a['tracos'], a['declaracao']], ['', '', null, '']);
    });
  });

  group('no banco', () {
    late Banco banco;
    late String vid;
    setUp(() async {
      banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      final v = await banco.criarVistoria(endereco: 'Rua A', tipo: TipoVistoria.saida, agendadaPara: DateTime.utc(2026));
      vid = v.id;
    });
    tearDown(() => banco.db.close());

    test('termo vai na raiz do snapshot; sem termo o snapshot é o de antes', () async {
      final antes = await exportarVistoria(banco, vid);
      expect(antes.containsKey('termo'), isFalse);
      expect((antes['vistoria'] as Map).containsKey('termo'), isFalse);
      await banco.salvarTermo(vid, _termo());
      final depois = await exportarVistoria(banco, vid);
      expect((depois['termo'] as Map)['hash'], _termo().hash);
      expect((depois['vistoria'] as Map).containsKey('termo'), isFalse);
      expect((await banco.termo(vid))!.resumo, startsWith('assinado por Maria de Exemplo'));
    });

    test('registro: abre uma vez só e, em branco, some ao finalizar', () async {
      final (a, i, novo) = await banco.abrirRegistro(vid, TipoRegistro.observacao);
      expect(novo, isTrue);
      expect((await banco.abrirRegistro(vid, TipoRegistro.observacao)).$2.id, i.id);
      final snap = await exportarVistoria(banco, vid);
      expect(((snap['itens'] as List).single as Map).containsKey('extra'), isFalse);
      await banco.limparRegistrosVazios(vid);
      expect(await banco.ambientes(vid), isEmpty);
      final (b, j, _) = await banco.abrirRegistro(vid, TipoRegistro.observacao);
      await banco.gravarDescricao(j.id, 'Imóvel com mudança em andamento.');
      await banco.limparRegistrosVazios(vid);
      expect((await banco.itens(b.id)).single.id, j.id);
      expect(a.nome, 'Imóvel');
    });

    test('saída: item e subitem a mais em ambiente que veio da entrada; o da entrada continua sem sair', () async {
      final amb = await banco.adicionarAmbiente(vistoriaId: vid, tipo: 'Sala', itens: const []);
      final piso = await banco.adicionarItem(amb.id, 'Piso');
      await banco.db.update('vistoria', {'entrada_id': 'e1'}, where: 'id = ?', whereArgs: [vid]);
      await banco.db.update('item', {'entrada_item_id': 'x1'}, where: 'id = ?', whereArgs: [piso.id]);
      expect(await banco.ambienteDaEntrada(amb.id), isTrue);
      final novo = await banco.adicionarItem(amb.id, 'Prateleira');
      final sub = await banco.adicionarItem(amb.id, 'Tapete', paiId: piso.id);
      final itens = {for (final m in (await exportarVistoria(banco, vid))['itens'] as List) (m as Map)['id']: m['extra']};
      expect(itens, {piso.id: null, novo.id: 1, sub.id: 1});
      await expectLater(banco.excluirItem(piso.id), throwsA(anything));
      await banco.excluirItem(novo.id);
      expect((await banco.itens(amb.id)).map((i) => i.nome), ['Piso', 'Tapete']);
    });
  });
}
