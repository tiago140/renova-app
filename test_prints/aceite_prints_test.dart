// Prints do aceite/recusa de vistoria (fora de test/, não roda no CI).
// Uso: flutter test test_prints/aceite_prints_test.dart --dart-define=PRINTS=<pasta>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/telas/aceite_widgets.dart';
import 'package:renova_vistoria/telas/ui.dart';
import 'package:renova_vistoria/tema.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_aceite');

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _fonte('Poppins', [
      for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf',
    ]);
    await _fonte('JetBrainsMono', ['assets/fonts/JetBrainsMono.ttf']);
    await _fonte('MaterialIcons', ['/home/user/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    Directory(pasta).createSync(recursive: true);
  });

  final hoje = DateTime.now();
  DateTime dia(int mais) => DateTime(hoje.year, hoje.month, hoje.day).add(Duration(days: mais));
  String iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  final pendentes = [
    AgendaItem(
      id: 'ag-1',
      dia: dia(0),
      inicio: '${iso(dia(0))}T10:30',
      tipo: TipoAgenda.entrada,
      imobiliaria: 'Imobiliária Horizonte',
      endereco: 'Rua das Acácias, 214 - Ap. 32',
      bairro: 'Jardim Europa',
      cidade: 'Sorocaba',
      m2: 68,
      obs: 'Chaves com o porteiro. Inquilino entra no sábado.',
      codigo: 'RV-2026-00031',
      aceite: 'pendente',
    ),
    AgendaItem(
      id: 'ag-2',
      dia: dia(1),
      inicio: '${iso(dia(1))}T14:00',
      tipo: TipoAgenda.saida,
      imobiliaria: 'Lar Ideal Imóveis',
      endereco: 'Av. Barão de Tatuí, 1.020 - Casa 2',
      bairro: 'Centro',
      cidade: 'Sorocaba',
      m2: 240,
      mobiliado: true,
      codigo: 'RV-2026-00032',
      aceite: 'pendente',
    ),
  ];
  final aceita = AgendaItem(
    id: 'ag-3',
    dia: dia(2),
    inicio: '${iso(dia(2))}T09:00',
    tipo: TipoAgenda.constatacao,
    imobiliaria: 'Casa Nova Negócios',
    endereco: 'Rua XV de Novembro, 88',
    bairro: 'Vila Hortência',
    cidade: 'Sorocaba',
    codigo: 'RV-2026-00029',
  );

  Widget tela({bool escuro = false}) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: CoresRenova.marinho, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.apartment_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('R E N O V A',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CoresRenova.azul, letterSpacing: 2)),
                    Text('Agenda do painel',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              SecaoAceite(itens: pendentes, aoAceitar: (_) async {}, aoRecusar: (_) async {}),
              Padding(padding: const EdgeInsets.only(top: 8), child: Rotulo('${rotuloDia(aceita.dia)} · 1')),
              Cartao(
                cor: Color.alphaBlend(aceita.tipo.cor.withValues(alpha: 0.06), CoresRenova.painel),
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Selo(aceita.tipo.rotulo.toUpperCase(), cor: aceita.tipo.cor),
                    const SizedBox(width: 8),
                    Text(aceita.horario, style: TextStyle(fontWeight: FontWeight.w800, color: aceita.tipo.cor, fontSize: 16)),
                    const Spacer(),
                    Text(aceita.imobiliaria, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ]),
                  const SizedBox(height: 8),
                  SeloCodigo(aceita.codigo),
                  const SizedBox(height: 4),
                  Text(aceita.endereco, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(aceita.local, style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
                  const SizedBox(height: 10),
                  Row(children: [
                    OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.map_rounded, size: 18), label: const Text('Mapa')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                          onPressed: () {}, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Iniciar vistoria')),
                    ),
                  ]),
                ]),
              ),
            ],
          ),
        ),
      );

  Future<void> printar(WidgetTester tester, String nome, Widget conteudo,
      {bool escuro = false, Future<void> Function()? depois}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    final brilho = escuro ? Brightness.dark : Brightness.light;
    tester.platformDispatcher.platformBrightnessTestValue = brilho;
    CoresRenova.usar(brilho);
    final chave = GlobalKey();
    debugDisableShadows = false; // sombra como no celular (o teste desenha dura por padrão)
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: temaRenova(brilho), home: conteudo),
      ));
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (depois != null) {
        await depois();
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final imagem = await ro.toImage(pixelRatio: 3);
      final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  testWidgets('prints do aceite', (tester) async {
    await printar(tester, 'aceite_1_novas_vistorias', tela());
    await printar(tester, 'aceite_2_motivo_recusa', tela(), depois: () async {
      final ctx = tester.element(find.byType(SecaoAceite));
      // ignore: unawaited_futures
      escolherMotivoRecusa(ctx, pendentes.first);
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('Longe'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(find.byType(TextField), 'Estou em Piracicaba nesse dia');
    });
    await printar(tester, 'aceite_3_escuro', tela(escuro: true), escuro: true);
    CoresRenova.usar(Brightness.light);
  });
}
