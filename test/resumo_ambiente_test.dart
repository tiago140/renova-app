import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/resumo_ambiente.dart';

Item _item({String descricao = '', String situacao = ''}) =>
    Item(id: 'i', ambienteId: 'a', nome: 'Paredes', ordem: 0, descricao: descricao, situacao: situacao);

void main() {
  test('trecho: uma linha, corta na palavra com reticências', () {
    expect(trechoDoTexto('  Alvenaria\n com   pintura  '), 'Alvenaria com pintura');
    final longo = trechoDoTexto('Alvenaria com pintura na cor branca, em bom estado de conservação, sem manchas');
    expect(longo.length, lessThanOrEqualTo(61));
    expect(longo, endsWith('…'));
    expect(longo, startsWith('Alvenaria com pintura na cor branca'));
  });

  test('entrada: texto ou "sem texto" pendente', () {
    expect(resumoDoItem(_item(), saida: false), (texto: 'sem texto', pendente: true));
    expect(resumoDoItem(_item(descricao: 'Gesso.'), saida: false), (texto: 'Gesso.', pendente: false));
    // Texto ainda não gravado (o que está na tela) vale mais que o do banco.
    expect(resumoDoItem(_item(), saida: false, texto: 'Digitando'), (texto: 'Digitando', pendente: false));
  });

  test('saída: sem alteração, com alteração e a verificar', () {
    expect(resumoDoItem(_item(situacao: 'igual'), saida: true).texto, 'Sem alteração');
    expect(resumoDoItem(_item(situacao: 'alterado', descricao: 'Com manchas.'), saida: true),
        (texto: 'Com alteração: Com manchas.', pendente: false));
    expect(resumoDoItem(_item(situacao: 'alterado'), saida: true).pendente, isTrue);
    expect(resumoDoItem(_item(), saida: true), (texto: 'a verificar', pendente: true));
  });
}
