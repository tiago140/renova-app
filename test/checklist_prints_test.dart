// Prints do checklist do app do vistoriador para apresentação (Tiago, 03/12/2026).
// Só roda com CHECKLIST_PRINTS=1:
//   CHECKLIST_PRINTS=1 flutter test test/checklist_prints_test.dart
// Telas de verdade (mesmo código e fonte do app), num celular de 360 × 800 (PNG 1080 × 2400).
// Dados 100% de exemplo: endereço, imobiliária e textos inventados.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/desfazer.dart';
import 'package:renova_vistoria/dados/painel_remoto.dart';
import 'package:renova_vistoria/dados/preferencias.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/conferencia.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/marcas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/redator.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';
import 'package:renova_vistoria/telas/fotos_item_page.dart';
import 'package:renova_vistoria/telas/vistoria_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _ligado = Platform.environment['CHECKLIST_PRINTS'] == '1';
const _tela = Key('tela');

/// Data do dia em que os prints são gerados (nome dos arquivos).
final _data = () {
  final d = DateTime.now();
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${dois(d.month)}-${dois(d.day)}';
}();

const _endereco = 'Rua dos Ipês (exemplo), 85 · ap. 12';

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
  // Os ambientes abrem direto (sem a etapa obrigatória dos medidores na frente).
  Preferencias.instancia.gravarBool(chaveMedidoresNoInicio, false);
}

WidgetTester? _atual;

void _celular(WidgetTester tester) {
  _atual = tester;
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _esperar(WidgetTester tester, [int vezes = 5]) async {
  for (var i = 0; i < vezes; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Fotos de exemplo: decodifica as imagens na tela antes do print.
Future<void> _imagens(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      final w = e.widget as Image;
      try {
        await precacheImage(w.image, e);
      } catch (_) {}
    }
  });
  await _esperar(tester, 3);
}

Future<void> _print(String tela) async {
  final tester = _atual!;
  await _imagens(tester);
  await tester.runAsync(() async {
    final ro = tester.renderObject<RenderRepaintBoundary>(find.byKey(_tela));
    final img = await ro.toImage(pixelRatio: 3);
    final dados = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('test/checklist/${_data}_checklist_$tela.png');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(dados!.buffer.asUint8List());
  });
}

/// Toca se achar (rola até aparecer); devolve se tocou.
Future<bool> _tocar(WidgetTester tester, Finder f, {bool longo = false}) async {
  if (f.evaluate().isEmpty) return false;
  try {
    await tester.ensureVisible(f.first);
    await tester.pump();
  } catch (_) {}
  try {
    longo ? await tester.longPress(f.first, warnIfMissed: false) : await tester.tap(f.first, warnIfMissed: false);
  } catch (_) {
    return false;
  }
  await _esperar(tester, 4);
  return true;
}

/// Rola até [alvo] ficar no alto da área rolável (rótulo do campo e as opções logo abaixo).
Future<void> _rolarAte(WidgetTester tester, Finder alvo) async {
  if (alvo.evaluate().isEmpty) return;
  try {
    await tester.runAsync(() async {});
    Scrollable.ensureVisible(alvo.evaluate().first, alignment: 0.02);
    await tester.pump(const Duration(milliseconds: 300));
  } catch (_) {}
  await _esperar(tester, 3);
}

Finder _texto(String t) => find.text(t).evaluate().isNotEmpty ? find.text(t) : find.textContaining(t);

// ---------------------------------------------------------------------------
// Dados de exemplo

final _fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
final _modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());

const _teto = <String, Object?>{
  'material': 'laje',
  'superficie': 'massa corrida',
  'pintura': 'nova',
  'cor': 'branca',
  chaveComponentes: [
    {'nome': 'plafon', 'quantidade': 1, 'material': 'acrílico', 'estado': 'em bom estado', 'lampada': 'LED', 'lampadas': 1, 'funcionamento': 'funcionando'},
  ],
};

