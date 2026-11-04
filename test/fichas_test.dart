import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/fichas.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());

  group('carregamento', () {
    test('fichas principais existem', () {
      for (final id in [
        'teto',
        'parede',
        'porta',
        'janela',
        'piso',
        'portao',
        'planejado',
        'pia_gabinete',
        'box',
        'vaso',
        'chuveiro',
        'piscina',
        'banheira',
        'eletrodomestico',
        'moveis',
        'ar_condicionado',
        'luminaria',
        'cortina_persiana',
        'churrasqueira',
        'tanque',
        'chaves',
        'generica',
      ]) {
        expect(fichas.fichas[id], isNotNull, reason: id);
      }
    });

    test('paletas: 10 Suvinil, 5 Coral, 5 Glasu, 5 Sherwin-Williams e genéricas', () {
      expect(fichas.paletas['Suvinil'], hasLength(10));
      expect(fichas.paletas['Coral'], hasLength(5));
      expect(fichas.paletas['Glasu'], hasLength(5));
      expect(fichas.paletas['Sherwin-Williams'], hasLength(5));
      expect(fichas.paletas['Genéricas']!.length, greaterThanOrEqualTo(14));
      expect(fichas.paletas['Suvinil']!.map((c) => c.nome), contains('Papel Picado'));
      for (final l in fichas.paletas.values) {
        for (final c in l) {
          expect(c.hex, matches(RegExp(r'^#[0-9A-F]{6}$')), reason: c.nome);
        }
      }
    });

    test('estrutura coerente: ordem, depende e omite_se apontam para campos reais', () {
      for (final f in fichas.fichas.values) {
        final ids = f.campos.map((c) => c.id).toSet();
        expect(ids.length, f.campos.length, reason: '${f.id}: id repetido');
        for (final id in f.ordem) {
          expect(ids, contains(id), reason: '${f.id}.ordem_frase: $id');
        }
        for (final c in f.campos) {
          for (final d in [...c.depende.keys, ...c.omiteSe]) {
            expect(ids, contains(d), reason: '${f.id}.${c.id} → $d');
          }
          if (c.tipo == TipoCampo.escolha || c.tipo == TipoCampo.multi || c.tipo == TipoCampo.contagem) {
            expect(c.opcoes, isNotEmpty, reason: '${f.id}.${c.id}');
          }
          expect(c.frase, contains('{v}'), reason: '${f.id}.${c.id}');
        }
        expect(f.dicas, isNotEmpty, reason: '${f.id}: sem dicas');
      }
    });

    test('estados usam só os termos oficiais', () {
      expect(fichas.estadosOficiais['pintura'], ['nova', 'em bom estado', 'velha', 'sem pintura']);
      expect(fichas.estadosOficiais['conservacao'], ['novo', 'em bom estado', 'com desgastes', 'danificado']);
      expect(fichas.estadosOficiais['funcionamento'], ['funcionando', 'não funciona', 'sem teste']);
      expect(fichas.sinonimos['usado'], 'em bom estado');
    });

    test('todo item e subitem do painel tem ficha própria', () {
      final painel = jsonDecode(File('assets/modelos_painel.json').readAsStringSync());
      final nomes = <String>{};
      void andar(Object? o) {
        if (o is Map) {
          o.forEach((k, v) {
            if (k == 'subitens' || k == 'subitens_opcionais' || k == 'subitens_opcionais_padrao') {
              nomes.addAll((v as List).cast<String>());
            } else if (k == 'itens' || k == 'itens_padrao') {
              nomes.addAll([for (final i in v as List) (i as Map)['nome'] as String]);
            } else {
              andar(v);
            }
          });
        }
      }

      andar(painel);
      // Quadro de energia, varal e casa de máquinas usam a ficha comum (material, pintura, estado): não são
      // medidor, móvel nem piscina (Tiago, 03/11/2026).
      const semFicha = {'Faxina geral', 'Fotos gerais', 'Caixa de correspondência', 'Caixa de inspeção', 'Quadro de energia', 'Varal', 'Casa de máquinas'};
      for (final n in nomes.difference(semFicha)) {
        expect(fichas.fichaPara(n).id, isNot('generica'), reason: n);
      }
    });
  });

  group('fichaPara', () {
    test('por nome exato e palavra-chave', () {
      expect(fichas.fichaPara('Teto').id, 'teto');
      expect(fichas.fichaPara('Paredes').id, 'parede');
      expect(fichas.fichaPara('Paredes externas').id, 'parede');
      expect(fichas.fichaPara('Portas').id, 'porta');
      expect(fichas.fichaPara('Porta 2').id, 'porta');
      expect(fichas.fichaPara('Portão').id, 'portao');
      expect(fichas.fichaPara('Portão da garagem').id, 'portao');
      expect(fichas.fichaPara('Janelas').id, 'janela');
      expect(fichas.fichaPara('PISO').id, 'piso');
      expect(fichas.fichaPara('Planejados').id, 'planejado');
      expect(fichas.fichaPara('Rack da sala').id, 'planejado');
      expect(fichas.fichaPara('Pia e gabinete').id, 'pia_gabinete');
      expect(fichas.fichaPara('Box').id, 'box');
      expect(fichas.fichaPara('Piscina').id, 'piscina');
      expect(fichas.fichaPara('Geladeira').id, 'eletrodomestico');
      expect(fichas.fichaPara('Ar-condicionado').id, 'ar_condicionado');
      expect(fichas.fichaPara('Coisa estranha').id, 'generica');
      expect(fichas.fichaPara('').id, 'generica');
    });
  });

  group('comporFrase', () {
    test('paredes com cor de marca e tipo de tinta', () {
      final f = fichas.fichaPara('Paredes');
      final frase = comporFrase(f, {
        'material': 'alvenaria',
        'pintura': 'nova',
        'cor': corEscolhida(marca: 'Suvinil', nome: 'Papel Picado', hex: '#E8E2D5'),
        'tinta': ['premium', 'látex', 'acrílica'],
        'acabamento': 'semibrilho',
      });
      expect(
        frase,
        'Alvenaria com pintura nova na cor papel picado da Suvinil, tinta látex acrílica premium, acabamento semibrilho.',
      );
    });

    test('paredes com componentes, estado e defeitos', () {
      final f = fichas.fichaPara('Paredes');
      final frase = comporFrase(f, {
        'material': 'massa corrida',
        'pintura': 'em bom estado',
        'cor': corEscolhida(marca: 'Genéricas', nome: 'branca'),
        'componentes': {'tomada': 5, 'interruptor': 1},
        'componentes_estado': 'em bom estado',
        'componentes_funcionam': 'funcionando',
        'defeitos': ['furos de bucha', 'manchas'],
      });
      expect(
        frase,
        'Massa corrida com pintura em bom estado na cor branca, com manchas e furos de bucha; cinco tomadas e um interruptor em bom estado, funcionando.',
      );
    });

    test('teto', () {
      final frase = comporFrase(fichas.fichas['teto']!, {
        'material': 'laje',
        'pintura': 'em bom estado',
        'cor': 'branca',
        'tinta': ['látex'],
        'componentes': {'ventilador de teto': 1, 'luminária': 2},
      });
      expect(
        frase,
        'Laje com pintura em bom estado na cor branca, tinta látex; duas luminárias e um ventilador de teto.',
      );
    });

    test('porta padrão com fechadura e chaves', () {
      final f = fichas.fichaPara('Porta');
      final r = {
        'abertura': 'padrão',
        'material': 'madeira',
        'estado_material': 'em bom estado',
        'pintura': 'nova',
        'acabamento': 'esmalte',
        'fechadura': 'em bom estado',
        'fechadura_funciona': 'sim',
        'chaves': 'com chaves',
        'qtd_chaves': 2,
        'chaves_funcionam': 'sim',
      };
      expect(
        comporFrase(f, r),
        'De madeira com pintura esmalte nova; fechadura em bom estado, funcionando, com duas chaves funcionando.',
      );
    });

    test('porta de correr nova (concordância) sem chaves', () {
      final f = fichas.fichaPara('Porta');
      expect(
        comporFrase(f, {
          'abertura': 'de correr',
          'material': 'vidro temperado',
          'estado_material': 'novo',
          'chaves': 'sem chaves',
          'qtd_chaves': 3,
          'fechadura': 'danificado',
          'fechadura_funciona': false,
        }),
        'De correr de vidro temperado nova; fechadura danificada, não funciona, sem chave.',
      );
    });

    test('"usado" vira termo oficial', () {
      final f = fichas.fichaPara('Porta');
      expect(comporFrase(f, {'material': 'madeira', 'estado_material': 'usado'}), 'De madeira em bom estado.');
      expect(
        fichas.comporFrase(f, {'material': 'aço', 'estado_material': 'desgastado'}),
        'De aço com desgastes.',
      );
    });

    test('janela', () {
      final f = fichas.fichaPara('Janelas');
      expect(
        comporFrase(f, {
          'tipo': 'de correr',
          'material': 'alumínio',
          'pintura': 'em bom estado',
          'acabamento': 'eletrostática',
          'cor': 'cinza',
          'vidros': ['foscos'],
          'vidros_estado': 'em bom estado',
          'trinco': 'funcionando',
        }),
        'De correr em alumínio com pintura eletrostática em bom estado na cor cinza, vidros foscos em bom estado, trinco funcionando.',
      );
      expect(
        comporFrase(f, {'tipo': 'padrão', 'material': 'madeira', 'estado_material': 'danificado'}),
        'Em madeira danificada.',
      );
    });

    test('piso laminado', () {
      final f = fichas.fichaPara('Piso');
      expect(
        comporFrase(f, {
          'tipo': 'laminado',
          'estado': 'novo',
          'desenho': 'imitando madeira',
          'cor': corEscolhida(marca: 'Genéricas', nome: 'amadeirada'),
        }),
        'Laminado imitando madeira na cor amadeirada, novo.',
      );
    });

    test('piso cerâmica concorda no feminino e leva rodapé', () {
      final f = fichas.fichaPara('Piso');
      expect(
        comporFrase(f, {
          'tipo': 'cerâmica',
          'superficie': 'polido',
          'estado': 'novo',
          'rodape': 'do mesmo piso',
          'rodape_estado': 'novo',
        }),
        'Cerâmica polida, nova; rodapé no mesmo padrão, novo.',
      );
    });

    test('cor digitada à mão', () {
      final f = fichas.fichaPara('Paredes');
      expect(
        comporFrase(f, {'pintura': 'velha', 'cor': corEscolhida(marca: 'Outra', nome: 'Verde Musgo')}),
        'Com pintura velha na cor verde musgo.',
      );
      expect(descreverCor({'marca': 'Coral', 'nome': 'Areia'}), 'Areia (Coral)');
      expect(descreverCor('azul'), 'azul');
    });

    test('planejado com estilo da madeira', () {
      final f = fichas.fichaPara('Guarda-roupa');
      expect(
        comporFrase(f, {
          'tipo': 'guarda-roupa',
          'construcao': 'planejado',
          'material': 'MDF',
          'padrao_madeira': 'freijó',
          'estado': 'em bom estado',
          'compartimentos': {'gaveta': 6, 'porta': 4},
          'portas_abertura': 'de correr',
          'puxadores': 'alumínio',
          'puxadores_estado': 'novo',
          'dobradicas': 'funcionando',
        }),
        'Guarda-roupa planejado de MDF padrão freijó, com portas de correr, em bom estado, com quatro portas e seis gavetas com puxadores de alumínio novos, dobradiças e corrediças funcionando.',
      );
      expect(
        comporFrase(f, {'tipo': 'estante', 'construcao': 'planejado', 'estado': 'novo'}),
        'Estante planejada nova.',
      );
    });

    test('pia e gabinete', () {
      final f = fichas.fichaPara('Pia e gabinete');
      expect(
        comporFrase(f, {
          'bancada': 'granito',
          'bancada_tom': 'preto São Gabriel',
          'bancada_estado': 'em bom estado',
          'cuba': 'inox',
          'cuba_estado': 'em bom estado',
          'torneira': 'com misturador monocomando',
          'torneira_acabamento': 'cromada',
          'torneira_funciona': 'sem teste',
          'gabinete': 'MDF',
          'gabinete_estado': 'com desgastes',
          'compartimentos': {'porta': 2, 'gaveta': 4},
          'puxadores': 'alumínio',
          'puxadores_estado': 'em bom estado',
        }),
        'Bancada de granito preto São Gabriel em bom estado, cuba de inox em bom estado, torneira com misturador monocomando cromada sem teste; gabinete em MDF com desgastes, duas portas e quatro gavetas com puxadores de alumínio em bom estado.',
      );
    });

    test('piscina', () {
      final f = fichas.fichaPara('Piscina');
      expect(
        comporFrase(f, {
          'tipo': 'vinil',
          'cor': 'azul',
          'borda': 'pedra São Tomé',
          'agua': 'limpa',
          'motor_filtro': 'funcionando',
          'extras': ['deck', 'cascata'],
          'estado': 'em bom estado',
        }),
        'De vinil na cor azul, em bom estado, borda de pedra São Tomé, água limpa, motor e filtro funcionando, com cascata e deck.',
      );
    });

    test('piscina como conjunto: casa de máquinas e aquecimento com estado próprio', () {
      final f = fichas.fichaPara('Piscina');
      final t = comporFrase(f, {
        'tipo': 'vinil',
        'agua': 'limpa',
        'casa_maquinas': 'em bom estado',
        'aquecimento': 'solar',
        'aquecimento_estado': 'em bom estado',
        'aquecimento_funciona': 'funcionando',
      });
      expect(t, contains('casa de máquinas em bom estado'));
      expect(t, contains('aquecimento solar em bom estado, funcionando'));
      expect(f.visivel(f.campo('aquecimento_estado')!, {'aquecimento': 'sem aquecimento'}), isFalse);
    });

    test('ar-condicionado: marca, modelo, BTUs, condições e funcionamento, nessa ordem', () {
      expect(
        comporFrase(fichas.fichaPara('Ar-condicionado'), {
          'tipo': 'split hi-wall',
          'marca': 'Midea',
          'modelo': 'Springer Xtreme',
          'btus': '12.000',
          'estado': 'em bom estado',
          'funcionamento': 'funcionando',
        }),
        'Split hi-wall Midea modelo Springer Xtreme de 12.000 BTUs em bom estado, funcionando.',
      );
    });

    test('geladeira: marca logo depois do aparelho; funcionamento segue o aparelho', () {
      final f = fichas.fichaPara('Eletrodomésticos');
      final campo = f.campo('funcionamento')!;
      final frio = f.opcoesPara(campo, 'Eletrodomésticos', aparelhoEscolhido: 'geladeira').map((o) => o.valor).toList();
      expect(frio, ['gelando', 'não funciona', 'não gela', 'sem teste']);
      final fogao = f.opcoesPara(campo, 'Eletrodomésticos', aparelhoEscolhido: 'fogão de quatro bocas').map((o) => o.valor).toList();
      expect(fogao, ['funcionando', 'não funciona', 'sem teste']);
    });

    test('ar-condicionado, iluminação e eletrodoméstico', () {
      expect(
        comporFrase(fichas.fichaPara('Ar-condicionado'), {
          'tipo': 'split hi-wall',
          'btus': '12.000',
          'estado': 'novo',
          'controle': true,
          'funcionamento': 'funcionando',
          'temperatura': 12,
        }),
        'Split hi-wall de 12.000 BTUs, novo, funcionando, gelando a 12 °C na saída de ar, com controle remoto.',
      );
      expect(
        comporFrase(fichas.fichaPara('Iluminação'), {
          'luminarias': {'plafon': 3},
          'lampadas': {'lâmpada de LED': 3},
          'queimadas': 1,
        }),
        'Três plafons com três lâmpadas de LED, uma lâmpada que não acende.',
      );
      expect(
        comporFrase(fichas.fichaPara('Geladeira'), {
          'aparelho': 'geladeira',
          'marca': 'Brastemp',
          'cor': 'inox',
          'estado': 'novo',
          'funcionamento': 'funcionando',
        }),
        'Geladeira Brastemp em inox, nova, funcionando.',
      );
    });

    test('respostas vazias ou só "padrão" não geram frase', () {
      expect(comporFrase(fichas.fichaPara('Porta'), {}), '');
      expect(comporFrase(fichas.fichaPara('Porta'), {'abertura': 'padrão'}), '');
      expect(comporFrase(fichas.generica, {'estado': 'novo'}), 'Novo.');
    });

    test('quantidade acima de dez fica em número', () {
      expect(quantificar(12, 'tomada'), '12 tomadas');
      expect(quantificar(2, 'interruptor'), 'dois interruptores');
      expect(quantificar(1, 'luminária'), 'uma luminária');
      expect(pluralizar('colchão'), 'colchões');
      expect(juntarLista(['a', 'b', 'c']), 'a, b e c');
    });
  });

  group('defeitos e JSON', () {
    test('defeitosDe sem ficha lê os campos de defeitos', () {
      expect(
        defeitosDe({
          'defeitos': ['manchas', 'furos de bucha'],
          'pintura': 'nova',
        }),
        ['manchas', 'furos de bucha'],
      );
      expect(defeitosDe({}), isEmpty);
    });

    test('defeitosDe com ficha inclui alertas de itens que não funcionam', () {
      final f = fichas.fichaPara('Porta');
      expect(
        defeitosDe({
          'defeitos': ['riscos'],
          'fechadura': 'danificado',
          'fechadura_funciona': 'não',
          'chaves': 'com chaves',
          'chaves_funcionam': 'sim',
        }, ficha: f),
        ['riscos', 'fechadura danificada', 'fechadura não funciona'],
      );
      expect(defeitosDe({'vazamento': 'com vazamento'}, ficha: fichas.fichaPara('Pia e gabinete')), [
        'vazamento na pia',
      ]);
    });

    test('respostas ida e volta em JSON', () {
      final r = <String, Object?>{
        'material': 'alvenaria',
        'cor': corEscolhida(marca: 'Suvinil', nome: 'Papel Picado'),
        'tinta': ['látex', 'acrílica'],
        'componentes': {'tomada': 2},
        'qtd_chaves': 2,
        'fechadura_funciona': 'sim',
        'vazio': '',
        'nulo': null,
      };
      final texto = respostasParaJson(r);
      final volta = respostasDeJson(texto);
      expect(volta.containsKey('vazio'), isFalse);
      expect(volta.containsKey('nulo'), isFalse);
      expect(volta['tinta'], ['látex', 'acrílica']);
      expect(comporFrase(fichas.fichaPara('Paredes'), volta), comporFrase(fichas.fichaPara('Paredes'), r));
      expect(respostasDeJson(''), isEmpty);
      expect(respostasDeJson('lixo{'), isEmpty);
    });
  });

  group('paletas por tipo de item', () {
    test('bege não existe em parede, teto, porta e janela (a mais parecida é areia)', () {
      const cores = [CorPaleta('bege', '#D9C7A7'), CorPaleta('areia', '#D8C6A2'), CorPaleta('branca', '#FFFFFF')];
      for (final f in ['parede', 'teto', 'porta', 'janela']) {
        expect(coresDaFicha(f, cores).map((c) => c.nome), ['areia', 'branca'], reason: f);
      }
      expect(coresDaFicha('piso', cores).map((c) => c.nome), contains('bege')); // piso bege existe
    });

    String? paleta(String id, [Map<String, Object?> r = const {}]) {
      final f = fichas.fichas[id]!;
      return f.paletaDe(f.campo('cor')!, r);
    }

    test('todo campo de cor tem paleta conhecida e regras que apontam para campos reais', () {
      final conhecidas = {paletaTinta, paletaNenhuma, ...fichas.paletasItem.keys};
      var total = 0;
      for (final f in fichas.fichas.values) {
        for (final c in f.campos.where((c) => c.tipo == TipoCampo.cor)) {
          total++;
          expect(conhecidas, contains(c.paleta), reason: f.id);
          for (final r in c.paletaSe) {
            expect(conhecidas, contains(r.paleta), reason: f.id);
            for (final e in r.se.entries) {
              final outro = f.campo(e.key);
              expect(outro, isNotNull, reason: '${f.id}.${e.key}');
              for (final v in e.value.where((v) => v != '*' && v != '!')) {
                expect(outro!.opcao(v), isNotNull, reason: '${f.id}.${e.key}=$v');
              }
            }
          }
        }
      }
      expect(total, 20); // + bancada, cor do revestimento da parede e brinquedos
    });

    test('paletas sem marca existem e têm hex', () {
      expect(fichas.paletasItem.keys, containsAll(['piso', 'loucas', 'metais', 'madeira', 'simples']));
      expect(fichas.paletasItem['piso']!.map((c) => c.nome), containsAll(['marmorizada', 'terracota', 'amadeirada']));
      expect(fichas.paletasItem['loucas']!.map((c) => c.nome), ['branca', 'bege', 'cinza', 'preta']);
      expect(fichas.paletasItem['metais']!.map((c) => c.nome), containsAll(['inox', 'cromada'])); // cromado existe em metal
      // na tinta (parede, teto, porta) não existe "cromo": é "cinza crômio" (Tiago, 30/10)
      expect(fichas.paletas['Genéricas']!.map((c) => c.nome), allOf(contains('cinza crômio'), isNot(contains('cromada'))));
      expect(fichas.paletasItem['madeira']!.map((c) => c.nome), containsAll(['amadeirada clara', 'laca colorida']));
      for (final l in fichas.paletasItem.values) {
        for (final c in l) {
          expect(c.hex, matches(RegExp(r'^#[0-9A-Fa-f]{6}$')), reason: c.nome);
        }
      }
    });

    test('paleta de cada item', () {
      expect(paleta('teto'), paletaTinta);
      expect(paleta('parede'), paletaTinta);
      expect(paleta('portao'), paletaTinta);
      expect(paleta('piso'), 'piso');
      expect(paleta('vaso'), 'loucas');
      expect(paleta('tanque'), 'loucas');
      expect(paleta('banheira'), 'loucas');
      expect(paleta('chuveiro'), 'metais');
      expect(paleta('eletrodomestico'), 'metais');
      expect(paleta('planejado'), 'madeira');
      expect(paleta('moveis'), 'madeira');
      expect(paleta('cortina_persiana'), 'simples');
      expect(paleta('piscina'), 'simples');
      expect(paleta('generica'), 'simples');
    });

    test('porta e janela só mostram marcas quando o acabamento é pintura', () {
      expect(paleta('porta'), 'simples');
      expect(paleta('porta', {'acabamento': 'esmalte'}), paletaTinta);
      expect(paleta('porta', {'material': 'madeira', 'acabamento': 'verniz'}), 'madeira');
      expect(paleta('porta', {'material': 'madeira', 'acabamento': 'natural'}), 'madeira');
      expect(paleta('porta', {'material': 'madeira'}), 'madeira');
      expect(paleta('porta', {'material': 'alumínio'}), 'metais');
      expect(paleta('janela', {'material': 'alumínio', 'acabamento': 'eletrostática'}), paletaTinta);
      expect(paleta('janela', {'material': 'alumínio', 'acabamento': 'anodizado'}), 'metais');
      expect(paleta('guarda_corpo', {'material': 'ferro', 'pintura': 'nova'}), paletaTinta);
      expect(paleta('guarda_corpo', {'material': 'madeira'}), 'madeira');
    });

    test('material que já define a cor esconde o campo e tira a cor da frase', () {
      final porta = fichas.fichas['porta']!;
      final cor = porta.campo('cor')!;
      final r = <String, Object?>{
        'material': 'vidro temperado',
        'cor': corEscolhida(marca: '', nome: 'branca'),
      };
      expect(porta.paletaDe(cor, r), isNull);
      expect(porta.visivel(cor, r), isFalse);
      expect(comporFrase(porta, r), isNot(contains('branca')));
      expect(paleta('janela', {'material': 'alumínio', 'acabamento': 'natural'}), isNull);
      expect(paleta('guarda_corpo', {'material': 'aço inox'}), isNull);
      expect(paleta('tanque', {'material': 'inox'}), isNull);
      expect(paleta('piso', {'tipo': 'grama sintética'}), isNull);
    });

    test('cor sem marca e "Não se aplica"', () {
      final vaso = fichas.fichas['vaso']!;
      expect(descreverCor(corEscolhida(marca: '', nome: 'branca', hex: '#FFFFFF')), 'branca');
      expect(descreverCor(corEscolhida(marca: '', nome: corNaoSeAplica)), '');
      expect(descreverCor('Não se aplica'), '');
      expect(comporFrase(vaso, {'cor': corEscolhida(marca: '', nome: corNaoSeAplica)}), isNot(contains('cor')));
    });

    test('arquivo antigo sem paleta continua com as marcas de tinta', () {
      final c = Campo.deJson({'id': 'cor', 'rotulo': 'Cor', 'tipo': 'cor'});
      expect(c.paleta, paletaTinta);
      expect(c.paletaSe, isEmpty);
    });
  });

  group('entrega 4: ambientes e fichas novas', () {
    test('fichas novas', () {
      expect(fichas.fichaPara("Caixa d'água").id, 'caixa_dagua');
      expect(fichas.fichaPara('Calhas e rufos').id, 'calhas');
      expect(fichas.fichaPara('Lareira').id, 'lareira');
      expect(fichas.fichaPara('Sauna').id, 'sauna');
      expect(fichas.fichaPara('Bancada').id, 'bancada');
      expect(fichas.fichaPara('Bidê').id, 'vaso');
      expect(fichas.fichaPara('Pia e gabinete').id, 'pia_gabinete');
    });

    test('parede com área revestida (exemplo do Tiago)', () {
      final p = fichas.fichaPara('Paredes');
      final f = fichas.comporFrase(p, {
        'material': 'alvenaria',
        'pintura': 'nova',
        'rev_onde': 'área de banho',
        'rev_material': 'cerâmica',
        'rev_padrao': 'padronizado',
        'rev_altura': 'até o teto',
        'rev_cor': 'cinza',
        'rev_desenho': 'com mescla marmorizada',
        'rev_estado': 'em bom estado',
        'rev_rejunte': 'em bom estado',
      });
      expect(f, contains('área de banho com cerâmica padronizada até o teto na cor cinza com mescla marmorizada'));
      expect(f, contains('com rejunte em bom estado'));
      // Concorda com o material: porcelanato padronizado.
      expect(
          fichas.comporFrase(p, {'material': 'alvenaria', 'rev_onde': 'sobre a pia', 'rev_material': 'porcelanato', 'rev_padrao': 'padronizado'}),
          contains('sobre a pia com porcelanato padronizado'));
      // Sem dizer onde, o bloco do revestimento não aparece.
      expect(p.visivel(p.campo('rev_material')!, {'material': 'alvenaria'}), isFalse);
    });

    test('chuveiro com voltagem e potência; medidor com tipo e unidade', () {
      final c = fichas.comporFrase(fichas.fichaPara('Chuveiro'),
          {'tipo': 'elétrico comum', 'marca': 'Lorenzetti', 'voltagem': '220 V', 'potencia': 5500, 'estado': 'em bom estado'});
      expect(c, contains('220 V'));
      expect(c, contains('5500 W'));
      final m = fichas.comporFrase(fichas.fichaPara('Hidrômetro'),
          {'tipo': 'hidrômetro (água)', 'numero': 'A123', 'leitura': '1234', 'unidade': 'm³'});
      expect(m, contains('nº A123'));
      expect(m, contains('última leitura 1234 m³'));
    });
  });
}
