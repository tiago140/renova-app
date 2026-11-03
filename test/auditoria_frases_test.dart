// Auditoria das frases (só roda com AUDITORIA=1): escreve test/auditoria/*.txt com
// a frase de cada peça (1 e 2 unidades, estados), de cada ficha e o reparo de cada defeito,
// para conferir concordância (gênero e número) e reparos. Não muda nada no app.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/reparos.dart';

final _ligado = Platform.environment['AUDITORIA'] == '1';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());

  Set<String> nomesDePecas() {
    final s = <String>{};
    for (final f in fichas.fichas.values) {
      s.addAll(f.checklist);
      for (final c in f.campos) {
        if (c.tipo == TipoCampo.contagem) s.addAll(c.opcoes.map((o) => o.valor));
      }
    }
    return s;
  }

  test('peças: 1 e 2 unidades', skip: !_ligado, () {
    final b = StringBuffer();
    for (final n in nomesDePecas().toList()..sort()) {
      final p = perfilDaPeca(n);
      final tipo = p.tipos.isEmpty ? '' : p.tipos.first;
      for (final q in [1, 2]) {
        for (final e in ['novo', 'danificado']) {
          b.writeln('$n | q$q | $e | ${fraseComponentes([Componente(nome: n, quantidade: q, estado: e, completude: 'completo')])}');
        }
        if (tipo.isNotEmpty) {
          b.writeln('$n | q$q | tipo "$tipo" | ${fraseComponentes([Componente(nome: n, quantidade: q, tipo: tipo, estado: 'em bom estado')])}');
        }
        b.writeln('$n | q$q | exceção | ${fraseComponentes([Componente(nome: n, quantidade: q + 2, estado: 'em bom estado', excecoes: [ExcecaoComponente(quantidade: q, problema: 'quebrado')])])}');
      }
      final f = funcionamentosPara(n);
      b.writeln('$n | funcionamento: ${f.join(' / ')} | material: ${materiaisDaPeca(n).take(6).join(', ')}');
    }
    Directory('test/auditoria').createSync(recursive: true);
    File('test/auditoria/pecas.txt').writeAsStringSync(b.toString());
  });

  test('fichas: estados por material/tipo', skip: !_ligado, () {
    final b = StringBuffer();
    for (final f in fichas.fichas.values) {
      b.writeln('== ${f.id} (${f.nome})');
      // Campo que define o gênero: material / tipo / aparelho (os 4 primeiros valores).
      final base = [for (final id in ['material', 'tipo', 'aparelho', 'abertura']) ?f.campo(id)];
      final campoBase = base.isEmpty ? null : base.first;
      final valores = campoBase == null ? [''] : [for (final o in campoBase.opcoes.take(5)) o.valor];
      for (final v in valores) {
        for (final estado in ['novo', 'danificado']) {
          final r = <String, Object?>{
            if (campoBase != null && v.isNotEmpty) campoBase.id: v,
            if (f.campo('pintura') != null) 'pintura': 'sem pintura',
            for (final id in ['estado', 'estado_material']) if (f.campo(id) != null) id: estado,
          };
          b.writeln('  [$v · $estado] ${fichas.comporFrase(f, r)}');
        }
      }
      // Cada campo de escolha com a 1ª e a última opção (pega frase/concordância de cada um).
      for (final c in f.campos.where((c) => c.tipo == TipoCampo.escolha && c.opcoes.length > 1 && !c.legado)) {
        for (final o in [c.opcoes.first, c.opcoes.last]) {
          final r = <String, Object?>{if (campoBase != null && valores.first.isNotEmpty) campoBase.id: valores.first, c.id: o.valor};
          b.writeln('  ${c.id}=${o.valor}: ${fichas.comporFrase(f, r)}');
        }
      }
    }
    Directory('test/auditoria').createSync(recursive: true);
    File('test/auditoria/fichas.txt').writeAsStringSync(b.toString());
  });

  test('defeitos → reparo', skip: !_ligado, () {
    final b = StringBuffer();
    for (final f in fichas.fichas.values) {
      for (final c in f.campos.where((c) => c.defeito)) {
        for (final o in c.opcoes) {
          b.writeln('${f.id} | ${o.valor} | ${reparoParaTexto(o.valor, f.nome)}');
        }
      }
    }
    for (final n in nomesDePecas()) {
      for (final p in problemasComuns(n)) {
        b.writeln('peça $n | $p | ${reparoParaTexto('$n $p', n)}');
      }
    }
    Directory('test/auditoria').createSync(recursive: true);
    File('test/auditoria/reparos.txt').writeAsStringSync(b.toString());
  });

  test('ambientes: subitens e checklist por item', skip: !_ligado, () {
    final m = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());
    final b = StringBuffer();
    for (final a in m.tiposDeAmbiente) {
      b.writeln('== $a');
      b.writeln('  subitens: ${m.subitensPara(a).join(', ')}');
      for (final p in ['Teto', 'Paredes', 'Piso']) {
        b.writeln('  $p › atalhos: ${m.subitensPara(a, principal: p).take(10).join(', ')}');
        b.writeln('  $p › checklist: ${m.checklistPara(a, p).join(', ')}');
      }
      for (final s in m.subitensPara(a)) {
        final f = fichas.fichaPara(s);
        if (f.id == 'generica') b.writeln('  !! subitem sem ficha: $s');
      }
    }
    Directory('test/auditoria').createSync(recursive: true);
    File('test/auditoria/ambientes.txt').writeAsStringSync(b.toString());
  });
}
