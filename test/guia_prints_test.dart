// Prints do guia rápido do checklist (Tiago, 02/11/2026). Só roda com GUIA_PRINTS=1:
//   GUIA_PRINTS=1 flutter test --update-goldens test/guia_prints_test.dart
// As telas são as do app de verdade (mesmo código, mesma fonte), num celular de 360 × 780.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/marcas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/telas/aceite_widgets.dart';
import 'package:renova_vistoria/telas/componente_sheet.dart';
import 'package:renova_vistoria/telas/conferir_pecas_sheet.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _guia = Platform.environment['GUIA_PRINTS'] == '1';
const _tela = Key('tela');

bool _fontes = false;
Future<void> _carregarFontes() async {
  if (_fontes) return;
  _fontes = true;
  final poppins = FontLoader('Poppins');
  for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    poppins.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Poppins-$peso.ttf').readAsBytesSync())));
  }
  await poppins.load();
  final mono = FontLoader('JetBrainsMono')
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/JetBrainsMono.ttf').readAsBytesSync())));
  await mono.load();
  // Ícones de verdade (sem isso os testes mostram quadradinhos).
  final exe = Platform.resolvedExecutable;
  final i = exe.indexOf('/bin/cache/');
  if (i > 0) {
    final f = File('${exe.substring(0, i)}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (f.existsSync()) {
      final icones = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await icones.load();
    }
  }
  Marcas.instancia = Marcas.deJson(File('assets/marcas.json').readAsStringSync());
}

void _celular(WidgetTester tester, {double altura = 780}) {
  _atual = tester;
  tester.view.physicalSize = Size(1080, altura * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _esperar(WidgetTester tester, [int vezes = 5]) async {
  for (var i = 0; i < vezes; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Rola a folha aberta até [alvo] aparecer (sem derrubar o print se não achar).
Future<void> _rolarAte(WidgetTester tester, Finder alvo, {double passo = 250}) async {
  try {
    final rolaveis = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable));
    final r = find.byType(Scrollable);
    await tester.scrollUntilVisible(alvo, passo,
        scrollable: (rolaveis.evaluate().isNotEmpty ? rolaveis : r).hitTestable().first, maxScrolls: 40);
    await tester.drag((rolaveis.evaluate().isNotEmpty ? rolaveis : r).hitTestable().first, const Offset(0, -120));
  } catch (_) {}
  await _esperar(tester, 3);
}

/// Print em alta (3×, como o celular): para caber nítido no slide.
WidgetTester? _atual;
Future<void> _print(String nome) async {
  final tester = _atual!;
  await tester.runAsync(() async {
    final ro = tester.renderObject<RenderRepaintBoundary>(find.byKey(_tela));
    final img = await ro.toImage(pixelRatio: 3);
    final dados = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('test/guia/$nome.png');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(dados!.buffer.asUint8List());
  });
}

final _fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());

/// Banheiro com Teto, Paredes e Piso; [fichas] preenche itens (nome → respostas).
Future<void> _abrirItem(
  WidgetTester tester, {
  required String abrir,
  TipoVistoria tipo = TipoVistoria.entrada,
  String garantia = '',
  Map<String, Map<String, Object?>> fichas = const {},
  Map<String, String> entradaTexto = const {},
  String ambienteTipo = 'Banheiro',
  Map<String, List<String>> subitens = const {},
}) async {
  late Servicos servicos;
  late Vistoria vistoria;
  late Ambiente ambiente;
  late String idInicial;
  await tester.runAsync(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _carregarFontes();
    final tmp = await Directory.systemTemp.createTemp('guia_');
    addTearDown(() => tmp.delete(recursive: true));
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    addTearDown(banco.db.close);
    servicos = Servicos(
      banco,
      CofreFotos(raiz: tmp, registro: banco),
      ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync()),
      _fichas,
    );
    vistoria = await banco.criarVistoria(
        endereco: 'Rua das Flores, 120 · ap. 42', tipo: tipo, agendadaPara: DateTime(2026, 11, 3), garantia: garantia);
    ambiente = await banco.adicionarAmbiente(
        vistoriaId: vistoria.id,
        tipo: ambienteTipo,
        itens: const [ItemModelo('Teto'), ItemModelo('Paredes'), ItemModelo('Piso')]);
    var itens = await banco.itens(ambiente.id);
    for (final e in subitens.entries) {
      final pai = itens.firstWhere((i) => i.nome == e.key);
      for (final n in e.value) {
        await banco.adicionarItem(ambiente.id, n, paiId: pai.id);
      }
    }
    itens = await banco.itens(ambiente.id);
    for (final i in itens) {
      final r = fichas[i.nome];
      if (r == null) continue;
      final frase = juntarFraseEComponentes(_fichas.comporFrase(_fichas.fichaPara(i.nome), r), componentesDe(r));
      await banco.salvarItem(i.copyWith(ficha: respostasParaJson(r), descricao: tipo == TipoVistoria.entrada ? frase : ''));
      if (entradaTexto[i.nome] case final t?) {
        await banco.db.update('item', {'entrada_texto': t}, where: 'id = ?', whereArgs: [i.id]);
      }
    }
    itens = await banco.itens(ambiente.id);
    idInicial = itens.firstWhere((i) => i.nome == abrir).id;
  });
  _celular(tester);
  await tester.pumpWidget(RepaintBoundary(
    key: _tela,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaRenova(),
      home: AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: ambiente, itemIdInicial: idInicial),
    ),
  ));
  await _esperar(tester);
}

