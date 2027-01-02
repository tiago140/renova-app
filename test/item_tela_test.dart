import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Monta a tela do item com um banco em memória (Teto, Paredes, Piso).
Future<({Servicos servicos, Vistoria vistoria, Ambiente ambiente, List<Item> itens})> _montar(
  WidgetTester tester, {
  TipoVistoria tipo = TipoVistoria.entrada,
  double letra = 1,
  double teclado = 0,
  Future<void> Function(Banco b, List<Item> itens)? preparar,
}) async {
  late Servicos servicos;
  late Vistoria vistoria;
  late Ambiente ambiente;
  late List<Item> itens;
  await tester.runAsync(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _carregarFontes();
    final tmp = await Directory.systemTemp.createTemp('item_tela_');
    addTearDown(() => tmp.delete(recursive: true));
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    addTearDown(banco.db.close);
    servicos = Servicos(
      banco,
      CofreFotos(raiz: tmp, registro: banco),
      ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync()),
      Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync()),
    );
    vistoria = await banco.criarVistoria(endereco: 'Rua A, 1', tipo: tipo, agendadaPara: DateTime(2026));
    ambiente = await banco.adicionarAmbiente(
        vistoriaId: vistoria.id,
        tipo: 'Sala',
        itens: const [ItemModelo('Teto'), ItemModelo('Paredes'), ItemModelo('Piso')]);
    itens = await banco.itens(ambiente.id);
    if (preparar != null) {
      await preparar(banco, itens);
      itens = await banco.itens(ambiente.id);
    }
  });
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: temaRenova(),
    home: MediaQuery(
      data: MediaQueryData(
          size: const Size(360, 780),
          textScaler: TextScaler.linear(letra),
          viewInsets: EdgeInsets.only(bottom: teclado)),
      child: AmbienteItemPage(
          servicos: servicos, vistoria: vistoria, ambiente: ambiente, itemIdInicial: itens.first.id),
    ),
  ));
  await _esperarBanco(tester);
  return (servicos: servicos, vistoria: vistoria, ambiente: ambiente, itens: itens);
}

/// Inter de verdade (a do app): larguras reais para conferir se algo vaza.
bool _fontes = false;
Future<void> _carregarFontes() async {
  if (_fontes) return;
  _fontes = true;
  final poppins = FontLoader('Inter');
  for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/Inter-$peso.ttf').readAsBytesSync();
    poppins.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await poppins.load();
}

/// Deixa o banco (isolado de verdade) responder e redesenha.
Future<void> _esperarBanco(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump();
  }
}

