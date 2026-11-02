import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/coerencia.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fechamento.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  Item item(String nome, Map<String, Object?> r) =>
      Item(id: 'i', ambienteId: 'a', nome: nome, ordem: 0, ficha: respostasParaJson(r), descricao: 'x');

  test('item coerente não avisa nada', () {
    expect(coerenciaDoItem(item('Teto', {'material': 'laje', 'pintura': 'nova'}), fichas), isEmpty);
    expect(coerenciaDoItem(item('Teto', const {}), fichas), isEmpty);
  });

  test('sem estado', () {
    expect(coerenciaDoItem(item('Paredes', {'material': 'alvenaria', 'cor': 'branca'}), fichas),
        ['sem estado (da pintura ou do material)']);
  });

  test('"novo" com defeito', () {
    expect(coerenciaDoItem(item('Piso', {'tipo': 'cerâmica', 'estado': 'novo', 'defeitos': ['riscos']}), fichas),
        contains('marcado como novo, mas tem defeito'));
  });

  test('estado marcado duas vezes (dado antigo)', () {
    expect(
      coerenciaDoItem(item('Teto', {'material': 'laje', 'pintura': 'nova', 'estado': 'em bom estado'}), fichas),
      contains('estado marcado duas vezes (pintura e material): vale o da pintura'),
    );
  });

  test('ponto de luz sem lâmpada informada', () {
    final r = comComponentes({'material': 'laje', 'pintura': 'nova'}, [
      const Componente(nome: 'plafon', estado: 'em bom estado'),
      const Componente(nome: 'spot de embutir', estado: 'em bom estado', lampada: 'LED'),
    ]);
    expect(coerenciaDoItem(item('Teto', r), fichas), ['plafon: falta dizer a lâmpada (ou "sem lâmpada")']);
  });

  test('entra na lista de pendências ao concluir (como aviso, não trava)', () {
    const a = Ambiente(id: 'a', vistoriaId: 'v', nome: 'Sala', ordem: 0);
    final i = item('Paredes', {'material': 'alvenaria'});
    final p = pendencias([a], {'a': [i]}, {'i': ['Canto 1']}, fichas: fichas).where((p) => p.falta == Falta.coerencia);
    expect(p.single.detalhe, 'sem estado (da pintura ou do material)');
    expect(p.single.importante, isFalse);
  });

  group('regras do Tiago (02/11): novo sem defeito e garantia', () {
    test('pintura nova com defeito vira "em bom estado" com aviso', () {
      final r = semNovoComDefeito({'pintura': 'nova', 'defeitos': ['manchas']});
      expect(r.respostas['pintura'], 'em bom estado');
      expect(r.aviso, contains('Novo não tem defeito'));
    });

    test('defeito achado pela Nova também tira o "novo"', () {
      final r = semNovoComDefeito({'pintura': 'nova'}, temDefeito: true);
      expect(r.respostas['pintura'], 'em bom estado');
      expect(semNovoComDefeito({'pintura': 'nova'}).respostas['pintura'], 'nova');
    });

    test('estado novo com defeito vira "em bom estado"; sem defeito fica como está', () {
      expect(semNovoComDefeito({'estado': 'novo', 'defeitos': ['riscos']}).respostas['estado'], 'em bom estado');
      final sem = semNovoComDefeito({'estado': 'novo'});
      expect(sem.respostas['estado'], 'novo');
      expect(sem.aviso, isEmpty);
    });

    test('garantias que pedem pintura nova', () {
      for (final g in ['fianca', 'titulo', 'credaluga', 'garantidora', 'Credaluga']) {
        expect(garantiaPedePinturaNova(g), isTrue, reason: g);
      }
      expect(garantiaPedePinturaNova('caucao'), isFalse);
      expect(garantiaPedePinturaNova(''), isFalse);
      expect(nomeDaGarantia('fianca'), 'Seguro fiança');
      expect(fichasDaPinturaNova, {'teto', 'parede', 'porta', 'janela'});
    });

    test('ficha esconde "nova" quando há defeito marcado', () {
      final teto = fichas.fichaPara('Teto');
      final pintura = teto.campo('pintura')!;
      final com = teto.opcoesPara(pintura, 'Teto', respostas: {'defeitos': ['manchas']}).map((o) => o.valor);
      final sem = teto.opcoesPara(pintura, 'Teto').map((o) => o.valor);
      expect(sem, contains('nova'));
      expect(com, isNot(contains('nova')));
    });

    test('piso sem rejunte não mostra rejunte; cerâmica mostra "com rejunte"', () {
      final piso = fichas.fichaPara('Piso');
      final rejunte = piso.campo('rejunte')!;
      expect(piso.visivel(rejunte, {'tipo': 'laminado'}), isFalse);
      expect(piso.visivel(rejunte, {'tipo': 'cerâmica'}), isTrue);
      expect(fichas.comporFrase(piso, {'tipo': 'cerâmica', 'estado': 'em bom estado', 'rejunte': 'em bom estado'}),
          contains('com rejunte em bom estado'));
    });

    test('conferência final avisa pintura fora da garantia', () {
      expect(coerenciaDoItem(item('Paredes', {'material': 'alvenaria', 'pintura': 'em bom estado'}), fichas, garantia: 'fianca'),
          contains('garantia Seguro fiança: a pintura deveria ser nova'));
      expect(coerenciaDoItem(item('Paredes', {'material': 'alvenaria', 'pintura': 'nova'}), fichas, garantia: 'fianca'), isEmpty);
      expect(coerenciaDoItem(item('Paredes', {'material': 'alvenaria', 'pintura': 'velha'}), fichas, garantia: 'caucao'), isEmpty);
      expect(
        coerenciaDoItem(
            item('Paredes', {'material': 'alvenaria', 'pintura': 'velha', chavePinturaForaDaGarantia: true}), fichas,
            garantia: 'fianca'),
        ['pintura fora da garantia: confirmado que não é nova'],
      );
      expect(nomeDaGarantia('caucao'), 'Caução');
      expect(vistoriaParaSnapshot(<String, Object?>{'id': 'v', 'garantia': ''}), {'id': 'v'});
    });

    test('box fixo não tem roldanas', () {
      final box = fichas.fichaPara('Box');
      expect(box.visivel(box.campo('roldanas')!, {'abertura': 'fixo'}), isFalse);
      expect(box.visivel(box.campo('roldanas')!, {'abertura': 'de correr'}), isTrue);
    });
  });
}
