// Um estado só por item (Tiago, 02/11/2026): com a pintura marcada, o estado do
// material some da tela e do texto; "sem pintura" traz o estado do material de volta.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/fichas.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  final teto = fichas.fichas['teto']!;
  final parede = fichas.fichas['parede']!;
  final porta = fichas.fichas['porta']!;

  group('um estado só', () {
    test('pintura marcada: o estado do material não aparece nem sai no texto', () {
      final r = {'material': 'laje', 'pintura': 'nova', 'cor': 'branca', 'estado': 'em bom estado'};
      expect(teto.visivel(teto.campo('estado')!, r), isFalse);
      expect(fichas.comporFrase(teto, r), 'Laje com pintura nova na cor branca.');
    });

    test('sem pintura: vale o estado do material, sem tinta nem acabamento', () {
      final r = {'material': 'concreto aparente', 'pintura': 'sem pintura', 'estado': 'com desgastes'};
      expect(teto.visivel(teto.campo('estado')!, r), isTrue);
      expect(teto.visivel(teto.campo('tinta')!, r), isFalse);
      expect(teto.visivel(teto.campo('acabamento')!, r), isFalse);
      expect(fichas.comporFrase(teto, r), 'Concreto aparente, sem pintura, com desgastes.');
      expect(
        fichas.comporFrase(teto, {'material': 'forro de PVC', 'pintura': 'sem pintura', 'cor': 'branca', 'estado': 'em bom estado'}),
        'Forro de PVC, sem pintura, na cor branca em bom estado.',
      );
    });

    test('sem resposta de pintura: o estado do material continua valendo', () {
      expect(fichas.comporFrase(teto, {'material': 'forro de PVC', 'estado': 'em bom estado'}), 'Forro de PVC em bom estado.');
    });

    test('porta: um estado só e acabamento que combina com a pintura', () {
      expect(
        fichas.comporFrase(porta, {'material': 'madeira', 'pintura': 'nova', 'acabamento': 'esmalte', 'estado_material': 'em bom estado'}),
        'De madeira com pintura esmalte nova.',
      );
      expect(
        fichas.comporFrase(porta, {'material': 'madeira', 'pintura': 'sem pintura', 'acabamento': 'verniz', 'estado_material': 'em bom estado'}),
        'De madeira, sem pintura, envernizada em bom estado.',
      );
      final ac = porta.campo('acabamento')!;
      final semPintura = porta.opcoesPara(ac, 'Porta', respostas: {'pintura': 'sem pintura'}).map((o) => o.valor);
      expect(semPintura, containsAll(['verniz', 'natural']));
      expect(semPintura, isNot(contains('esmalte')));
      final pintada = porta.opcoesPara(ac, 'Porta', respostas: {'pintura': 'nova'}).map((o) => o.valor);
      expect(pintada, contains('esmalte'));
      expect(pintada, isNot(contains('verniz')));
    });
  });

  group('lógica das fichas', () {
    test('"novo" sai da lista quando há defeito marcado', () {
      final est = parede.campo('estado')!;
      expect(parede.opcoesPara(est, 'Paredes').map((o) => o.valor), contains('novo'));
      expect(parede.opcoesPara(est, 'Paredes', respostas: {'defeitos': ['manchas']}).map((o) => o.valor), isNot(contains('novo')));
    });

    test('tipo de tinta e linha separados', () {
      expect(
        fichas.comporFrase(parede, {'material': 'alvenaria', 'pintura': 'nova', 'tinta': 'látex', 'linha': 'premium'}),
        'Alvenaria com pintura nova, tinta látex premium.',
      );
      expect(parede.campo('acabamento')!.opcoes.map((o) => o.valor), isNot(contains('grafiato')));
    });

    test('tijolinho aparente sem pintura não pede cor; pintado, pede', () {
      final cor = parede.campo('cor')!;
      expect(parede.visivel(cor, {'material': 'tijolinho aparente'}), isFalse);
      expect(parede.visivel(cor, {'material': 'tijolinho aparente', 'pintura': 'sem pintura'}), isFalse);
      expect(parede.visivel(cor, {'material': 'tijolinho aparente', 'pintura': 'nova'}), isTrue);
    });

    test('funcionamento não repete "danificado"', () {
      for (final f in fichas.fichas.values) {
        for (final c in f.campos) {
          final v = c.opcoes.map((o) => o.valor).toList();
          if (v.contains('sem teste') && v.contains('não funciona')) {
            expect(v, isNot(contains('danificado')), reason: '${f.id}.${c.id}');
          }
        }
      }
    });

    test('defeitos não repetem campos (ar, luminária, piso)', () {
      List<String> d(String f) => fichas.fichas[f]!.campo('defeitos')!.opcoes.map((o) => o.valor).toList();
      expect(d('ar_condicionado'), isNot(anyOf(contains('pingando'), contains('sem controle'), contains('não gela'))));
      expect(d('luminaria'), isNot(contains('lâmpada queimada')));
      expect(d('piso'), isNot(contains('rejunte escurecido')));
    });
  });
  group('defeito com quanto e onde', () {
    test('quanto tem e onde fica entram junto do defeito', () {
      expect(
        fichas.comporFrase(parede, {
          'material': 'alvenaria',
          'pintura': 'em bom estado',
          'cor': 'branca',
          'defeitos': ['manchas', 'furos de bucha'],
          'defeitos_quanto': 'alguns pontos',
          'defeitos_local': ['próximo à janela'],
        }),
        'Alvenaria com pintura em bom estado na cor branca, com manchas e furos de bucha em alguns pontos, próximo à janela.',
      );
      expect(
        fichas.comporFrase(parede, {'material': 'alvenaria', 'pintura': 'velha', 'defeitos': ['mofo'], 'defeitos_quanto': 'pontual'}),
        'Alvenaria com pintura velha, com mofo em pontos isolados.',
      );
    });

    test('sem defeito, os detalhes não aparecem nem saem', () {
      final r = {'material': 'alvenaria', 'pintura': 'nova', 'defeitos_local': ['nos cantos']};
      expect(parede.visivel(parede.campo('defeitos_local')!, r), isFalse);
      expect(fichas.comporFrase(parede, r), 'Alvenaria com pintura nova.');
    });

    test('quanto e onde não viram reparo', () {
      expect(defeitosDe({'defeitos': ['manchas'], 'defeitos_quanto': 'pontual', 'defeitos_local': ['nos cantos']}), ['manchas']);
    });
  });
}
