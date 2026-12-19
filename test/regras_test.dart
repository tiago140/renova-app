import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/catalogo.dart';
import 'package:renova_vistoria/dominio/conferencia.dart';
import 'package:renova_vistoria/dominio/estabilizador.dart';
import 'package:renova_vistoria/dominio/fechamento.dart';
import 'package:renova_vistoria/dominio/geofence.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/orientacao.dart';
import 'package:renova_vistoria/dominio/repetidas.dart';
import 'package:renova_vistoria/dominio/redator.dart';

Item _item(String nome, {String material = '', String pintura = '', String cor = '', String estado = '',
        String descricao = '', int qtd = 1, bool cantos = false}) =>
    Item(id: nome, ambienteId: 'a', nome: nome, material: material, pintura: pintura, cor: cor, estado: estado,
        descricao: descricao, quantidade: qtd, ordem: 0, cantos: cantos);

void main() {
  group('Escrever com IA', () {
    const r = Redator();

    test('compõe no padrão Renova a partir dos campos', () {
      final t = r.escrever(_item('Teto', material: 'laje', pintura: 'em bom estado', cor: 'branca')).texto;
      expect(t, 'Laje com pintura em bom estado na cor branca.');
    });

    test('quantidade por extenso e concordância', () {
      final t = r.escrever(_item('Porta', material: 'de giro em madeira', estado: 'novo', qtd: 2)).texto;
      expect(t, 'Duas portas de giro em madeira, novas.');
    });

    test('junta campos com o texto ditado e corrige termos', () {
      final rev = r.escrever(_item('Paredes', pintura: 'em bom estado', cor: 'branca',
          descricao: '3 tomadas funcionando perfeitamente e pintura usada , fazer limpeza'));
      expect(rev.texto,
          'Com pintura em bom estado na cor branca, três tomadas funcionando e pintura em bom estado, fazer faxina.');
      expect(rev.alteracoes, isNotEmpty);
    });

    test('não mexe em medidas nem voltagem', () {
      expect(r.corrigir('tomada 220 V e janela de 1,5 metro').texto, 'Tomada 220 V e janela de 1,5 metro.');
    });

    test('avisa texto sem sentido e termos não oficiais', () {
      final a = r.corrigir('piso djdjdjd em estado regular').avisos;
      expect(a.any((x) => x.contains('djdjdjd')), isTrue);
      expect(a.any((x) => x.contains('regular')), isTrue);
    });
  });

  group('fotos × texto', () {
    test('texto cita tomadas e mancha: cobra as fotos', () {
      final c = conferir(texto: 'Parede com duas tomadas e uma mancha', marcacoes: [], exigeCantos: true);
      expect(c.faltamFotos, containsAll(['Tomada', 'Defeito: mancha']));
      expect(c.cantosFeitos, 0);
      expect(proximaMarcacao(c, []), 'Canto 1');
    });

    test('"sem manchas" não exige foto de mancha', () {
      expect(citadosNoTexto('pintura sem manchas'), isEmpty);
    });

    test('foto de defeito sem texto pede para descrever; extras são livres', () {
      final c = conferir(
          texto: 'Paredes com pintura em bom estado',
          marcacoes: ['Canto 1', 'Canto 2', 'Canto 3', 'Canto 4', 'Defeito: furo', null, null],
          exigeCantos: true);
      expect(c.cantosCompletos, isTrue);
      expect(c.faltaNoTexto, ['Defeito: furo']);
      expect(c.faltamFotos, isEmpty);
      expect(c.totalFotos, 7);
    });

    test('depois dos 4 cantos sugere o que o texto cita e depois foto livre', () {
      final m = ['Canto 1', 'Canto 2', 'Canto 3', 'Canto 4'];
      var c = conferir(texto: 'dois interruptores', marcacoes: m, exigeCantos: true);
      expect(proximaMarcacao(c, m), 'Interruptor');
      m.add('Interruptor');
      c = conferir(texto: 'dois interruptores', marcacoes: m, exigeCantos: true);
      expect(proximaMarcacao(c, m), isNull);
      expect(c.bate, isTrue);
    });
  });

  group('fechamento', () {
    const a = Ambiente(id: 'a', vistoriaId: 'v', nome: 'Sala', ordem: 0);

    test('sem texto e foto do texto faltando são importantes; cantos só avisam (nada trava)', () {
      final p = pendencias([a], {
        'a': [
          _item('Teto'),
          _item('Paredes', descricao: 'duas tomadas', cantos: true),
        ]
      }, {
        'Teto': ['x'],
        'Paredes': ['Canto 1'],
      });
      expect(p.where((x) => x.falta == Falta.texto).single.item!.nome, 'Teto');
      expect(p.where((x) => x.falta == Falta.fotoDoTexto).single.detalhe, 'Tomada');
      final cantos = p.where((x) => x.falta == Falta.cantos).single;
      expect(cantos.importante, isFalse);
    });

    test('importa só fotos novas desde a saída', () {
      final agora = DateTime(2026, 10, 25, 10);
      final fotos = [
        (id: 'velha', t: agora.subtract(const Duration(minutes: 5))),
        (id: 'b', t: agora.add(const Duration(seconds: 30))),
        (id: 'a', t: agora.add(const Duration(seconds: 10))),
        (id: 'ja', t: agora.add(const Duration(seconds: 20))),
      ];
      final sel = selecionarParaImportar(fotos, desde: agora, criadaEm: (f) => f.t, id: (f) => f.id, jaImportadas: {'ja'});
      expect(sel.map((f) => f.id), ['a', 'b']);
    });
  });

  group('trava por localização', () {
    final v = Vistoria(
        id: 'v', endereco: 'Rua Miranda Azevedo, 304', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026),
        latitude: -23.5015, longitude: -47.4526);

    test('dentro de 300 m libera, longe bloqueia', () {
      expect(verificarLocal(v, latitude: -23.5030, longitude: -47.4526).permitido, isTrue); // ~170 m
      final longe = verificarLocal(v, latitude: -23.5200, longitude: -47.4526); // ~2 km
      expect(longe.permitido, isFalse);
      expect(longe.mensagem, contains('km'));
    });

    test('exceção do gestor e imóvel sem coordenadas liberam', () {
      final exc = Vistoria(id: 'v', endereco: '', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026),
          latitude: 0, longitude: 0, excecaoLocal: true);
      expect(verificarLocal(exc, latitude: 10, longitude: 10).motivo, MotivoLocal.excecaoDoGestor);
      final sem = Vistoria(id: 'v', endereco: '', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026));
      expect(verificarLocal(sem, latitude: 10, longitude: 10).permitido, isTrue);
    });
  });

  group('estabilizador', () {
    test('só fica estável depois da janela inteira parada', () {
      final d = DetectorEstabilidade();
      final t0 = DateTime(2026);
      d.aceleracao(2, 0, 0, t0); // tremendo
      expect(d.estavel(t0), isFalse);
      for (var ms = 20; ms <= 400; ms += 20) {
        d.aceleracao(0.05, 0, 0, t0.add(Duration(milliseconds: ms)));
        d.giro(0.01, 0, 0, t0.add(Duration(milliseconds: ms)));
      }
      expect(d.estavel(t0.add(const Duration(milliseconds: 300))), isFalse, reason: 'tremor ainda na janela');
      expect(d.estavel(t0.add(const Duration(milliseconds: 400))), isTrue);
    });
  });

  group('modelo do painel', () {
    final m = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());

    test('cozinha e banheiro sugerem os subitens definidos (o vistoriador pendura no item)', () {
      expect(m.itensIniciais('Cozinha', ModeloAmbiente.painel).any((i) => i.subitem), isFalse);
      expect(m.subitensPara('Cozinha'), containsAll(['Pia e gabinete', 'Geladeira', 'Máquina de lavar', 'Fogão',
          'Cooktop', 'Micro-ondas', 'Mesa de jantar', 'Utensílios domésticos', 'Enxoval']));
      // Tiago, 02/11/2026: sem os genéricos (só Utensílios e Enxoval ficam agrupados).
      for (final a in m.tiposDeAmbiente) {
        for (final g in ['Eletrodomésticos', 'Móveis', 'Mesas e cadeiras', 'Iluminação', 'Iluminação externa', 'Acessórios', 'Planejados']) {
          expect(m.subitensPara(a), isNot(contains(g)), reason: '$a: $g');
        }
      }
      expect(m.subitensPara('Banheiro 2').take(4), ['Vaso sanitário', 'Pia e gabinete', 'Box', 'Chuveiro']);
    });

    test('Up to Down com fotos em X em Teto, Paredes e Piso', () {
      final sala = m.itensIniciais('Sala', ModeloAmbiente.painel).where((i) => !i.subitem).toList();
      expect(sala.map((i) => i.nome), ['Teto', 'Paredes', 'Porta', 'Janela', 'Piso']);
      expect(sala.where((i) => i.cantos).map((i) => i.nome), ['Teto', 'Paredes', 'Piso']);
    });

    test('áreas externas e subitens do Dormitório 2', () {
      expect(m.tiposDeAmbiente, containsAll(['Quintal', 'Garagem', 'Fachada', 'Piscina', 'Área gourmet']));
      expect(m.subitensPara('Dormitório 2'), containsAll(['Persiana', 'Cortinas', 'Ar-condicionado', 'Guarda-roupa', 'Cama', 'Criado-mudo', 'TV']));
      expect(m.itensIniciais('Sala', ModeloAmbiente.vazio), isEmpty);
    });

    test('subitem só aparece no item onde faz sentido', () {
      final noPiso = m.subitensPara('Sala', principal: 'Piso');
      final noTeto = m.subitensPara('Sala', principal: 'Teto');
      expect(noTeto, containsAll(['Ventilador de teto', 'Ar-condicionado']));
      expect(noTeto, isNot(contains('Sofá')));
      expect(noPiso, containsAll(['Sofá', 'Poltrona', 'Mesa de centro']));
      expect(noPiso, isNot(contains('Ventilador de teto')));
      expect(noPiso, isNot(contains('Cortinas')));
      expect(m.subitensPara('Sala', principal: 'Janela'), containsAll(['Persiana', 'Cortinas']));
      expect(m.subitensPara('Sala', principal: 'Porta'), contains('Sofá'));
    });

    test('cada ambiente só sugere o que combina com ele', () {
      expect(m.subitensPara('Banheiro'), containsAll(['Vaso sanitário', 'Box', 'Chuveiro']));
      expect(m.subitensPara('Banheiro'), isNot(contains('Fogão')));
      expect(m.subitensPara('Cozinha').take(3), ['Pia e gabinete', 'Fogão', 'Geladeira']);
      expect(m.subitensPara('Cozinha'), containsAll(['Cooktop', 'Coifa', 'Micro-ondas']));
      expect(m.subitensPara('Lavanderia'), containsAll(['Tanque', 'Máquina de lavar']));
      expect(m.subitensPara('Lavanderia'), isNot(contains('Vaso sanitário')));
      expect(m.subitensPara('Dormitório'), contains('Guarda-roupa'));
      expect(m.subitensPara('Lavabo'), isNot(contains('Box')));
    });

    test('entrega 4: banheiro com os seus subitens e checklist por item', () {
      final b = m.subitensPara('Banheiro');
      for (final fora in ['Painel de TV', 'Guarda-roupa', 'Cortinas', 'Mesas e cadeiras']) {
        expect(b, isNot(contains(fora)), reason: fora);
      }
      expect(m.subitensPara('Banheiro', principal: 'Piso').take(5),
          ['Vaso sanitário', 'Bidê', 'Banheira', 'Hidromassagem/ofurô', 'Box']);
      final paredes = m.subitensPara('Banheiro suíte', principal: 'Paredes');
      expect(paredes, containsAll(['Pia e gabinete', 'Espelheira', 'Chuveiro', 'Nicho']));
      expect(paredes, isNot(contains('Ventilador de parede')));
      expect(m.checklistPara('Banheiro', 'Paredes'), containsAll(['registro', 'ducha higiênica', 'porta-papel', 'porta-toalha']));
      expect(m.checklistPara('Banheiro', 'Piso'), containsAll(['ralo linear', 'soleira']));
      expect(m.checklistPara('Cozinha', 'Paredes'), contains('ponto de gás'));
      expect(m.checklistPara('Banheiro', 'Box'), isEmpty);
      // Porta e janela por ambiente: sem olho mágico no banheiro; com ele na entrada.
      expect(m.checklistPara('Banheiro', 'Porta'), isNot(contains('olho mágico')));
      expect(m.checklistPara('Banheiro', 'Porta'), containsAll(['fechadura', 'maçaneta', 'dobradiça']));
      expect(m.checklistPara('Sala', 'Porta'), contains('olho mágico'));
      expect(m.checklistPara('Dormitório', 'Porta'), isNot(contains('olho mágico')));
      expect(m.checklistPara('Quintal', 'Janela'), contains('grade'));
      expect(m.checklistPara('Banheiro', 'Paredes'), isNot(contains('ponto de TV')));
      expect(m.subitensPara('Lavabo', principal: 'Piso'), isNot(contains('Banheira')));
    });

    test('painel com formato antigo não apaga atalhos nem checklist do app', () {
      const antigo = '{"itens_padrao":[{"nome":"Teto"}],"subitens_opcionais_padrao":["Móveis"],'
          '"ambientes":{"Banheiro":{"subitens":["Vaso sanitário","Box"]}}}';
      final r = ModelosPainel.doPainel(antigo, m);
      expect(r.subitensPara('Banheiro').take(2), ['Vaso sanitário', 'Box']);
      expect(r.checklistPara('Banheiro', 'Paredes'), contains('ducha higiênica'));
      expect(r.subitensPara('Banheiro', principal: 'Piso').first, 'Vaso sanitário');
      expect(r.tiposDeAmbiente, contains('Cozinha'));
    });

    test('ambiente desconhecido usa a lista geral', () {
      expect(m.subitensPara('Ateliê'), containsAll(['Armário', 'Sofá', 'Geladeira']));
      expect(m.subitensPara('Piscina'), containsAll(['Casa de máquinas', 'Deck', 'Aquecimento']));
      expect(m.subitensPara('Telhado/Cobertura'), contains('Calhas e rufos'));
    });

    test('imóveis comerciais e galpões têm os seus ambientes', () {
      expect(m.tiposDeAmbiente,
          containsAll(['Sala comercial', 'Loja', 'Recepção', 'Sala de reunião', 'Estoque', 'Área de produção', 'Doca', 'Vestiário']));
      final loja = m.itensIniciais('Loja', ModeloAmbiente.painel).map((i) => i.nome);
      expect(loja, contains('Porta de enrolar'));
      expect(m.subitensPara('Sala comercial'), containsAll(['Mesa de escritório', 'Cadeira', 'Computador', 'Ar-condicionado', 'Extintor']));
      expect(m.subitensPara('Área de produção'), contains('Estante'));
    });

    test('todo ambiente oficial novo tem modelo no painel', () {
      for (final a in ambientesOficiais) {
        expect(m.tiposDeAmbiente.contains(tipoDoModelo(a)), isTrue, reason: a);
      }
    });

    test('numeração automática de ambientes', () {
      expect(nomeComNumeracao('Dormitório', ['Sala']), 'Dormitório');
      expect(nomeComNumeracao('Dormitório', ['Dormitório', 'Dormitório 2']), 'Dormitório 3');
    });
  });

  group('orientação da foto', () {
    test('em pé, deitado para cada lado e de cabeça para baixo', () {
      expect(rotacaoPorGravidade(0, 9.8), 0);
      expect(rotacaoPorGravidade(9.8, 0), 270); // topo do celular para a esquerda
      expect(rotacaoPorGravidade(-9.8, 0), 90);
      expect(rotacaoPorGravidade(0, -9.8), 180);
      expect(rotacaoPorGravidade(1, 1), isNull, reason: 'deitado na mesa: mantém a última');
    });

    test('histerese: não pula na diagonal', () {
      final o = Orientacao();
      o.atualizar(9.8, 0);
      expect(o.atualizar(4, 4), 270);
    });
  });

  group('fotos repetidas', () {
    Uint8List grade(int Function(int x, int y) f) =>
        Uint8List.fromList([for (var y = 0; y < 8; y++) for (var x = 0; x < 9; x++) f(x, y).clamp(0, 255)]);

    test('mesma cena com pequena variação de luz = repetida; cena diferente não', () {
      final a = dHash(grade((x, y) => x * 20 + y * 3));
      final b = dHash(grade((x, y) => x * 20 + y * 3 + 8));
      final c = dHash(grade((x, y) => 200 - x * 20 + (y.isEven ? 30 : 0)));
      expect(distancia(a, b), lessThanOrEqualTo(limiteRepetida));
      expect(distancia(a, c), greaterThan(limiteRepetida));
    });

    test('junta com a mais parecida e elege a mais nítida', () {
      final t = DateTime(2026, 10, 25, 10);
      final existentes = [
        AssinaturaFoto('f1', 0x0F0F0F0F0F0F0F0F, 50, t),
        AssinaturaFoto('f2', 0x7777777777777777, 80, t),
      ];
      final nova = AssinaturaFoto('f3', 0x0F0F0F0F0F0F0F0E, 120, t.add(const Duration(seconds: 1)));
      final par = repetidaDe(nova, existentes)!;
      expect(par.id, 'f1');
      expect(representante([par, nova]).id, 'f3');
      final longe = AssinaturaFoto('f4', 0x0F0F0F0F0F0F0F0F, 10, t.add(const Duration(hours: 1)));
      expect(repetidaDe(longe, existentes), isNull, reason: 'fora da janela de tempo');
      // Trava de 2 segundos: com 2 s ou mais entre as fotos, nunca é repetida.
      final dois = AssinaturaFoto('f5', 0x0F0F0F0F0F0F0F0F, 90, t.add(const Duration(seconds: 2)));
      expect(repetidaDe(dois, existentes), isNull, reason: '2 segundos entre uma foto e outra não é repetida');
    });

    test('teto de escondidas: no máximo metade das fotos do item; defeito nunca é agrupado', () {
      expect(maximoEscondidas(10), 5);
      expect(maximoEscondidas(30), 15);
      expect(maximoEscondidas(1), 0);
      expect(ehFotoDeDefeito('Defeito: mancha'), isTrue);
      expect(ehFotoDeDefeito(' defeito: trinca'), isTrue);
      expect(ehFotoDeDefeito('Canto 1'), isFalse);
      expect(ehFotoDeDefeito(null), isFalse);
    });

    test('nitidez: imagem com detalhes > imagem lisa', () {
      final lisa = Uint8List.fromList(List.filled(100, 128));
      final xadrez = Uint8List.fromList([for (var i = 0; i < 100; i++) ((i ~/ 10) + i).isEven ? 0 : 255]);
      expect(nitidez(xadrez, 10, 10), greaterThan(nitidez(lisa, 10, 10)));
    });
  });
}