void main() {
  testWidgets('falar o ambiente no item: soma o texto sem apagar o que está escrito, e desfaz', (tester) async {
    final m = await _montar(tester);
    await tester.enterText(find.byType(TextField).first, 'Gesso.');
    await tester.pump();
    await tester.ensureVisible(find.text('Falar o ambiente'));
    await tester.tap(find.text('Falar o ambiente'));
    await _esperarBanco(tester);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'teto pintado de branco, piso de porcelanato, armário embutido em bom estado');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('marque para criar'));
    await tester.tap(find.textContaining('marque para criar'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Aplicar em'));
    await tester.tap(find.textContaining('Aplicar em'));
    await tester.pumpAndSettle();
    await _esperarBanco(tester);
    await tester.pumpAndSettle();
    var salvos = (await tester.runAsync(() => m.servicos.banco.itens(m.ambiente.id)))!;
    expect(salvos.first.descricao, startsWith('Gesso. '));
    // O que o ambiente não tinha entra como subitem de Paredes.
    final armario = salvos.firstWhere((i) => i.nome == 'Armário embutido');
    expect(armario.paiId, salvos.firstWhere((i) => i.nome == 'Paredes').id);
    expect(armario.descricao, 'Armário embutido em bom estado.');
    await tester.tap(find.text('DESFAZER'));
    await _esperarBanco(tester);
    salvos = (await tester.runAsync(() => m.servicos.banco.itens(m.ambiente.id)))!;
    expect(salvos.first.descricao, 'Gesso.');
    expect(salvos.last.descricao, isEmpty);
    expect(salvos.length, 3);
  });

  testWidgets('troca de item é imediata e o item anterior é gravado por trás', (tester) async {
    final m = await _montar(tester);
    expect(find.text('Teto'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Gesso com pintura branca.');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    // Um quadro só: a tela já está no próximo item, sem esperar o banco.
    await tester.pump();
    expect(find.text('Paredes'), findsWidgets);

    await _esperarBanco(tester);
    final salvos = (await tester.runAsync(() => m.servicos.banco.itens(m.ambiente.id)))!;
    expect(salvos.first.descricao, 'Gesso com pintura branca.');

    // Voltar mostra o texto que estava na memória, na hora.
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pump();
    expect(find.text('Gesso com pintura branca.'), findsOneWidget);
    await _esperarBanco(tester);
  });

  testWidgets('gravações seguidas do mesmo item ficam na ordem (vale a última)', (tester) async {
    final m = await _montar(tester);
    final campo = find.byType(TextField).first;
    for (final t in ['Primeiro texto.', 'Segundo texto.', 'Terceiro texto final.']) {
      await tester.enterText(campo, t);
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pump();
    }
    await _esperarBanco(tester);
    final salvos = (await tester.runAsync(() => m.servicos.banco.itens(m.ambiente.id)))!;
    expect(salvos.first.descricao, 'Terceiro texto final.');
  });

  testWidgets('letra grande (1,3×): entrada com texto à mão não vaza', (tester) async {
    await _montar(tester, letra: 1.3);
    await tester.enterText(find.byType(TextField).first, 'Texto escrito à mão ' * 30);
    await tester.pump();
    // Só quatro botões, como no iPhone; o resto mora em "Mais".
    for (final t in ['Ditar', 'Corrigir', 'Detalhes', 'Mais']) {
      expect(find.text(t), findsOneWidget);
    }
    // Texto comprido empurra os botões para baixo: a tela rola até eles.
    await tester.ensureVisible(find.text('Mais'));
    await tester.pump();
    await tester.tap(find.text('Mais'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (final t in ['Descrever pelas fotos', 'Frases favoritas', 'Voltar ao texto dos detalhes', 'Adicionar subitem']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await _esperarBanco(tester);
  });

  testWidgets('letra grande (1,3×): saída com alteração não vaza', (tester) async {
    await _montar(tester, tipo: TipoVistoria.saida, letra: 1.3, preparar: (b, itens) async {
      await b.db.update('item', {'entrada_texto': 'Gesso liso com pintura branca em bom estado. ' * 12},
          where: 'id = ?', whereArgs: [itens.first.id]);
      await b.salvarItem(itens.first.copyWith(situacao: 'alterado', descricao: 'Com trinca na parede, fazer reparo. ' * 20));
    });
    expect(find.text('Com alteração'), findsOneWidget);
    // A entrada fica à vista numa faixa fixa acima do cartão da saída, com o atalho das fotos.
    expect(find.textContaining('Entrada: ', findRichText: true), findsWidgets);
    expect(find.text('Sem fotos da entrada'), findsOneWidget);
    expect(find.textContaining('Gesso liso com pintura branca'), findsOneWidget);
    expect(tester.getTopLeft(find.textContaining('Entrada: ', findRichText: true).first).dy, lessThan(tester.getTopLeft(find.text('Com alteração')).dy));
    expect(tester.takeException(), isNull);
    await _esperarBanco(tester);
  });

  testWidgets('resumo do ambiente no pé: todos os itens, toque vai ao item', (tester) async {
    await _montar(tester, preparar: (b, itens) async {
      await b.salvarItem(itens[2].copyWith(descricao: 'Porcelanato bege em bom estado.'));
    });
    expect(find.text('Ambiente: Sala'), findsOneWidget);
    expect(find.textContaining('sem texto', findRichText: true), findsWidgets);
    final piso = find.textContaining('Porcelanato bege', findRichText: true);
    expect(piso, findsOneWidget);
    await tester.ensureVisible(piso);
    await tester.tap(piso);
    await tester.pump();
    // O cabeçalho já mostra o Piso e o texto dele.
    expect(find.text('Porcelanato bege em bom estado.'), findsOneWidget);
    await _esperarBanco(tester);
  });

  testWidgets('saída com teclado aberto e letra 1,3×: entrada e texto cabem', (tester) async {
    await _montar(tester, tipo: TipoVistoria.saida, letra: 1.3, teclado: 320, preparar: (b, itens) async {
      await b.db.update('item', {'entrada_texto': 'Piso cerâmico bege com rejunte cinza. ' * 15},
          where: 'id = ?', whereArgs: [itens.first.id]);
      await b.salvarItem(itens.first.copyWith(situacao: 'alterado', descricao: 'Com manchas, fazer faxina. ' * 25));
    });
    expect(find.textContaining('Entrada: ', findRichText: true), findsWidgets);
    expect(tester.takeException(), isNull);
    await _esperarBanco(tester);
  });

  testWidgets('saída: "Sem alteração" é um toque e já segue para o próximo item', (tester) async {
    final m = await _montar(tester, tipo: TipoVistoria.saida);
    await tester.tap(find.text('Sem alteração'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Paredes'), findsWidgets);
    await _esperarBanco(tester);
    final salvos = (await tester.runAsync(() => m.servicos.banco.itens(m.ambiente.id)))!;
    expect(salvos.first.situacao, 'igual');
  });

  testWidgets('saída: texto com infiltração sugere "Estrutura · locador" e reparos do locador', (tester) async {
    final m = await _montar(tester, tipo: TipoVistoria.saida, preparar: (b, itens) async {
      await b.salvarItem(itens.first.copyWith(situacao: 'alterado'));
    });
    await tester.enterText(find.byType(TextField).first, 'Com infiltração no canto, manchas de umidade.');
    await tester.pump();
    await _esperarBanco(tester);
    expect(find.text('REPARO · A CARGO DO LOCADOR'), findsOneWidget);
    expect(find.text('Locador: eliminar infiltração e refazer acabamento'), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'A cargo do locador · estrutura'));
    expect(chip.selected, isTrue);

    // Negação: a sugestão sai sozinha.
    await tester.enterText(find.byType(TextField).first, 'Com manchas de sujeira, sem infiltração.');
    await tester.pump();
    expect(find.text('REPARO · A CARGO DO LOCADOR'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await _esperarBanco(tester);
    final salvo = (await tester.runAsync(() => m.servicos.banco.itens(m.ambiente.id)))!.first;
    expect(salvo.classificacao, '');
    expect(salvo.reparo, '');
  });

  testWidgets('saída: escolha do vistoriador vale mais que a sugestão', (tester) async {
    await _montar(tester, tipo: TipoVistoria.saida, preparar: (b, itens) async {
      await b.salvarItem(itens.first.copyWith(situacao: 'alterado', classificacao: 'dano'));
    });
    await tester.enterText(find.byType(TextField).first, 'Com infiltração no canto.');
    await tester.pump();
    await _esperarBanco(tester);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Dano · cobrar')).selected, isTrue);
    expect(find.text('REPARO · A CARGO DO LOCADOR'), findsNothing);
  });

  testWidgets('checklist rápido: 30 toques seguidos e o texto acompanha (Tiago, 02/11)', (tester) async {
    await _montar(tester);
    await tester.tap(find.text('Detalhes').first);
    await _esperarBanco(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final opcoes = ['nova', 'velha', 'em bom estado'];
    for (var i = 0; i < 30; i++) {
      // O último é o dos Detalhes, por cima; o primeiro é o cartão Pintura da tela.
      await tester.tap(find.widgetWithText(ChoiceChip, opcoes[i % 3]).last);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
    // O 30º toque foi "em bom estado": o texto já está com ele, sem atraso.
    expect(find.textContaining('pintura em bom estado'), findsWidgets);
    expect(find.textContaining('pintura velha'), findsNothing);
    await _esperarBanco(tester);
  });

  testWidgets('Pintura a um toque na tela do item, e a frase acompanha', (tester) async {
    await _montar(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'nova').first);
    await tester.pump();
    expect(find.textContaining('nova', findRichText: true), findsWidgets);
    expect(tester.takeException(), isNull);
    await _esperarBanco(tester);
  });

  testWidgets('Detalhes numa lista só: uma linha aberta por vez, valor na linha fechada', (tester) async {
    await _montar(tester, letra: 1.3);
    await tester.tap(find.text('Detalhes').first);
    await _esperarBanco(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Pronto'), findsOneWidget);
    expect(tester.widgetList<LinhaDetalhe>(find.byType(LinhaDetalhe)).where((l) => l.aberta), hasLength(1));
    await tester.tap(find.widgetWithText(ChoiceChip, 'nova').last);
    await tester.pump();
    // Fecha a pintura: a linha mostra o que foi escolhido.
    await tester.tap(find.descendant(of: find.byType(LinhaDetalhe).first, matching: find.byType(InkWell)).first);
    await tester.pump();
    expect(find.descendant(of: find.byType(LinhaDetalhe).first, matching: find.text('nova')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _esperarBanco(tester);
  });

  for (final altura in [330.0, 420.0]) {
    for (final letra in [1.0, 1.6]) {
      testWidgets('tela do item cabe em $altura de altura (PDF em meia tela) com letra $letra', (tester) async {
        await _montar(tester, tipo: TipoVistoria.saida, letra: letra, preparar: (b, itens) async {
          await b.db.update('item', {'entrada_texto': 'Gesso liso com pintura branca. ' * 6},
              where: 'id = ?', whereArgs: [itens.first.id]);
          await b.salvarItem(itens.first.copyWith(situacao: 'alterado', descricao: 'Com trinca, fazer reparo. ' * 8));
        });
        tester.view.physicalSize = Size(320 * 3, altura * 3);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await _esperarBanco(tester);
      });
    }
  }

  // Tiago, 24/12/2026: texto de 500 caracteres ou mais não pode ser cortado nem passar por cima do que vem embaixo.
  for (final letra in [1.0, 1.25]) {
    testWidgets('texto comprido cresce e empurra o resto (letra $letra)', (tester) async {
      final longo = 'Com manchas de umidade no canto e pintura descascando perto da janela, fazer reparo. ' * 8;
      await _montar(tester, tipo: TipoVistoria.saida, letra: letra, preparar: (b, itens) async {
        await b.db.update('item', {'entrada_texto': 'Alvenaria com pintura branca nova, duas tomadas em bom estado. ' * 12},
            where: 'id = ?', whereArgs: [itens.first.id]);
        await b.salvarItem(itens.first.copyWith(situacao: 'alterado', descricao: longo));
      });
      expect(tester.takeException(), isNull);
      final campo = find.byType(EditableText).first;
      final caixa = tester.renderObject<RenderBox>(campo).size.height;
      // Cabe inteiro na própria caixa: não há rolagem por dentro.
      expect(tester.state<EditableTextState>(campo).widget.scrollController?.position.maxScrollExtent ?? 0, 0);
      expect(caixa, greaterThan(200));
      // O que vem depois começa abaixo do texto.
      final embaixo = find.textContaining('REPARO').first;
      expect(tester.getTopLeft(embaixo).dy, greaterThanOrEqualTo(tester.getBottomLeft(campo).dy));
      // A entrada comprida abre inteira no "Ver mais" e também empurra o resto.
      final antes = tester.getTopLeft(campo).dy;
      await tester.tap(find.text('Ver mais'));
      await tester.pump();
      expect(tester.getTopLeft(campo).dy, greaterThan(antes));
      expect(tester.takeException(), isNull);
      await _esperarBanco(tester);
    });
  }
}