/// Folha sozinha (peça, conferência), como aparece por cima da tela do item.
Future<void> _abrirFolha(WidgetTester tester, Widget folha, {double altura = 1250}) async {
  await tester.runAsync(_carregarFontes);
  _celular(tester, altura: altura);
  await tester.pumpWidget(RepaintBoundary(
    key: _tela,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaRenova(),
      home: Scaffold(
        backgroundColor: const Color(0xFF3A3F55),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: CoresRenova.painel,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: Padding(padding: const EdgeInsets.only(top: 18), child: folha),
          ),
        ),
      ),
    ),
  ));
  await _esperar(tester, 3);
}

const _paredes = <String, Object?>{
  'material': 'alvenaria',
  'pintura': 'nova',
  'cor': 'branca',
  'rev_onde': 'área de banho',
  'rev_material': 'cerâmica',
  'rev_padrao': 'padronizado',
  'rev_altura': 'até o teto',
  'rev_cor': 'cinza',
  'rev_desenho': 'com mescla marmorizada',
  'rev_estado': 'em bom estado',
  'rev_rejunte': 'em bom estado',
  chaveComponentes: [
    {'nome': 'registro', 'quantidade': 2, 'material': 'metal cromado', 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
    {'nome': 'ducha higiênica', 'quantidade': 1, 'tipo': 'com registro', 'marca': 'Deca', 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
    {'nome': 'porta-toalha', 'quantidade': 1, 'tipo': 'de argola', 'material': 'inox', 'estado': 'em bom estado'},
    {'nome': 'tomada', 'quantidade': 1, 'material': 'plástico', 'completude': 'completo', 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
  ],
};

void main() {
  testWidgets('01 item Paredes do banheiro, texto montado', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Paredes', fichas: {'Paredes': _paredes});
    await _print('01_item_paredes');
  });

  testWidgets('02 Detalhes: campos da ficha', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Paredes', fichas: {'Paredes': _paredes});
    await tester.tap(find.text('Detalhes').first);
    await _esperar(tester);
    await _print('02_detalhes_campos');
    // Área revestida, mais abaixo na mesma aba.
    await _rolarAte(tester, find.text('ÁREA REVESTIDA (PARTE DA PAREDE)').evaluate().isNotEmpty
        ? find.text('ÁREA REVESTIDA (PARTE DA PAREDE)')
        : find.textContaining('rea revestida'));
    await _print('03_area_revestida');
  });

  testWidgets('04 Detalhes: checklist do banheiro', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Paredes', fichas: {'Paredes': _paredes});
    await tester.tap(find.text('Detalhes').first);
    await _esperar(tester);
    await tester.tap(find.textContaining('Componentes').first);
    await _esperar(tester);
    await _print('04_checklist_componentes');
    await _rolarAte(tester, find.text('porta-papel'));
    await _print('05_checklist_banheiro');
  });

  testWidgets('06 peça: vidro com tipo próprio', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ComponenteSheet(
          inicial: Componente(nome: 'vidro', quantidade: 2, tipo: 'jateado', estado: 'em bom estado'),
          sugestoes: ['vidro', 'trinco', 'tela', 'roldana'],
        ));
    await _print('06_peca_vidro');
  });

  testWidgets('07 peça: lustre com lâmpadas e queimadas', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ComponenteSheet(
          inicial: Componente(
              nome: 'lustre', tipo: 'pendente', material: 'cristal', estado: 'em bom estado', lampada: 'LED',
              lampadas: 4, queimadas: 1, funcionamento: 'funcionando'),
          sugestoes: ['lustre', 'plafon', 'spot de embutir'],
        ),
        altura: 1500);
    await _print('07_peca_lustre');
  });

  testWidgets('08 peça: cuba com marca', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ComponenteSheet(
          inicial: Componente(nome: 'cuba', tipo: 'de apoio', material: 'louça', marca: 'Deca', estado: 'em bom estado'),
          sugestoes: ['cuba', 'torneira', 'sifão'],
        ));
    await _print('08_peca_cuba_marca');
  });

  testWidgets('09 Piso do banheiro: atalhos de subitem', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Piso', fichas: {
      'Piso': {'tipo': 'porcelanato', 'estado': 'em bom estado', 'cor': 'bege', 'rejunte': 'em bom estado'},
    });
    await tester.tap(find.text('Subitem').first);
    await _esperar(tester);
    await _print('09_piso_atalhos');
  });

  testWidgets('09b Paredes do banheiro: subitens da parede', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Paredes', fichas: {'Paredes': _paredes});
    await tester.tap(find.text('Subitem').first);
    await _esperar(tester);
    await _print('09b_paredes_subitens');
  });

  testWidgets('10 garantia: alerta ao trocar a pintura nova', skip: !_guia, (tester) async {
    await _abrirItem(tester,
        abrir: 'Paredes', garantia: 'fianca', fichas: {'Paredes': {'material': 'alvenaria', 'pintura': 'nova', 'cor': 'branca'}});
    await tester.tap(find.text('Detalhes').first);
    await _esperar(tester);
    final chip = find.widgetWithText(ChoiceChip, 'em bom estado');
    await tester.tap(chip.first);
    await _esperar(tester);
    await _print('10_garantia_alerta');
  });

  testWidgets('11 saída: conferir peças com a entrada', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ConferirPecasSheet(
          nomeItem: 'Teto',
          pecas: [
            Componente(nome: 'lustre', estado: 'em bom estado', lampada: 'LED', lampadas: 4, funcionamento: 'funcionando'),
            Componente(nome: 'spot de embutir', quantidade: 3, estado: 'em bom estado', lampada: 'LED'),
          ],
          fichaEntrada: {},
        ));
    // Duas lâmpadas queimadas no lustre (o "+" de "Lâmpadas queimadas agora").
    final mais = find.byIcon(Icons.add_rounded);
    await tester.tap(mais.at(1));
    await tester.pump();
    await tester.tap(mais.at(1));
    await _esperar(tester, 2);
    await _print('11_saida_conferir_pecas');
  });

  testWidgets('12 saída: botão Conferir peças no item', skip: !_guia, (tester) async {
    await _abrirItem(tester,
        abrir: 'Paredes',
        tipo: TipoVistoria.saida,
        fichas: {'Paredes': _paredes},
        entradaTexto: {
          'Paredes': 'Alvenaria com pintura nova na cor branca, área de banho com cerâmica padronizada até o teto na cor '
              'cinza com mescla marmorizada, em bom estado, com rejunte em bom estado; dois registros de metal cromado em bom estado, funcionando.',
        });
    await _print('12_saida_item');
  });

  // ---- Versão 137/138 (Tiago, 03/11/2026)

  testWidgets('13 vários subitens de uma vez', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Piso', ambienteTipo: 'Cozinha', fichas: {
      'Piso': {'tipo': 'porcelanato', 'estado': 'em bom estado', 'cor': 'bege', 'rejunte': 'em bom estado'},
    });
    await tester.tap(find.text('Subitem').first);
    await _esperar(tester);
    for (final n in ['Geladeira', 'Fogão', 'Lava-louças']) {
      final chip = find.widgetWithText(FilterChip, n);
      if (chip.evaluate().isNotEmpty) await tester.tap(chip.first);
      await tester.pump();
    }
    await _esperar(tester, 2);
    await _print('13_subitens_varios');
  });

  testWidgets('14 peça com vários tipos', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ComponenteSheet(
          inicial: Componente(
              nome: 'porta-toalha', quantidade: 3, material: 'metal cromado', marca: 'Deca', estado: 'em bom estado',
              porTipo: {'de barra': 1, 'de argola': 1, 'de gancho': 1}),
          sugestoes: ['porta-toalha', 'porta-papel', 'saboneteira'],
        ),
        altura: 1500);
    await _print('14_peca_varios_tipos');
  });

  testWidgets('15 puxador do box', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ComponenteSheet(
          inicial: Componente(nome: 'puxador', tipo: 'em H', material: 'inox', estado: 'em bom estado'),
          sugestoes: ['folha', 'roldana', 'trilho', 'puxador'],
          fichaId: 'box',
          nomeItem: 'Box',
        ));
    await _print('15_puxador_box');
  });

  testWidgets('16 porta do gabinete', skip: !_guia, (tester) async {
    await _abrirFolha(
        tester,
        const ComponenteSheet(
          inicial: Componente(nome: 'porta', quantidade: 2, tipo: 'de giro', material: 'MDF', marca: 'Cozimax', estado: 'em bom estado'),
          sugestoes: ['cuba', 'porta', 'gaveta', 'puxador'],
          fichaId: 'pia_gabinete',
          nomeItem: 'Pia e gabinete',
        ));
    await _print('16_porta_gabinete');
  });

  testWidgets('17 sofá com o tipo e as peças', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Sofá', ambienteTipo: 'Sala', subitens: {
      'Piso': ['Sofá'],
    }, fichas: {
      'Sofá': {
        'aparelho': 'sofá de três lugares',
        'material': ['tecido'],
        'cor': 'cinza',
        'estado': 'em bom estado',
        chaveComponentes: [
          {'nome': 'almofada', 'quantidade': 4, 'material': 'tecido', 'estado': 'em bom estado'},
          {'nome': 'pé', 'quantidade': 4, 'material': 'madeira', 'estado': 'em bom estado'},
        ],
      },
    });
    await _print('17_sofa_item');
    await tester.tap(find.text('Detalhes').first);
    await _esperar(tester);
    await _print('17b_sofa_detalhes');
  });

  testWidgets('18 enxoval peça a peça', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Enxoval', ambienteTipo: 'Dormitório', subitens: {
      'Piso': ['Enxoval'],
    }, fichas: {
      'Enxoval': {
        chaveComponentes: [
          {'nome': 'toalha de banho', 'quantidade': 4, 'material': 'algodão', 'estado': 'em bom estado'},
          {'nome': 'lençol', 'quantidade': 2, 'material': 'percal', 'estado': 'novo'},
          {'nome': 'fronha', 'quantidade': 4, 'material': 'percal', 'estado': 'novo'},
          {'nome': 'edredom', 'quantidade': 1, 'estado': 'em bom estado', 'excecoes': [
            {'quantidade': 1, 'problema': 'manchado'},
          ]},
        ],
      },
    });
    await _print('18_enxoval_item');
    await tester.tap(find.text('Detalhes').first);
    await _esperar(tester);
    await _rolarAte(tester, find.text('travesseiro'));
    await _print('18b_enxoval_checklist');
  });

  testWidgets('19 acabamento da superfície', skip: !_guia, (tester) async {
    await _abrirItem(tester, abrir: 'Paredes', ambienteTipo: 'Sala', fichas: {
      'Paredes': {'material': 'alvenaria', 'superficie': 'massa corrida', 'pintura': 'nova', 'cor': 'branca'},
    });
    await _print('19_superficie_item');
    await tester.tap(find.text('Detalhes').first);
    await _esperar(tester);
    await _print('19b_superficie_campos');
  });

  // Cores definidas pelo locador no agendamento (27/11/2026): o vistoriador vê no começo da observação.
  testWidgets('20 cores do locador na vistoria nova', skip: !_guia, (tester) async {
    await tester.runAsync(_carregarFontes);
    _celular(tester, altura: 1100);
    await tester.pumpWidget(RepaintBoundary(
      key: _tela,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaRenova(),
        home: Scaffold(
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              SecaoAceite(
                itens: [
                  AgendaItem(
                    id: 'guia-cores',
                    dia: DateTime(2026, 12, 2),
                    inicio: '2026-12-02T09:00',
                    tipo: TipoAgenda.entrada,
                    imobiliaria: 'Imobiliária Exemplo',
                    endereco: 'Rua das Acácias, 214 - Ap 32',
                    bairro: 'Jardim Primavera',
                    cidade: 'Piracicaba/SP',
                    m2: 68,
                    codigo: 'REVIST-2026-00120',
                    aceite: 'pendente',
                    garantia: 'fianca',
                    obs: 'CORES DO LOCADOR: teto branca, paredes branco gelo, portas branca, janelas branca, '
                        'Quarto 2: parede azul (Suvinil Azul Sereno) · CHAVES: na portaria',
                  ),
                ],
                aoAceitar: (_) async {},
                aoRecusar: (_) async {},
              ),
            ]),
          ),
        ),
      ),
    ));
    await _esperar(tester, 3);
    await _print('20_cores_do_locador');
  });
}
