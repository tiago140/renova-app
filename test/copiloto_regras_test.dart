import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/copiloto_regras.dart';
import 'package:renova_vistoria/dados/ia_remota.dart';
import 'package:renova_vistoria/dados/registro_copiloto.dart';

FotoSalva foto(String id, {String? marcacao, String midia = 'foto', String? grupoId, int minuto = 0}) => FotoSalva(
      id: id,
      vistoriaId: 'v',
      ambiente: 'Sala',
      item: 'Paredes',
      itemId: 'i1',
      caminho: '/tmp/$id.jpg',
      sha256: 'sha-$id',
      bytes: 1000,
      capturadaEm: DateTime.utc(2026, 10, 26, 10, minuto),
      lente: 'traseira',
      marcacao: marcacao,
      midia: midia,
      grupoId: grupoId,
    );

void main() {
  group('decidirCopiloto — texto primeiro', () {
    const entrada = 'Alvenaria com pintura em bom estado na cor branca; duas tomadas em bom estado, funcionando.';

    test('sem alteração e sem texto: só textos, nenhuma foto', () {
      final d = decidirCopiloto(nomeItem: 'Paredes', situacao: 'igual', textoEntrada: entrada, textoSaida: '');
      expect(d.precisaFotos, isFalse);
      expect(d.critico, isFalse);
      expect(d.motivo, 'sem_alteracao');
      expect(d.semAlteracao, isTrue);
    });

    test('sem alteração com "Sem divergências." ou o mesmo texto da entrada: não difere', () {
      expect(decidirCopiloto(nomeItem: 'Piso', situacao: 'igual', textoEntrada: entrada, textoSaida: 'Sem divergências.').precisaFotos, isFalse);
      expect(decidirCopiloto(nomeItem: 'Piso', situacao: 'igual', textoEntrada: entrada, textoSaida: ' $entrada ').precisaFotos, isFalse);
      expect(decidirCopiloto(nomeItem: 'Piso', situacao: 'aprovado', textoEntrada: entrada, textoSaida: '').semAlteracao, isTrue);
    });

    test('marcou com alteração / reprovado: fotos sempre', () {
      expect(decidirCopiloto(nomeItem: 'Paredes', situacao: 'alterado', textoEntrada: entrada, textoSaida: '').motivo, 'alteracao');
      expect(decidirCopiloto(nomeItem: 'Paredes', situacao: 'novo', textoEntrada: '', textoSaida: '').precisaFotos, isTrue);
      expect(decidirCopiloto(nomeItem: 'Porta', situacao: 'reprovado', textoEntrada: entrada, textoSaida: '').precisaFotos, isTrue);
    });

    test('reparo ou classificação preenchidos: fotos', () {
      expect(decidirCopiloto(nomeItem: 'Paredes', situacao: 'igual', textoEntrada: entrada, textoSaida: '', reparo: 'Fazer pintura').motivo, 'reparo');
      expect(decidirCopiloto(nomeItem: 'Paredes', situacao: 'igual', textoEntrada: entrada, textoSaida: '', classificacao: 'dano').precisaFotos, isTrue);
    });

    test('item crítico pelo nome ou pelo texto: fotos (e crítico = 4+4 a 1024 px)', () {
      final medidor = decidirCopiloto(nomeItem: 'Medidor de energia', situacao: 'igual', textoEntrada: 'Leitura 1234.', textoSaida: '');
      expect(medidor.precisaFotos, isTrue);
      expect(medidor.critico, isTrue);
      expect(medidor.motivo, 'critico');
      expect(decidirCopiloto(nomeItem: 'Chaves', situacao: 'igual', textoEntrada: 'Duas chaves.', textoSaida: '').critico, isTrue);
      expect(decidirCopiloto(nomeItem: 'Teto', situacao: 'igual', textoEntrada: 'Laje com mancha de infiltração.', textoSaida: '').critico, isTrue);
      expect(decidirCopiloto(nomeItem: 'Teto', situacao: 'igual', textoEntrada: 'Laje em bom estado.', textoSaida: 'Trinca acima da porta.').critico, isTrue);
      expect(decidirCopiloto(nomeItem: 'Paredes', situacao: 'igual', textoEntrada: 'Pintura em bom estado, com umidade.', textoSaida: '').critico, isTrue);
      // "Chaveiro"/"chave" na palavra composta não deve enganar: só o padrão de crítico.
      expect(decidirCopiloto(nomeItem: 'Teto', situacao: 'igual', textoEntrada: 'Laje em bom estado.', textoSaida: '').critico, isFalse);
    });

    test('texto da saída diferente da entrada: fotos', () {
      final d = decidirCopiloto(nomeItem: 'Paredes', situacao: 'igual', textoEntrada: entrada, textoSaida: 'Pintura com manchas, fazer pintura.');
      expect(d.precisaFotos, isTrue);
      expect(d.motivo, 'texto_diferente');
    });

    test('item ainda não marcado e sem texto: fotos (só elas dizem o que mudou)', () {
      final d = decidirCopiloto(nomeItem: 'Paredes', situacao: '', textoEntrada: entrada, textoSaida: '');
      expect(d.precisaFotos, isTrue);
      expect(d.motivo, 'nao_marcado');
    });

    test('textosDiferem ignora acento, caixa, pontuação e frases de "igual"', () {
      expect(textosDiferem('Pintura em bom estado.', 'pintura em BOM estado'), isFalse);
      expect(textosDiferem('Pintura em bom estado.', 'Sem alteração'), isFalse);
      expect(textosDiferem('Pintura em bom estado.', 'Devolvido conforme a entrada.'), isFalse);
      expect(textosDiferem('Pintura em bom estado.', 'Pintura com manchas.'), isTrue);
      expect(textosDiferem('', 'Pintura com manchas.'), isTrue);
    });
  });

  group('respostaSuspeita — escala para as fotos', () {
    test('nada encontrado ou só desgaste/certeza baixa: não escala', () {
      expect(respostaSuspeita(const RespostaComparacao()), isFalse);
      expect(respostaSuspeita(const RespostaComparacao(pendencias: [PendenciaIa(descricao: 'pintura desbotada', classificacao: 'desgaste', certeza: 'alta')])), isFalse);
      expect(respostaSuspeita(const RespostaComparacao(pendencias: [PendenciaIa(descricao: 'talvez um furo', classificacao: 'dano', certeza: 'baixa')])), isFalse);
    });

    test('dano/alteração com certeza alta ou média, ou texto sugerido: escala', () {
      expect(respostaSuspeita(const RespostaComparacao(pendencias: [PendenciaIa(descricao: 'furo novo', classificacao: 'dano', certeza: 'media')])), isTrue);
      expect(respostaSuspeita(const RespostaComparacao(pendencias: [PendenciaIa(descricao: 'cor diferente', classificacao: 'alteracao', certeza: 'alta')])), isTrue);
      expect(respostaSuspeita(const RespostaComparacao(texto: 'Furo na parede, fazer reparo.')), isTrue);
    });
  });

  group('seleção e tamanho das fotos', () {
    final fotos = [
      foto('a', marcacao: 'Canto 1', minuto: 1),
      foto('b', minuto: 2),
      foto('c', marcacao: 'Defeito: mancha', minuto: 3),
      foto('d', marcacao: 'Canto 2', minuto: 4),
      foto('v', midia: 'video', minuto: 5),
      foto('e', grupoId: 'a', minuto: 6), // repetida escondida (representante é "a")
      foto('f', marcacao: 'Detalhe: tomada', minuto: 7),
    ];

    test('item comum: 2 fotos a 768 px, defeito/detalhe primeiro', () {
      expect(maxFotosComparar(false), 2);
      expect(ladoFotoComparar(false), 768);
      final s = selecionarFotosComparar(fotos, critico: false);
      expect([for (final f in s) f.id], ['c', 'f']);
    });

    test('item crítico: 4 fotos a 1024 px; depois das marcadas vêm os cantos e as demais na ordem', () {
      expect(maxFotosComparar(true), 4);
      expect(ladoFotoComparar(true), 1024);
      final s = selecionarFotosComparar(fotos, critico: true);
      expect([for (final f in s) f.id], ['c', 'f', 'a', 'd']);
    });

    test('sem marcações: ordem de captura; vídeo e repetida escondida nunca vão', () {
      final s = selecionarFotosComparar([foto('x', minuto: 2), foto('v', midia: 'video'), foto('y', minuto: 1), foto('z', grupoId: 'x')], critico: true);
      expect([for (final f in s) f.id], ['x', 'y']);
    });

    test('constantes do descrever/corrigir e redução a 768 px', () {
      expect(IaRemota.maxFotosDescrever, 4);
      expect(IaRemota.maxFotosCorrigir, 3);
      expect(IaRemota.ladoEconomico, 768);
      expect(ladoMenorParaLadoMaior((largura: 4032, altura: 3024), 768), 576);
      expect(ladoMenorParaLadoMaior((largura: 1000, altura: 600), 768), 461);
    });
  });

  group('hash por item (Revisão da Nova sem pagar de novo)', () {
    final base = hashRevisaoItem(
      textoEntrada: 'Entrada.',
      textoSaida: '',
      situacao: 'igual',
      fotosSaida: ['s2', 's1'],
      fotosEntrada: ['e1'],
    );

    test('é um SHA-256 em hex, estável e indiferente à ordem das fotos e a espaços', () {
      expect(base, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(hashRevisaoItem(textoEntrada: ' Entrada. ', textoSaida: ' ', situacao: 'igual', fotosSaida: ['s1', 's2'], fotosEntrada: ['e1']), base);
    });

    test('muda quando muda o texto, a decisão, o reparo, uma foto ou o modo (com/sem fotos)', () {
      expect(hashRevisaoItem(textoEntrada: 'Entrada.', textoSaida: 'Furo.', situacao: 'igual', fotosSaida: ['s1', 's2'], fotosEntrada: ['e1']), isNot(base));
      expect(hashRevisaoItem(textoEntrada: 'Entrada.', textoSaida: '', situacao: 'alterado', fotosSaida: ['s1', 's2'], fotosEntrada: ['e1']), isNot(base));
      expect(hashRevisaoItem(textoEntrada: 'Entrada.', textoSaida: '', situacao: 'igual', reparo: 'Fazer pintura', fotosSaida: ['s1', 's2'], fotosEntrada: ['e1']), isNot(base));
      expect(hashRevisaoItem(textoEntrada: 'Entrada.', textoSaida: '', situacao: 'igual', fotosSaida: ['s1', 's3'], fotosEntrada: ['e1']), isNot(base));
      expect(hashRevisaoItem(textoEntrada: 'Entrada.', textoSaida: '', situacao: 'igual', fotosSaida: ['s1', 's2'], fotosEntrada: ['e1'], comFotos: false), isNot(base));
    });

    test('registro guardado só vale com o mesmo hash; pendências voltam do registro', () {
      const r = RespostaComparacao(pendencias: [PendenciaIa(descricao: 'furo novo', reparo: 'Fazer reparo', classificacao: 'dano', certeza: 'alta')]);
      final registro = {
        'revisao_final': registroCopiloto(
          resposta: r,
          resultado: 'revisao_final',
          textoSaida: '',
          situacao: 'igual',
          fotosSaida: const ['s1', 's2', 's9'],
          fotosEntrada: const ['e1'],
          fotosIa: const ['s1', 's2'],
          hash: base,
        ),
      };
      expect(revisaoReaproveitavel(registro, base), isTrue);
      expect(revisaoReaproveitavel(registro, 'outro'), isFalse);
      expect(revisaoReaproveitavel(null, base), isFalse);
      expect(revisaoReaproveitavel({'revisao_final': 'lixo'}, base), isFalse);
      final p = pendenciasDoRegistro(registro);
      expect(p, hasLength(1));
      expect(p.single.descricao, 'furo novo');
      expect(p.single.classificacao, 'dano');
      expect(p.single.certeza, 'alta');
    });

    test('registro v2 diz o que a IA olhou', () {
      final r = registroCopiloto(
        resposta: const RespostaComparacao(modelo: 'claude-haiku-5-5'),
        resultado: 'igual',
        textoSaida: '',
        situacao: 'igual',
        fotosSaida: const ['s1', 's2'],
        fotosEntrada: const [],
        fotosIa: const [],
        reaproveitado: 'texto',
      );
      expect(r['versao'], 2);
      expect(r['fotos_ia'], isEmpty);
      expect(r['reaproveitado'], 'texto');
      expect(r['modelo'], 'claude-haiku-5-5');
      // Sem fotosIa, assume que todas as fotos foram olhadas (compatível com o registro antigo).
      final antigo = registroCopiloto(resposta: const RespostaComparacao(), resultado: 'fechado', textoSaida: '', situacao: '', fotosSaida: const ['s1'], fotosEntrada: const []);
      expect(antigo['fotos_ia'], ['s1']);
      expect(antigo['reaproveitado'], '');
    });
  });

  group('corpo do comparar com chave', () {
    test('chave hex vai no pedido; chave inválida não vai', () {
      final hash = 'a' * 64;
      expect(montarRequisicaoComparacao(ambiente: 'Sala', item: 'Piso', textoEntrada: 'x', chave: hash)['chave'], hash);
      expect(montarRequisicaoComparacao(ambiente: 'Sala', item: 'Piso', textoEntrada: 'x', chave: 'não-hex').containsKey('chave'), isFalse);
      expect(montarRequisicaoComparacao(ambiente: 'Sala', item: 'Piso', textoEntrada: 'x').containsKey('chave'), isFalse);
    });

    test('resposta com modelo e reaproveitado', () {
      final r = lerRespostaComparacao('{"texto":"","pendencias":[],"avisos":[],"modelo":"claude-haiku-5-5","reaproveitado":true}');
      expect(r.modelo, 'claude-haiku-5-5');
      expect(r.reaproveitado, isTrue);
      expect(lerRespostaComparacao('{"texto":"","pendencias":[]}').reaproveitado, isFalse);
    });
  });
}
