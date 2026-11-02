import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/ia_remota.dart';

enum _Pintura { emBomEstado }

void main() {
  group('montarRequisicaoIa — descrever', () {
    test('monta campos, modo explícito e omite os vazios', () {
      final r = montarRequisicaoIa(
        tipoVistoria: 'entrada',
        ambiente: ' Sala ',
        item: 'Teto',
        material: 'alvenaria/laje',
        cor: '  ',
        fotosBase64: const ['QUJD'],
      );
      expect(r, {
        'modo': 'descrever',
        'tipoVistoria': 'entrada',
        'quantidade': 1,
        'fotos': ['QUJD'],
        'ambiente': 'Sala',
        'item': 'Teto',
        'material': 'alvenaria/laje',
      });
      expect(() => jsonEncode(r), returnsNormally);
    });

    test('normaliza tipo "Saída", quantidade mínima 1 e no máximo 8 fotos', () {
      final r = montarRequisicaoIa(
        tipoVistoria: 'Saída',
        ambiente: 'Banheiro',
        item: 'Chuveiro',
        quantidade: 0,
        estado: 'não funciona',
        textoAtual: 'não aquece',
        fotosBase64: const ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i'],
      );
      expect(r['modo'], 'descrever'); // com texto, mas pediu descrição
      expect(r['tipoVistoria'], 'saida');
      expect(r['quantidade'], 1);
      expect(r['fotos'], ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h']);
      expect(IaRemota.maxFotos, 8);
      expect(r['estado'], 'não funciona');
      expect(r['textoAtual'], 'não aquece');
    });
  });

  group('montarRequisicaoIa — campos novos', () {
    test('quatro tipos de vistoria (com acento/maiúscula); desconhecido vira entrada', () {
      String tipo(String t) => montarRequisicaoIa(tipoVistoria: t)['tipoVistoria'] as String;
      expect(tipo('entrada'), 'entrada');
      expect(tipo('Saída'), 'saida');
      expect(tipo('constatacao'), 'constatacao');
      expect(tipo('Constatação'), 'constatacao');
      expect(tipo('revistoria'), 'revistoria');
      expect(tipo('Re-vistoria'), 'revistoria');
      expect(tipo('outra'), 'entrada');
    });

    test('fichaId, camposEsperados (sem vazios/repetidos) e legendas alinhadas às fotos', () {
      final r = montarRequisicaoIa(
        modo: ModoIa.corrigir,
        textoAtual: 'x',
        fichaId: ' luminaria ',
        camposEsperados: const ['Luminárias', ' ', 'Lâmpadas', 'Luminárias'],
        fotosBase64: const ['a', 'b'],
        legendas: const ['canto 1', ''],
      );
      expect(r['fichaId'], 'luminaria');
      expect(r['camposEsperados'], ['Luminárias', 'Lâmpadas']);
      expect(r['legendas'], ['canto 1', '']);
    });

    test('sem campos novos: nada a mais no corpo (compatível com o servidor v3)', () {
      final r = montarRequisicaoIa(modo: ModoIa.corrigir, textoAtual: 'x', legendas: const ['', '']);
      expect(r.keys.toSet(), {'modo', 'tipoVistoria', 'quantidade', 'fotos', 'textoAtual'});
    });
  });

  group('montarRequisicaoIa — corrigir', () {
    test('manda modo, texto e ficha limpa; sem ambiente/item fica de fora', () {
      final r = montarRequisicaoIa(
        modo: ModoIa.corrigir,
        textoAtual: ' pintura usada na cor branco gelo, lugada ',
        ficha: {
          'material': 'alvenaria/laje',
          'pintura': _Pintura.emBomEstado,
          'cor': {'marca': 'Suvinil', 'nome': 'Branco Gelo', 'codigo': null},
          'tinta': '',
          'defeitos': <String>[],
          'componentes': [
            {'nome': 'tomada', 'quantidade': 2},
            null,
          ],
          'temTeste': false,
        },
      );
      expect(r, {
        'modo': 'corrigir',
        'tipoVistoria': 'entrada',
        'quantidade': 1,
        'fotos': <String>[],
        'textoAtual': 'pintura usada na cor branco gelo, lugada',
        'ficha': {
          'material': 'alvenaria/laje',
          'pintura': 'emBomEstado',
          'cor': {'marca': 'Suvinil', 'nome': 'Branco Gelo'},
          'componentes': [
            {'nome': 'tomada', 'quantidade': 2},
          ],
          'temTeste': false,
        },
      });
      expect(() => jsonEncode(r), returnsNormally);
    });

    test('ficha toda vazia não vai', () {
      final r = montarRequisicaoIa(modo: ModoIa.corrigir, textoAtual: 'x', ficha: {'a': '', 'b': null, 'c': {}});
      expect(r.containsKey('ficha'), isFalse);
    });
  });

  group('lerRespostaIa', () {
    test('lê resposta do modo corrigir com alterações e defeitos', () {
      final r = lerRespostaIa(jsonEncode({
        'modo': 'corrigir',
        'texto': ' Pintura em bom estado na cor Branco Gelo, com mancha próxima ao rodapé. ',
        'alteracoes': [
          {'de': 'pintura usada', 'para': 'pintura em bom estado', 'motivo': 'termo oficial'},
          {'de': 'igual', 'para': 'igual', 'motivo': 'ortografia'}, // sem troca: descartada
          'lixo',
        ],
        'citados': ['pintura', 'mancha'],
        'avisos': [],
        'defeitos': [
          {'descricao': 'mancha próxima ao rodapé', 'reparo': 'Fazer pintura'},
          {'descricao': '  ', 'reparo': 'Fazer reparo'}, // sem descrição: descartado
        ],
        'modelo': 'claude-opus-5-5',
      }));
      expect(r.texto, 'Pintura em bom estado na cor Branco Gelo, com mancha próxima ao rodapé.');
      expect(r.alteracoes, hasLength(1));
      expect(r.alteracoes.single.de, 'pintura usada');
      expect(r.alteracoes.single.para, 'pintura em bom estado');
      expect(r.alteracoes.single.motivo, 'termo oficial');
      expect(r.defeitos, hasLength(1));
      expect(r.defeitos.single.descricao, 'mancha próxima ao rodapé');
      expect(r.defeitos.single.reparo, 'Fazer pintura');
      expect(r.citados, ['pintura', 'mancha']);
    });

    test('lê resposta do modo descrever (texto, citados, avisos, defeitos)', () {
      final r = lerRespostaIa(jsonEncode({
        'texto': ' Laje com pintura em bom estado na cor branca. ',
        'alteracoes': [],
        'citados': ['pintura', '', 3, 'mancha'],
        'avisos': ['Cor do campo diverge da foto.'],
        'defeitos': [
          {'descricao': 'lâmpada não acende', 'reparo': 'Trocar a lâmpada'},
        ],
      }));
      expect(r.texto, 'Laje com pintura em bom estado na cor branca.');
      expect(r.alteracoes, isEmpty);
      expect(r.citados, ['pintura', 'mancha']);
      expect(r.avisos, ['Cor do campo diverge da foto.']);
      expect(r.defeitos.single.reparo, 'Trocar a lâmpada');
    });

    test('servidor antigo (sem campos novos): listas vazias', () {
      final r = lerRespostaIa('{"texto":"Sem divergências."}');
      expect(r.alteracoes, isEmpty);
      expect(r.citados, isEmpty);
      expect(r.avisos, isEmpty);
      expect(r.defeitos, isEmpty);
    });

    test('lança ErroIa para JSON inválido, não-objeto ou sem texto', () {
      expect(() => lerRespostaIa('<html>'), throwsA(isA<ErroIa>()));
      expect(() => lerRespostaIa('[]'), throwsA(isA<ErroIa>()));
      expect(() => lerRespostaIa('{"texto":"  "}'), throwsA(isA<ErroIa>()));
      expect(() => lerRespostaIa('{"erro":"x"}'), throwsA(isA<ErroIa>()));
    });
  });

  group('lerRespostaIa — tipo da alteração e contagem', () {
    test('tipo escrita/fato (padrão escrita), ehFato e textoComFatos', () {
      final r = lerRespostaIa(jsonEncode({
        'texto': 'Torneira cromada queimada, pingando.',
        'alteracoes': [
          {'de': 'cromada queimada pingando', 'para': 'cromada queimada, pingando', 'motivo': 'pontuação', 'tipo': 'escrita'},
          {'de': 'lampada', 'para': 'lâmpada', 'motivo': 'ortografia'}, // sem tipo: escrita
          {'de': 'queimada', 'para': 'quebrada', 'motivo': 'reconhecimento de voz', 'tipo': 'fato'},
          {'de': 'x', 'para': 'y', 'motivo': 'clareza', 'tipo': 'outro'}, // inválido: escrita
        ],
      }));
      expect(r.alteracoes.map((a) => a.tipo), ['escrita', 'escrita', 'fato', 'escrita']);
      expect(r.alteracoes.map((a) => a.ehFato), [false, false, true, false]);
      expect(r.propostasDeFato.single.para, 'quebrada');
      expect(r.alteracoesDeEscrita, hasLength(3));
      expect(r.textoComFatos(r.propostasDeFato), 'Torneira cromada quebrada, pingando.');
      expect(r.textoComFatos(const []), r.texto);
      // proposta cujo trecho não está no texto é ignorada; escrita nunca é reaplicada
      expect(r.textoComFatos([const Alteracao(de: 'inexistente', para: 'z', motivo: 'm', tipo: 'fato'), r.alteracoes.first]), r.texto);
    });

    test('Alteracao criada sem tipo é escrita', () {
      const a = Alteracao(de: '', para: 'x', motivo: 'termo oficial');
      expect(a.tipo, 'escrita');
      expect(a.ehFato, isFalse);
    });

    test('lê contagem e descarta linhas inválidas', () {
      final r = lerRespostaIa(jsonEncode({
        'texto': 'Três tomadas em bom estado e uma tomada danificada.',
        'contagem': [
          {'componente': 'tomada', 'quantidade': 3, 'material': '', 'estado': 'em bom estado', 'certeza': 'alta', 'observacao': ''},
          {'componente': 'tomada', 'quantidade': 1, 'estado': 'danificado', 'certeza': 'xyz'},
          {'componente': 'lâmpada', 'quantidade': '2', 'certeza': 'baixa', 'observacao': 'Lâmpada apagada na foto: testou?'},
          {'componente': '', 'quantidade': 1},
          {'componente': 'spot', 'quantidade': -1},
          {'componente': 'spot'},
          'lixo',
        ],
      }));
      expect(r.contagem, hasLength(3));
      expect(r.contagem[0].componente, 'tomada');
      expect(r.contagem[0].quantidade, 3);
      expect(r.contagem[0].estado, 'em bom estado');
      expect(r.contagem[0].certeza, 'alta');
      expect(r.contagem[1].certeza, 'media'); // inválida vira média
      expect(r.contagem[1].material, '');
      expect(r.contagem[2].quantidade, 2);
      expect(r.contagem[2].certezaBaixa, isTrue);
      expect(r.contagem[2].observacao, contains('testou'));
    });

    test('contagem traz tipo, marca e lâmpadas da peça', () {
      final r = lerRespostaIa(jsonEncode({
        'texto': 'x',
        'contagem': [
          {'componente': 'lustre', 'quantidade': 1, 'estado': 'em bom estado', 'certeza': 'alta', 'observacao': '',
            'tipo': 'pendente', 'marca': 'Philips', 'lampada': 'LED', 'lampadas_por_peca': 4, 'queimadas': '1'},
          {'componente': 'tomada', 'quantidade': 2},
        ],
      }));
      final l = r.contagem.first;
      expect([l.tipo, l.marca, l.lampada, l.lampadasPorPeca, l.queimadas], ['pendente', 'Philips', 'LED', 4, 1]);
      expect(r.contagem[1].lampadasPorPeca, 0);
      expect(r.contagem[1].tipo, '');
    });

    test('servidor antigo: contagem vazia', () {
      expect(lerRespostaIa('{"texto":"Sem divergências."}').contagem, isEmpty);
    });
  });

  group('redução das fotos', () {
    Uint8List jpeg(int largura, int altura) => Uint8List.fromList([
          0xFF, 0xD8, // SOI
          0xFF, 0xE1, 0x00, 0x06, 0x45, 0x78, 0x69, 0x66, // APP1 de 6 bytes
          0xFF, 0xC4, 0x00, 0x03, 0x00, // DHT (não é SOF)
          0xFF, 0xC0, 0x00, 0x11, 0x08, altura >> 8, altura & 0xFF, largura >> 8, largura & 0xFF, 0x03,
        ]);

    test('dimensoesJpeg lê o SOF depois de outros segmentos', () {
      expect(dimensoesJpeg(jpeg(4032, 3024)), (largura: 4032, altura: 3024));
      expect(dimensoesJpeg(jpeg(3000, 4000)), (largura: 3000, altura: 4000));
      expect(dimensoesJpeg(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isNull);
      expect(dimensoesJpeg(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDA, 0x00, 0x02])), isNull);
    });

    test('lado menor para o lado maior ficar com 1024 px', () {
      expect(ladoMenorParaLadoMaior((largura: 4032, altura: 3024), 1024), 768); // 4:3
      expect(ladoMenorParaLadoMaior((largura: 3024, altura: 4032), 1024), 768); // em pé
      expect(ladoMenorParaLadoMaior((largura: 4000, altura: 2250), 1024), 576); // 16:9
      expect(ladoMenorParaLadoMaior((largura: 800, altura: 600), 1024), 600); // já pequena
      expect(ladoMenorParaLadoMaior(null, 1024), 768);
    });
  });

  group('mensagemErroIa', () {
    test('usa a mensagem do servidor com o código', () {
      expect(mensagemErroIa(400, '{"erro":"Escreva o texto para a IA corrigir."}'),
          'Escreva o texto para a IA corrigir. (erro 400)');
      expect(mensagemErroIa(401, '{"msg":"Invalid JWT"}'), 'Invalid JWT (erro 401)');
    });

    test('sem mensagem: texto por código', () {
      expect(mensagemErroIa(404, ''), contains('erro 404'));
      expect(mensagemErroIa(504, '<html>'), startsWith('Tempo esgotado'));
      expect(mensagemErroIa(503, ''), contains('ocupado'));
      expect(mensagemErroIa(500, '{}'), 'Servidor da IA com problema (erro 500). Tente de novo.');
      expect(mensagemErroIa(418, ''), contains('erro 418'));
    });
  });

  group('comparar (copiloto da saída)', () {
    test('monta o pedido: modo, situação normalizada, no máximo 4 fotos por lado, legendas alinhadas', () {
      final r = montarRequisicaoComparacao(
        ambiente: ' Sala ',
        item: 'Paredes',
        textoEntrada: ' Alvenaria com pintura nova na cor branca. ',
        textoSaida: '',
        situacao: 'Alterado',
        fotosEntradaBase64: const ['a', 'b'],
        fotosSaidaBase64: const ['1', '2', '3', '4', '5'],
        legendasSaida: const ['detalhe: furo'],
      );
      expect(r, {
        'modo': 'comparar',
        'ambiente': 'Sala',
        'item': 'Paredes',
        'fotosEntrada': ['a', 'b'],
        'fotosSaida': ['1', '2', '3', '4'],
        'textoEntrada': 'Alvenaria com pintura nova na cor branca.',
        'situacao': 'alterado',
        'legendasSaida': ['detalhe: furo', '', '', ''],
      });
      expect(IaRemota.maxFotosComparar, 4);
      expect(() => jsonEncode(r), returnsNormally);
    });

    test('normalizarSituacaoIa', () {
      expect(normalizarSituacaoIa('igual'), 'igual');
      expect(normalizarSituacaoIa('Sem alteração'), 'igual');
      expect(normalizarSituacaoIa('com_alteracao'), 'alterado');
      expect(normalizarSituacaoIa('ALTERADO'), 'alterado');
      expect(normalizarSituacaoIa(''), '');
      expect(normalizarSituacaoIa('talvez'), '');
    });

    test('lê pendências, rótulos e valores inválidos', () {
      final r = lerRespostaComparacao(jsonEncode({
        'modo': 'comparar',
        'texto': ' Cerca decorativa danificada, fazer reparo. ',
        'pendencias': [
          {
            'descricao': 'cerca decorativa danificada',
            'reparo': 'Fazer reparo',
            'classificacao': 'dano',
            'certeza': 'alta',
            'artigo': 'Lei 8.245/91, art. 23, III e V',
            'regra': 'Dano do locatário: cobra independente do estado de entrada',
            'fotoSaida': 1,
          },
          {'descricao': 'cor da parede alterada', 'reparo': 'Fazer pintura', 'classificacao': 'alteracao', 'certeza': 'xyz', 'fotoSaida': -1},
          {'descricao': 'manchas na pintura velha', 'classificacao': 'desgaste'},
          {'descricao': 'algo', 'classificacao': 'outra'}, // vira dano
          {'descricao': '  ', 'classificacao': 'dano'}, // descartada
          'lixo',
        ],
        'avisos': ['Sem foto da entrada.', ''],
      }));
      expect(r.texto, 'Cerca decorativa danificada, fazer reparo.');
      expect(r.pendencias, hasLength(4));
      final p = r.pendencias.first;
      expect(p.classificacao, 'dano');
      expect(p.cobraLocatario, isTrue);
      expect(p.fotoSaida, 1);
      expect(p.rotuloClassificacao, 'Dano (cobrar do locatário)');
      expect(r.pendencias[1].verificar, isTrue);
      expect(r.pendencias[1].certeza, 'media');
      expect(r.pendencias[1].fotoSaida, -1);
      expect(r.pendencias[2].reparo, '');
      expect(r.pendencias[2].rotuloClassificacao, 'Desgaste natural (não cobra)');
      expect(r.pendencias[3].classificacao, 'dano');
      expect(r.avisos, ['Sem foto da entrada.']);
      expect(r.semDivergencias, isFalse);
    });

    test('nada mudou: texto vazio e sem pendências', () {
      final r = lerRespostaComparacao('{"texto":"","pendencias":[],"avisos":[]}');
      expect(r.texto, '');
      expect(r.semDivergencias, isTrue);
      expect(lerRespostaComparacao('{"texto":"","pendencias":[{"descricao":"x","classificacao":"desgaste"}]}').semDivergencias, isTrue);
    });

    test('rótulos de todas as classificações', () {
      for (final c in classificacoesIa) {
        expect(rotuloClassificacaoIa(c), isNot(c));
      }
      expect(rotuloClassificacaoIa('manutencao'), contains('locador'));
    });

    test('lança ErroIa para resposta fora do formato', () {
      expect(() => lerRespostaComparacao('<html>'), throwsA(isA<ErroIa>()));
      expect(() => lerRespostaComparacao('[]'), throwsA(isA<ErroIa>()));
      expect(() => lerRespostaComparacao('{"erro":"x"}'), throwsA(isA<ErroIa>()));
    });
  });
}