const _paredes = <String, Object?>{
  'material': 'alvenaria',
  'superficie': 'massa corrida',
  'pintura': 'nova',
  'cor': 'branca',
  chaveComponentes: [
    {'nome': 'tomada', 'quantidade': 3, 'material': 'plástico', 'completude': 'completo', 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
    {'nome': 'interruptor', 'quantidade': 1, 'material': 'plástico', 'completude': 'completo', 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
    {'nome': 'ponto de TV', 'quantidade': 1, 'estado': 'em bom estado'},
  ],
};

const _porta = <String, Object?>{
  'material': 'madeira',
  'acabamento_base': 'pintura',
  'pintura': 'nova',
  'cor': 'branca',
  'macaneta': 'em bom estado',
  'batente': 'no mesmo padrão',
  chaveComponentes: [
    {'nome': 'fechadura', 'quantidade': 1, 'material': 'metal cromado', 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
    {'nome': 'chave', 'quantidade': 2, 'estado': 'em bom estado', 'funcionamento': 'funcionando'},
    {'nome': 'dobradiça', 'quantidade': 3, 'material': 'metal', 'estado': 'em bom estado'},
  ],
};

const _janela = <String, Object?>{
  'tipo': 'de correr',
  'material': 'alumínio',
  'acabamento_base': 'pintura',
  'pintura': 'nova',
  'cor': 'branca',
  'vidros': ['lisos', 'transparentes'],
  'vidros_estado': 'em bom estado',
  'trinco': 'funcionando',
  'movimento': 'correndo bem nos trilhos',
  chaveComponentes: [
    {'nome': 'tela mosquiteira', 'quantidade': 1, 'estado': 'em bom estado'},
  ],
};

const _piso = <String, Object?>{
  'tipo': 'laminado',
  'estado': 'em bom estado',
  'desenho': 'imitando madeira',
  'cor': 'amadeirada',
  chaveComponentes: [
    {'nome': 'rodapé', 'quantidade': 1, 'material': 'MDF', 'estado': 'em bom estado'},
    {'nome': 'soleira', 'quantidade': 1, 'material': 'granito', 'estado': 'em bom estado'},
  ],
};

const _dormCompleto = {'Teto': _teto, 'Paredes': _paredes, 'Porta': _porta, 'Janela': _janela, 'Piso': _piso};

/// Frase que o app monta sozinho pelos campos (mesmo caminho da tela do item).
String _frase(String nomeItem, Map<String, Object?> r) {
  final f = _fichas.comporFrase(_fichas.fichaPara(nomeItem), r);
  final base = f.isEmpty ? '' : const Redator().corrigir(f).texto;
  return juntarFraseEComponentes(base, componentesDe(r));
}

/// Fotos que deixam o item completo: os 4 cantos (ou 4 fotos) e uma de cada coisa que o texto cita.
List<String?> _fotosCompletas(Item i, String texto) => [
      for (var n = 1; n <= 4; n++) i.cantos ? marcacaoCanto(n) : null,
      ...citadosNoTexto(texto),
    ];

class _Amb {
  final String tipo;
  final Map<String, Map<String, Object?>> fichas;

  /// Item → marcações das fotos; valor nulo = fotos completas.
  final Map<String, List<String?>?> fotos;
  final Map<String, String> textos;
  final Map<String, List<String>> subitens;
  const _Amb(this.tipo, {this.fichas = const {}, this.fotos = const {}, this.textos = const {}, this.subitens = const {}});
}

class _Cena {
  final Servicos servicos;
  final Vistoria vistoria;
  final List<Ambiente> ambientes;
  final Map<String, Item> itens; // "Dormitório/Paredes"
  _Cena(this.servicos, this.vistoria, this.ambientes, this.itens);
  Item item(String chave) => itens[chave]!;
}

Uint8List? _png;

/// Foto de exemplo (parede e canto desenhados), sem nenhuma foto real de imóvel.
Future<Uint8List> _fotoExemplo() async {
  if (_png != null) return _png!;
  final r = ui.PictureRecorder();
  final c = Canvas(r);
  const w = 480.0, h = 360.0;
  c.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFEDEAE3));
  c.drawPath(Path()..moveTo(0, 0)..lineTo(w * 0.45, h * 0.18)..lineTo(w * 0.45, h * 0.78)..lineTo(0, h)..close(),
      Paint()..color = const Color(0xFFDCD8CF));
  c.drawPath(Path()..moveTo(0, h)..lineTo(w * 0.45, h * 0.78)..lineTo(w, h * 0.86)..lineTo(w, h)..close(),
      Paint()..color = const Color(0xFFB98B5E));
  c.drawRect(Rect.fromLTWH(w * 0.62, h * 0.25, w * 0.26, h * 0.32), Paint()..color = const Color(0xFFBFD7EA));
  c.drawRect(Rect.fromLTWH(w * 0.62, h * 0.25, w * 0.26, h * 0.32),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6);
  c.drawRect(Rect.fromLTWH(w * 0.52, h * 0.62, 18, 24), Paint()..color = Colors.white);
  final img = await r.endRecording().toImage(w.toInt(), h.toInt());
  final b = await img.toByteData(format: ui.ImageByteFormat.png);
  return _png = b!.buffer.asUint8List();
}

var _nFoto = 0;

Future<_Cena> _criar(
  WidgetTester tester, {
  required List<_Amb> ambientes,
  TipoVistoria tipo = TipoVistoria.entrada,
  String garantia = '',
  String? origemRemota,
  bool medidoresOk = true,
  Map<String, String> entradaTexto = const {},
  Future<void> Function(_Cena c)? depois,
}) async {
  late _Cena cena;
  await tester.runAsync(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _carregarFontes();
    final tmp = await Directory.systemTemp.createTemp('checklist_');
    addTearDown(() => tmp.delete(recursive: true));
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    addTearDown(banco.db.close);
    final cofre = CofreFotos(raiz: tmp, registro: banco);
    final servicos = Servicos(banco, cofre, _modelos, _fichas);
    var v = await banco.criarVistoria(
      endereco: _endereco,
      tipo: tipo,
      agendadaPara: DateTime(2026, 12, 3, 9),
      solicitante: 'Imobiliária Exemplo',
      vistoriador: 'Vistoriador Exemplo',
      garantia: garantia,
      origemRemota: origemRemota,
    );
    v = await banco.iniciar(v.id);
    final png = await _fotoExemplo();
    Future<void> foto(String ambiente, String item, String itemId, String? marcacao) => cofre.guardar(
          dados: png,
          miniatura: png,
          id: 'foto-exemplo-${_nFoto++}',
          vistoriaId: v.id,
          ambiente: ambiente,
          item: item,
          itemId: itemId,
          lente: 'principal',
          marcacao: marcacao,
          capturadaEm: DateTime(2026, 12, 3, 9, 30).add(Duration(minutes: _nFoto)),
        );
    if (medidoresOk) {
      for (final (n, t) in TipoMedidor.values.indexed) {
        final m = Medidor(vistoriaId: v.id, tipo: t, ligado: true, numero: 'EX-00${n + 1}', leitura: '0012${n + 3}');
        await banco.salvarMedidor(m);
        await foto('Medidores', rotuloMedidor(t), m.itemId, null);
        await foto('Medidores', rotuloMedidor(t), m.itemId, null);
      }
    }
    final ambs = <Ambiente>[];
    final mapa = <String, Item>{};
    for (final a in ambientes) {
      final amb = await banco.adicionarAmbiente(
          vistoriaId: v.id, tipo: a.tipo, itens: _modelos.itensIniciais(a.tipo, ModeloAmbiente.painel));
      ambs.add(amb);
      var itens = await banco.itens(amb.id);
      for (final e in a.subitens.entries) {
        final pai = itens.firstWhere((i) => i.nome == e.key);
        for (final n in e.value) {
          await banco.adicionarItem(amb.id, n, paiId: pai.id);
        }
      }
      itens = await banco.itens(amb.id);
      for (final i in itens) {
        final r = a.fichas[i.nome];
        var texto = a.textos[i.nome] ?? '';
        if (r != null) {
          if (texto.isEmpty && tipo == TipoVistoria.entrada) texto = _frase(i.nome, r);
          await banco.salvarItem(i.copyWith(ficha: respostasParaJson(r), descricao: texto));
        } else if (texto.isNotEmpty) {
          await banco.salvarItem(i.copyWith(descricao: texto));
        }
        if (entradaTexto[i.nome] case final t?) {
          await banco.db.update('item', {'entrada_texto': t}, where: 'id = ?', whereArgs: [i.id]);
        }
        if (a.fotos.containsKey(i.nome)) {
          final marcas = a.fotos[i.nome] ?? _fotosCompletas(i, texto);
          for (final m in marcas) {
            await foto(amb.titulo, i.nome, i.id, m);
          }
        }
      }
      for (final i in await banco.itens(amb.id)) {
        mapa['${amb.titulo}/${i.nome}'] = i;
      }
    }
    cena = _Cena(servicos, await banco.vistoria(v.id), ambs, mapa);
    if (depois != null) await depois(cena);
  });
  _celular(tester);
  return cena;
}

