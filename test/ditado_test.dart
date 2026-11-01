import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/ditado.dart';

void main() {
  group('juntarDitado', () {
    test('campo vazio: o ditado vira o texto, com maiúscula', () {
      final r = juntarDitado('', 0, const [], 'porta de madeira');
      expect(r.texto, 'Porta de madeira');
      expect(r.cursor, r.texto.length);
    });

    test('nunca apaga o texto que já existia: começa frase nova', () {
      final r = juntarDitado('Porta de madeira, em bom estado', 31, const [], 'com manchas');
      expect(r.texto, 'Porta de madeira, em bom estado. Com manchas');
    });

    test('texto que já termina em ponto: só um espaço', () {
      final r = juntarDitado('Porta de madeira, em bom estado.  ', 34, const [], 'com manchas');
      expect(r.texto, 'Porta de madeira, em bom estado. Com manchas');
    });

    test('texto terminando em vírgula continua a frase', () {
      final r = juntarDitado('Piso cerâmico,', 14, const [], 'Com riscos');
      expect(r.texto, 'Piso cerâmico, com riscos');
    });

    test('trechos de uma mesma fala entram em ordem, com vírgula, nenhum substitui o outro', () {
      final r = juntarDitado('Parede', 6, const ['com pintura látex', 'na cor branca'], 'com furos');
      expect(r.texto, 'Parede. Com pintura látex, na cor branca, com furos');
    });

    test('trecho que já veio pontuado pelo reconhecedor', () {
      final r = juntarDitado('', 0, const ['Porta de madeira.'], 'Com manchas');
      expect(r.texto, 'Porta de madeira. Com manchas');
    });

    test('siglas mantêm maiúsculas', () {
      final r = juntarDitado('Armário', 7, const ['com portas'], 'MDF branco');
      expect(r.texto, 'Armário. Com portas, MDF branco');
    });

    test('parcial vazio ou só espaços não muda nada', () {
      expect(juntarDitado('Texto', 5, const [], '  ').texto, 'Texto');
      expect(juntarDitado('Texto', 5, const ['', ' '], '').texto, 'Texto');
    });

    test('cursor no meio: insere ali e mantém o resto', () {
      const base = 'Porta de madeira, em bom estado.';
      final r = juntarDitado(base, 'Porta de madeira'.length, const [], 'com pintura branca');
      expect(r.texto, 'Porta de madeira com pintura branca, em bom estado.');
      expect(r.cursor, 'Porta de madeira com pintura branca'.length);
    });

    test('cursor no começo: ditado antes do texto, com espaço', () {
      final r = juntarDitado('em bom estado.', 0, const [], 'porta');
      expect(r.texto, 'Porta em bom estado.');
    });

    test('cursor fora do texto é ajustado', () {
      expect(juntarDitado('Abc', 99, const [], 'def').texto, 'Abc. Def');
      expect(juntarDitado('Abc', -3, const [], 'def').texto, 'Def Abc');
    });

    test('continuando: emenda só com espaço', () {
      final r = juntarDitado('Porta de madeira com', 20, const [], 'manchas', continuando: true);
      expect(r.texto, 'Porta de madeira com manchas');
    });
  });

  group('SessaoDitado', () {
    test('parciais atualizam só o trecho atual; o texto anterior fica', () {
      final s = SessaoDitado('Piso cerâmico, em bom estado.', 29);
      s.resultado(0, 'com');
      expect(s.texto, 'Piso cerâmico, em bom estado. Com');
      s.resultado(0, 'com riscos');
      expect(s.texto, 'Piso cerâmico, em bom estado. Com riscos');
    });

    test('o celular encerra o trecho e recomeça: o novo vem depois, sem apagar', () {
      final s = SessaoDitado('', 0);
      s.resultado(0, 'porta de madeira');
      s.resultado(1, 'com manchas');
      s.resultado(1, 'com manchas na parte de baixo');
      expect(s.texto, 'Porta de madeira, com manchas na parte de baixo');
      // Resultado final atrasado do trecho 0 só corrige o trecho 0.
      s.resultado(0, 'porta de madeira maciça');
      expect(s.texto, 'Porta de madeira maciça, com manchas na parte de baixo');
    });

    test('trecho vazio (silêncio) não deixa vírgula sobrando', () {
      final s = SessaoDitado('Teto', 4);
      s.resultado(0, 'com pintura');
      s.resultado(1, '');
      s.resultado(2, 'branca');
      expect(s.texto, 'Teto. Com pintura, branca');
    });

    test('digitar durante o ditado não se perde e o ditado continua depois', () {
      final s = SessaoDitado('Parede', 6);
      s.resultado(0, 'com pintura');
      expect(s.texto, 'Parede. Com pintura');
      // A pessoa digita no fim, enquanto o reconhecedor segue no mesmo trecho.
      const digitado = 'Parede. Com pintura látex';
      s.recomecar(digitado, digitado.length);
      expect(s.texto, digitado);
      s.resultado(0, 'com pintura na cor branca');
      expect(s.texto, 'Parede. Com pintura látex na cor branca');
      s.resultado(1, 'com furos');
      expect(s.texto, 'Parede. Com pintura látex na cor branca, com furos');
    });

    test('ditado no cursor (meio do texto)', () {
      final s = SessaoDitado('Porta de madeira, em bom estado.', 16);
      s.resultado(0, 'maciça');
      s.resultado(1, 'pintada');
      expect(s.texto, 'Porta de madeira maciça, pintada, em bom estado.');
      expect(s.cursor, 'Porta de madeira maciça, pintada'.length);
    });

    test('resultado vazio (pausa do reconhecedor) não apaga o que já foi falado', () {
      final s = SessaoDitado('Parede', 6);
      s.resultado(0, 'com pintura descascada');
      expect(s.texto, 'Parede. Com pintura descascada');
      s.resultado(0, '');
      s.resultado(0, '   ');
      expect(s.texto, 'Parede. Com pintura descascada');
      s.resultado(1, 'e mofo');
      expect(s.texto, 'Parede. Com pintura descascada, e mofo');
    });

    test('resultado final de um trecho que chega com o número do seguinte não apaga nada', () {
      final s = SessaoDitado('', 0);
      s.resultado(0, 'piso em');
      s.resultado(0, 'piso em bom estado');
      // pausa: o reconhecedor abre outro trecho e entrega o final do anterior com o número novo
      s.resultado(1, 'Piso em bom estado.');
      expect(s.texto, 'Piso em bom estado.');
      s.resultado(1, 'com');
      s.resultado(1, 'com manchas');
      expect(s.texto, 'Piso em bom estado. Com manchas');
    });

    test('outra fala no mesmo número de trecho guarda a anterior', () {
      final s = SessaoDitado('', 0);
      s.resultado(0, 'porta de madeira');
      s.resultado(0, 'pintura nova');
      expect(s.texto, contains('Porta de madeira'));
      expect(s.texto, contains('pintura nova'));
    });
  });
}
