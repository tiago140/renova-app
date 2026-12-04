import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/redator.dart';

void main() {
  setUp(() => TrocasAprendidas.usar(const [
        ('abrindo e fechando sem dificuldade', 'abrindo e fechando bem'),
        ('sem dificuldade', 'bem'),
        ('sanitário com', 'vaso sanitário com'),
        ('lâmpada led', 'lâmpada de LED'),
        ('porta de madeira', 'De madeira'),
        ('dejuntores', 'disjuntores'),
      ]));
  tearDown(() => TrocasAprendidas.usar(const []));

  test('frase mais longa ganha e a troca entra', () {
    final r = TrocasAprendidas.aplicar('Porta abrindo e fechando sem dificuldade.');
    expect(r.texto, 'Porta abrindo e fechando bem.');
    expect(r.alteracoes, isNotEmpty);
  });

  test('não repete quando o texto já está como o "para"', () {
    expect(TrocasAprendidas.aplicar('Vaso sanitário com caixa acoplada.').texto, 'Vaso sanitário com caixa acoplada.');
    expect(TrocasAprendidas.aplicar('Sanitário com caixa acoplada.').texto, 'Vaso sanitário com caixa acoplada.');
  });

  test('sigla mantém maiúscula e só troca palavra inteira', () {
    expect(TrocasAprendidas.aplicar('Plafon com lâmpada led.').texto, 'Plafon com lâmpada de LED.');
    expect(TrocasAprendidas.aplicar('Quadro com dejuntoresx.').texto, 'Quadro com dejuntoresx.');
    expect(TrocasAprendidas.aplicar('Quadro com dejuntores.').texto, 'Quadro com disjuntores.');
  });

  test('"para" com maiúscula só vale no início do texto', () {
    expect(TrocasAprendidas.aplicar('porta de madeira lisa').texto, 'De madeira lisa');
    expect(TrocasAprendidas.aplicar('Batente da porta de madeira').texto, 'Batente da porta de madeira');
  });

  test('corretor sem internet usa as trocas e o corretor comum', () {
    final r = const Redator().corrigirSemInternet('quadro com dejuntores');
    expect(r.texto.startsWith('Quadro com disjuntores'), isTrue);
  });
}