Widget _app(Widget home) => RepaintBoundary(
      key: _tela,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: temaRenova(), home: home),
    );

Future<void> _abrirVistoria(WidgetTester tester, _Cena c) async {
  await tester.pumpWidget(_app(VistoriaPage(servicos: c.servicos, vistoriaId: c.vistoria.id)));
  await _esperar(tester, 8);
}

Future<void> _abrirItem(WidgetTester tester, _Cena c, String chave, {int ambiente = 0}) async {
  await tester.pumpWidget(_app(AmbienteItemPage(
      servicos: c.servicos, vistoria: c.vistoria, ambiente: c.ambientes[ambiente], itemIdInicial: c.item(chave).id)));
  await _esperar(tester, 6);
}

Future<void> _abrirDetalhes(WidgetTester tester, {String aba = ''}) async {
  await _tocar(tester, find.text('Detalhes').evaluate().isNotEmpty ? find.text('Detalhes') : find.textContaining('Detalhes'));
  await _esperar(tester, 3);
  if (aba.isNotEmpty) {
    await _tocar(tester, find.descendant(of: find.byType(TabBar), matching: find.textContaining(aba)));
    await _esperar(tester, 3);
  }
}

/// Dormitório pela metade: Teto pronto, Paredes com texto e fotos faltando, Porta sem foto, Janela e Piso em branco.
const _dormMeio = _Amb('Dormitório', fichas: {
  'Teto': _teto,
  'Paredes': _paredes,
  'Porta': _porta,
}, fotos: {
  'Teto': null,
  'Paredes': ['Canto 1', 'Canto 2', 'Canto 3'],
});

