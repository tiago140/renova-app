// Varredura de todo ambiente × item × campo (Tiago, 03/11/2026: "nessa altura não podemos ter esse tipo de erro").
// Garante que cada item mostra só os campos e as opções que fazem sentido para ele e para o ambiente.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());

  /// O que a tela mostra (mesma regra de FichaCampos): campo → opções (null = campo sem lista).
  Map<String, List<String>?> tela(String item, String ambiente) {
    final f = fichas.fichaPara(item);
    final r = comTipoPeloNome(f, item, const {});
    final ap = '${r['aparelho'] ?? ''}';
    final out = <String, List<String>?>{};
    for (final c in f.campos) {
      if (!f.mostrar(c, r) || !f.campoServe(c, item, aparelhoEscolhido: ap)) continue;
      if (c.tipo == TipoCampo.escolha || c.tipo == TipoCampo.multi) {
        final ops = f.opcoesPara(c, item, aparelhoEscolhido: ap, respostas: r, ambiente: ambiente).map((o) => o.valor).toList();
        if (c.opcoes.isNotEmpty && ops.isEmpty) continue;
        out[c.id] = ops;
      } else {
        out[c.id] = null;
      }
    }
    return out;
  }

  test('geladeira sem gás; fogão com gás; portas só no que gela', () {
    expect(tela('Geladeira', 'Cozinha').containsKey('gas'), isFalse);
    expect(tela('Geladeira', 'Cozinha').containsKey('portas'), isTrue);
    expect(tela('Fogão', 'Cozinha').containsKey('gas'), isTrue);
    expect(tela('Fogão', 'Cozinha').containsKey('portas'), isFalse);
    expect(tela('Micro-ondas', 'Cozinha').containsKey('gas'), isFalse);
    expect(tela('TV', 'Sala').containsKey('capacidade'), isFalse);
    expect(tela('Cooktop', 'Cozinha')['aparelho'], everyElement(startsWith('cooktop')));
    expect(tela('Ventilador de teto', 'Sala')['aparelho'], everyElement(startsWith('ventilador')));
  });

  test('armário aéreo não oferece guarda-roupa; tipo já vem do nome', () {
    final t = tela('Armário aéreo', 'Cozinha')['tipo']!;
    expect(t, contains('armário aéreo'));
    expect(t, isNot(contains('guarda-roupa')));
    expect(t, isNot(contains('cabeceira')));
    final f = fichas.fichaPara('Armário aéreo');
    expect(comTipoPeloNome(f, 'Armário aéreo', const {})['tipo'], 'armário aéreo');
    expect(tela('Ilha de closet', 'Closet')['tipo'], isNot(contains('paneleiro')));
  });

  test('área revestida só em área molhada e externa', () {
    expect(tela('Paredes', 'Dormitório').containsKey('rev_onde'), isFalse);
    expect(tela('Paredes', 'Sala').containsKey('rev_onde'), isFalse);
    expect(tela('Paredes', 'Quarto de serviço').containsKey('rev_onde'), isFalse);
    expect(tela('Paredes', 'Banheiro')['rev_onde'], contains('área do box'));
    expect(tela('Paredes', 'Cozinha')['rev_onde'], isNot(contains('área do box')));
  });

  test('piso, teto, tinta e porta conforme o ambiente', () {
    expect(tela('Piso', 'Dormitório')['tipo'], isNot(contains('piso intertravado')));
    expect(tela('Piso', 'Banheiro')['tipo'], isNot(contains('carpete')));
    expect(tela('Piso', 'Banheiro')['tipo'], isNot(contains('taco')));
    expect(tela('Piso externo', 'Quintal')['tipo'], isNot(contains('carpete')));
    expect(tela('Teto', 'Dormitório')['material'], isNot(contains('telha exposta')));
    expect(tela('Teto', 'Garagem')['material'], contains('telha exposta'));
    expect(tela('Paredes', 'Dormitório')['tinta'], isNot(contains('emborrachada')));
    expect(tela('Porta', 'Dormitório')['abertura'], isNot(contains('de enrolar')));
    expect(tela('Pia e gabinete', 'Banheiro')['bancada'], isNot(contains('inox')));
    expect(tela('Pia e gabinete', 'Cozinha')['bancada'], contains('inox'));
  });

  test('móveis: sofá não é planejado; aparador sem tecido', () {
    expect(tela('Sofá', 'Sala').containsKey('construcao'), isFalse);
    expect(tela('Colchão', 'Dormitório').containsKey('construcao'), isFalse);
    expect(tela('Aparador', 'Sala').containsKey('construcao'), isTrue);
    expect(tela('Aparador', 'Sala')['material'], isNot(contains('veludo')));
    expect(tela('Aparador', 'Sala').containsKey('higiene'), isFalse);
    expect(tela('Sofá', 'Sala')['material'], contains('tecido'));
  });

  test('persiana, extintor, aquecimento, vaso, medidor e tela: cada um com o seu', () {
    expect(tela('Persiana', 'Sala')['tipo'], everyElement(startsWith('persiana')));
    expect(tela('Cortina de vidro', 'Varanda')['material'], isNot(contains('tecido')));
    expect(tela('Extintor', 'Garagem')['tipo'], everyElement(startsWith('extintor')));
    expect(tela('Barra de apoio', 'Banheiro').containsKey('validade'), isFalse);
    expect(tela('Piso aquecido', 'Banheiro').containsKey('capacidade'), isFalse);
    expect(tela('Aquecimento solar', 'Lavanderia')['tipo'], isNot(contains('a gás de passagem')));
    expect(tela('Vaso sanitário', 'Banheiro')['tipo'], isNot(contains('bidê')));
    expect(tela('Hidrômetro', 'Fachada')['unidade'], ['m³']);
    expect(tela('Tela de proteção', 'Varanda')['material'], isNot(contains('vidro temperado')));
    expect(fichas.fichaPara('Quadro de energia').id, 'generica');
    expect(fichas.fichaPara('Motor e filtro').id, 'eletrodomestico');
    expect(tela('Árvore', 'Jardim').containsKey('grama'), isFalse);
  });

  test('nenhum campo de escolha aparece vazio em nenhum ambiente', () {
    final erros = <String>[];
    for (final a in modelos.tiposDeAmbiente) {
      final principais = modelos.itensIniciais(a, ModeloAmbiente.painel).map((i) => i.nome);
      for (final item in {...principais, ...modelos.subitensPara(a)}) {
        for (final e in tela(item, a).entries) {
          if (e.value != null && e.value!.isEmpty) erros.add('$a › $item › ${e.key}');
        }
      }
    }
    expect(erros, isEmpty, reason: erros.take(20).join('\n'));
  });
}
