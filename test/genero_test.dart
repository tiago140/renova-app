// Concordância (Tiago, 02/11/2026: "dois chaves", "duas duchas higiênica", "Laje, novo").
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/correcao.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/genero.dart';
import 'package:renova_vistoria/dominio/reparos.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());

  test('gênero das palavras que a regra da última letra errava', () {
    for (final f in ['chave', 'chave tetra', 'haste', 'vedação', 'hélice', 'pá', 'chaminé', 'central', 'árvore', 'laje', 'parede', 'estante', 'base do box', 'luz', 'tomada', 'lava-louças', 'colher', 'corrente']) {
      expect(palavraFeminina(f), isTrue, reason: f);
    }
    for (final m in ['sofá', 'spa', 'porta-toalha', 'porta-papel', 'guarda-roupa', 'guarda-corpo', 'sifão', 'botão', 'chuveiro', 'registro']) {
      expect(palavraFeminina(m), isFalse, reason: m);
    }
  });

  test('plural com os adjetivos', () {
    expect(pluralNome('ducha higiênica'), 'duchas higiênicas');
    expect(pluralNome('controle remoto'), 'controles remotos');
    expect(pluralNome('lâmpada fluorescente compacta'), 'lâmpadas fluorescentes compactas');
    expect(pluralNome('chave tetra'), 'chaves tetra');
    expect(pluralNome('spot de embutir LED'), 'spots de embutir LED');
    expect(pluralNome('porta-papel'), 'porta-papéis');
    expect(pluralNome('porta-toalha tipo argola'), 'porta-toalhas tipo argola');
    expect(pluralNome('ralo linear'), 'ralos lineares');
    expect(pluralNome('skimmer'), 'skimmers');
    expect(pluralNome('plafon redondo'), 'plafons redondos');
    expect(pluralNome('ar-condicionado'), 'ares-condicionados');
    expect(pluralNome('caixa de som embutida'), 'caixas de som embutidas');
    expect(pluralNome('spot de embutir'), 'spots de embutir');
    expect(pluralNome('mecanismo retrátil'), 'mecanismos retráteis');
    expect(pluralNome('funil'), 'funis');
  });

  test('quantidade por extenso no gênero certo', () {
    expect(fraseComponentes(const [Componente(nome: 'chave', quantidade: 2, estado: 'em bom estado')]), 'duas chaves em bom estado');
    expect(fraseComponentes(const [Componente(nome: 'ducha higiênica', quantidade: 2, estado: 'novo')]), 'duas duchas higiênicas novas');
    expect(fraseComponentes(const [Componente(nome: 'porta-toalha', quantidade: 2, estado: 'novo')]), 'dois porta-toalhas novos');
  });

  test('estado concorda com o material (sem o "\$1")', () {
    final teto = fichas.fichaPara('Teto');
    final f = fichas.comporFrase(teto, {'material': 'laje', 'pintura': 'sem pintura', 'estado': 'danificado'});
    expect(f, isNot(contains(r'$1')));
    expect(f, contains('danificada'));
    final g = fichas.comporFrase(fichas.fichaPara('Paredes'), {'material': 'gesso', 'pintura': 'sem pintura', 'estado': 'novo'});
    expect(g, contains('novo'));
    expect(g, isNot(contains(r'$1')));
  });

  test('reparos próprios', () {
    expect(reparoParaTexto('resistência queimada', 'Chuveiro'), 'Trocar a resistência');
    expect(reparoParaTexto('manchas de calcário', 'Box'), 'Fazer faxina');
    expect(reparoParaTexto('ralo entupido', 'Piso'), 'Fazer desentupimento');
    expect(reparoParaTexto('rejunte faltando', 'Piso'), 'Fazer reparo no rejunte');
    expect(reparoParaTexto('cupim', 'Porta'), 'Fazer descupinização e reparo');
    expect(reparoParaTexto('torneira com ferrugem', 'Pia'), 'Fazer substituição');
    expect(reparoParaTexto('ferrugem', 'Portão'), 'Fazer reparo (tratar a ferrugem) e pintura');
    expect(reparoParaTexto('Lâmpada queimada', 'Teto'), 'Trocar a lâmpada');
  });

  test('correção: ortografia entra, fato vira dúvida', () {
    final t = aplicarSoEscrita('Lâmpada nova acende, pintura e bom estalo.', const [
      (de: 'e bom estalo', para: 'em bom estado', fato: false),
      (de: 'nova acende', para: 'não acende', fato: true),
    ]);
    expect(t, 'Lâmpada nova acende, pintura em bom estado.');
    expect(duvidasDeDitado(t).single.para, 'não acende');
    expect(duvidasDeTexto(duvidasParaTexto(duvidasDeDitado(t))).single.de, 'nova acende');
  });
}