void main() {
  // 1 ---------------------------------------------------------------------
  testWidgets('01 visão geral do checklist do ambiente', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      _dormMeio,
      const _Amb('Sala', fichas: {'Teto': _teto}, fotos: {'Teto': null}),
    ]);
    await _abrirVistoria(tester, c);
    await _print('01_visao_geral_do_ambiente');
  });

  // 2 ---------------------------------------------------------------------
  testWidgets('02 antes e depois do preenchimento automático', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [const _Amb('Dormitório')]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _abrirDetalhes(tester);
    await _print('02a_antes_sem_marcacao');
    for (final op in ['alvenaria', 'massa corrida', 'nova']) {
      await _tocar(tester, find.widgetWithText(ChoiceChip, op));
    }
    await _rolarAte(tester, _texto('MATERIAL'));
    await _esperar(tester, 3);
    await _print('02b_depois_com_marcacao_texto_automatico');
  });

  // 3 ---------------------------------------------------------------------
  testWidgets('03 adicionar item', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [_dormMeio]);
    await _abrirVistoria(tester, c);
    await _tocar(tester, find.text('Item'));
    final campo = find.byType(TextField);
    if (campo.evaluate().isNotEmpty) {
      await tester.enterText(campo.last, 'Armário embutido');
      await _esperar(tester, 2);
    }
    await _print('03_adicionar_item');
  });

  // 4 ---------------------------------------------------------------------
  testWidgets('04 adicionar subitem', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [_dormMeio]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _tocar(tester, find.text('Subitem'));
    var marcados = 0;
    for (final n in ['Guarda-roupa', 'Ar-condicionado']) {
      if (await _tocar(tester, find.widgetWithText(FilterChip, n))) marcados++;
    }
    if (marcados == 0) {
      await _tocar(tester, find.byType(FilterChip));
    }
    await _print('04a_adicionar_subitem');
    await _tocar(tester, find.textContaining('Adicionar'));
    await _esperar(tester, 6);
    await _print('04b_subitem_criado');
  });

  // 5 ---------------------------------------------------------------------
  for (final (n, nome) in [(1, 'Teto'), (2, 'Paredes'), (3, 'Porta'), (4, 'Janela'), (5, 'Piso')]) {
    testWidgets('05 componentes: $nome', skip: !_ligado, (tester) async {
      final c = await _criar(tester, ambientes: [const _Amb('Dormitório', fichas: _dormCompleto)]);
      await _abrirItem(tester, c, 'Dormitório/$nome');
      await _abrirDetalhes(tester, aba: 'Componentes');
      await _print('05${String.fromCharCode(96 + n)}_componentes_${nome.toLowerCase()}');
    });
  }

  testWidgets('05f componente aberto (tomada)', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [const _Amb('Dormitório', fichas: _dormCompleto)]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _abrirDetalhes(tester, aba: 'Componentes');
    await _tocar(tester, find.byIcon(Icons.edit_outlined));
    await _esperar(tester, 4);
    await _print('05f_componente_aberto_tomada');
    await _rolarAte(tester, find.text('Duplicar'));
    await _print('05g_componente_estado_e_duplicar');
  });

  // 6 ---------------------------------------------------------------------
  testWidgets('06a estado da pintura e do material (paredes)', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: {
        'Paredes': {'material': 'alvenaria', 'superficie': 'massa corrida', 'cor': 'branca'},
      }),
    ]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _abrirDetalhes(tester);
    await _rolarAte(tester, _texto('ESTADO DA PINTURA'));
    await _print('06a_estado_da_pintura_e_do_material');
  });

  testWidgets('06b estado de conservação (piso)', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: {
        'Piso': {'tipo': 'laminado', 'estado': 'em bom estado', 'desenho': 'imitando madeira', 'cor': 'amadeirada'},
      }),
    ]);
    await _abrirItem(tester, c, 'Dormitório/Piso');
    await _abrirDetalhes(tester);
    await _rolarAte(tester, _texto('ESTADO DE CONSERVAÇÃO'));
    await _print('06b_estado_de_conservacao');
  });

  // 7 ---------------------------------------------------------------------
  testWidgets('07 observação e texto final', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: {
        'Paredes': {
          ..._paredes,
          'observacao': 'parede da cabeceira com nicho de gesso embutido',
        },
      }),
    ]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _abrirDetalhes(tester);
    await _rolarAte(tester, _texto('OBSERVAÇÃO / LOCALIZAÇÃO'));
    await _print('07a_campo_observacoes');
    await tester.tapAt(const Offset(180, 40));
    await _esperar(tester, 5);
    await _print('07b_texto_final_do_item');
  });

  // 8 ---------------------------------------------------------------------
  testWidgets('08a fotos do item (grade e regras)', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: {'Paredes': _paredes}, fotos: {
        'Paredes': ['Canto 1', 'Canto 2', 'Canto 3', 'Interruptor'],
      }),
    ]);
    final i = c.item('Dormitório/Paredes');
    await tester.pumpWidget(_app(FotosItemPage(
      servicos: c.servicos,
      temProximo: true,
      alvo: AlvoFotos(
        vistoriaId: c.vistoria.id,
        ambienteNome: c.ambientes.first.titulo,
        itemId: i.id,
        itemNome: i.nome,
        texto: i.descricao,
        exigeCantos: i.cantos,
      ),
    )));
    await _esperar(tester, 8);
    await _print('08a_fotos_do_item_contador_e_regras');
  });

  testWidgets('08b fotos no item', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: {'Paredes': _paredes}, fotos: {
        'Paredes': ['Canto 1', 'Canto 2', 'Canto 3', 'Interruptor'],
      }),
    ]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _print('08b_fotos_no_item');
  });

  testWidgets('08c regra de fotos mínimas do ambiente', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [_dormMeio, const _Amb('Sala')]);
    await _abrirItem(tester, c, 'Dormitório/Piso');
    await tester.flingFrom(const Offset(320, 300), const Offset(-260, 0), 1500);
    await _esperar(tester, 10);
    await _print('08c_regra_de_fotos_minimas');
  });

  // 9 ---------------------------------------------------------------------
  const textoCorrigido = 'Alvenaria com massa corrida, com pintura nova na cor branca; três tomadas e um interruptor '
      'em bom estado, funcionando; um ponto de TV.';
  Future<_Cena> cenaIa(WidgetTester tester) => _criar(
        tester,
        ambientes: [
          const _Amb('Dormitório', fichas: {'Paredes': _paredes}, textos: {'Paredes': textoCorrigido}, fotos: {
            'Paredes': ['Canto 1', 'Canto 2', 'Canto 3', 'Canto 4', 'Interruptor'],
          }),
        ],
        depois: (c) async {
          final i = c.item('Dormitório/Paredes');
          await c.servicos.banco.salvarCopiloto(i.id, {
            'versao': 2,
            'revisao_entrada': {
              'em': '2026-12-03T12:00:00Z',
              'hash': 'exemplo',
              'texto': textoCorrigido,
              'fotos_ia': const <String>[],
              'avisos': ['Nas fotos aparecem 2 tomadas; o texto cita três.'],
              'propostas': const <Object>[],
            },
          });
          Preferencias.instancia
            ..gravarTexto('nova.antes.${i.id}',
                'alvenaria c/ massa corrida pintura nova cor branca 3 tomadas e 1 interruptor bom estado funcionando 1 ponto de tv')
            ..gravarTexto('nova.depois.${i.id}', textoCorrigido)
            ..gravarTexto('nova.duvidas.${i.id}', 'três tomadas⇒duas tomadas');
        },
      );

  testWidgets('09a avisos e revisão da Nova no item', skip: !_ligado, (tester) async {
    final c = await cenaIa(tester);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _esperar(tester, 4);
    await _print('09a_avisos_e_revisao_da_ia_no_item');
    await _tocar(tester, find.byIcon(Icons.info_outline_rounded));
    await _esperar(tester, 3);
    await _print('09b_lista_de_avisos_confira');
  });

  testWidgets('09c texto antes da correção da Nova', skip: !_ligado, (tester) async {
    final c = await cenaIa(tester);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _tocar(tester, find.text('Ver antes'));
    await _print('09c_texto_antes_da_correcao_da_ia');
  });

  testWidgets('09d alerta da garantia (pintura nova)', skip: !_ligado, (tester) async {
    final c = await _criar(tester, garantia: 'fianca', ambientes: [
      const _Amb('Dormitório', fichas: {
        'Paredes': {'material': 'alvenaria', 'superficie': 'massa corrida', 'pintura': 'nova', 'cor': 'branca'},
      }),
    ]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _abrirDetalhes(tester);
    await _tocar(tester, find.widgetWithText(ChoiceChip, 'em bom estado'));
    await _esperar(tester, 3);
    await _print('09d_alerta_garantia_pintura_nova');
  });

  testWidgets('09e menu da Nova', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [const _Amb('Dormitório', fichas: {'Paredes': _paredes})]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    final corrigir = find.text('Corrigir').evaluate().isNotEmpty ? find.text('Corrigir') : find.text('Nova');
    await _tocar(tester, corrigir, longo: true);
    await _esperar(tester, 3);
    await _print('09e_menu_da_ia');
  });

  // 10 --------------------------------------------------------------------
  testWidgets('10 ambiente completo', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: _dormCompleto, fotos: {
        'Teto': null,
        'Paredes': null,
        'Porta': null,
        'Janela': null,
        'Piso': null,
      }),
    ]);
    await _abrirVistoria(tester, c);
    await _print('10a_ambiente_completo');
    await _abrirItem(tester, c, 'Dormitório/Piso');
    await _rolarAte(tester, _texto('Ambiente: Dormitório'));
    await _print('10b_ambiente_completo_resumo_no_item');
  });

  // 11 --------------------------------------------------------------------
  const dormComSub = _Amb('Dormitório', fichas: _dormCompleto, subitens: {
    'Paredes': ['Guarda-roupa', 'Cortinas'],
  });

  Future<void> abrirMenu(WidgetTester tester) async {
    await _tocar(tester, find.byType(PopupMenuButton<String>));
    await _esperar(tester, 3);
  }

  testWidgets('11a menu do item', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await abrirMenu(tester);
    await _print('11a_menu_do_item');
  });

  testWidgets('11b renomear item', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await abrirMenu(tester);
    await _tocar(tester, find.text('Renomear item'));
    await _print('11b_renomear_item');
  });

  testWidgets('11c reordenar itens', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await abrirMenu(tester);
    await _tocar(tester, find.text('Reordenar itens do ambiente'));
    await _print('11c_reordenar_itens');
  });

  testWidgets('11d reordenar subitens', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    await _abrirItem(tester, c, 'Dormitório/Guarda-roupa');
    await abrirMenu(tester);
    await _tocar(tester, find.text('Reordenar subitens'));
    await _print('11d_reordenar_subitens');
  });

  testWidgets('11e excluir item', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await abrirMenu(tester);
    await _tocar(tester, find.text('Excluir item'));
    await _print('11e_excluir_item');
  });

  testWidgets('11f frases favoritas', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    Preferencias.instancia.gravarLista('favoritas.${_fichas.fichaPara('Paredes').id}', [
      'Alvenaria com massa corrida, com pintura nova na cor branca.',
      'Alvenaria com pintura em bom estado na cor branco gelo, com furos de bucha em pontos isolados.',
    ]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await abrirMenu(tester);
    await _tocar(tester, find.text('Frases favoritas'));
    await _print('11f_frases_favoritas');
  });

  testWidgets('11g texto em tela cheia', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _tocar(tester, find.byTooltip('Tela cheia'));
    await _esperar(tester, 4);
    await _print('11g_texto_em_tela_cheia');
  });

  testWidgets('11h copiar de outro ambiente', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [
      const _Amb('Dormitório', fichas: _dormCompleto),
      const _Amb('Dormitório'),
    ]);
    await _abrirItem(tester, c, 'Dormitório 2/Paredes', ambiente: 1);
    await _abrirDetalhes(tester);
    await _esperar(tester, 6);
    await _print('11h_copiar_de_outro_ambiente');
  });

  testWidgets('11i opções do item na lista', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [_dormMeio]);
    await _abrirVistoria(tester, c);
    await _tocar(tester, find.byTooltip('Opções do item'));
    await _print('11i_opcoes_do_item_na_lista');
  });

  testWidgets('11j opções do ambiente', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [_dormMeio, const _Amb('Sala')]);
    await _abrirVistoria(tester, c);
    await _tocar(tester, find.byTooltip('Opções do ambiente'));
    await _print('11j_opcoes_do_ambiente');
  });

  testWidgets('11k desfazer', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [dormComSub], depois: (c) async {
      final i = c.item('Dormitório/Cortinas');
      await Desfazer.excluirItem(c.servicos.banco, i.id, i.nome);
    });
    await _abrirVistoria(tester, c);
    await _tocar(tester, find.byIcon(Icons.undo_rounded));
    await _print('11k_desfazer');
  });

  testWidgets('11l replicar a entrada anterior', skip: !_ligado, (tester) async {
    final c = await _criar(
      tester,
      ambientes: const [],
      origemRemota: jsonEncode({
        'id': 'entrada-exemplo-0001',
        'tipo': 'entrada',
        'data': '2025-06-10T12:00:00Z',
        'vistoriador': 'Vistoriador Exemplo',
        'endereco': _endereco,
      }),
    );
    await _abrirVistoria(tester, c);
    await _print('11l_replicar_entrada_anterior');
  });

  testWidgets('11m adicionar ambiente', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [_dormMeio]);
    await _abrirVistoria(tester, c);
    await _tocar(tester, find.text('Ambiente'));
    await _tocar(tester, find.widgetWithText(ChoiceChip, 'Cozinha'));
    await _print('11m_adicionar_ambiente');
  });

  testWidgets('11n duplicar componente / mais uma peça', skip: !_ligado, (tester) async {
    final c = await _criar(tester, ambientes: [const _Amb('Dormitório', fichas: _dormCompleto)]);
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _abrirDetalhes(tester, aba: 'Componentes');
    await _tocar(tester, find.widgetWithText(FilterChip, 'tomada ×3'));
    await _esperar(tester, 3);
    await _print('11n_mais_uma_peca_igual');
  });

  testWidgets('11o saída: comparar com a entrada', skip: !_ligado, (tester) async {
    final c = await _criar(
      tester,
      tipo: TipoVistoria.saida,
      ambientes: [const _Amb('Dormitório', fichas: {'Paredes': _paredes})],
      entradaTexto: {
        'Paredes': 'Alvenaria com massa corrida, com pintura nova na cor branca; três tomadas e um interruptor em bom '
            'estado, funcionando; um ponto de TV.',
      },
    );
    await _abrirItem(tester, c, 'Dormitório/Paredes');
    await _print('11o_saida_comparar_com_a_entrada');
  });
}
