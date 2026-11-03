import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/visita_frustrada.dart';

void main() {
  test('só registra com motivo conhecido e foto', () {
    expect(podeRegistrarFrustrada(motivo: null, foto: '/x.jpg'), isFalse);
    expect(podeRegistrarFrustrada(motivo: 'outro', foto: '/x.jpg'), isFalse);
    expect(podeRegistrarFrustrada(motivo: 'sem_acesso', foto: null), isFalse);
    expect(podeRegistrarFrustrada(motivo: 'sem_acesso', foto: ''), isFalse);
    expect(podeRegistrarFrustrada(motivo: 'sem_acesso', foto: '/x.jpg'), isTrue);
  });

  test('a fila guarda só a última marcação de cada agendamento', () {
    final a = FrustradaPendente(agendaId: 'a1', motivo: 'sem_acesso', foto: '/1.jpg', em: DateTime.utc(2026, 11, 1, 10));
    final b = FrustradaPendente(agendaId: 'a2', motivo: 'morador_ausente', foto: '/2.jpg', em: DateTime.utc(2026, 11, 1, 11));
    final a2 = FrustradaPendente(agendaId: 'a1', motivo: 'imovel_impedido', foto: '/3.jpg', em: DateTime.utc(2026, 11, 1, 12));
    final fila = enfileirarFrustrada(enfileirarFrustrada([a], b), a2);
    expect(fila.map((p) => p.agendaId), ['a2', 'a1']);
    expect(fila.last.motivo, 'imovel_impedido');
  });

  test('ida e volta em JSON, com caminho da foto na pasta do agendamento', () {
    final p = FrustradaPendente(agendaId: 'fr-9', motivo: 'cancelada_na_hora', obs: ' ligou ', foto: '/f.jpg', lat: -22.7, lng: -47.6, em: DateTime.utc(2026, 11, 1, 9, 30));
    final q = FrustradaPendente.deJson(p.paraJson())!;
    expect(q.agendaId, 'fr-9');
    expect(q.lat, -22.7);
    expect(p.caminhoNuvem, startsWith('frustradas/fr-9/'));
    expect(FrustradaPendente.deJson({'agenda_id': 'x', 'motivo': 'xx', 'foto': '/f'}), isNull);
  });

  test('marca vale até reagendar; desfazer só nas 2 horas', () {
    final m = MarcaFrustrada(DateTime(2026, 11, 3, 9, 10), '2026-11-03T09:00');
    expect(marcaValePara(m, '2026-11-03T09:00'), isTrue);
    expect(marcaValePara(m, '2026-11-05T14:00'), isFalse, reason: 'reagendado é visita nova');
    expect(marcaValePara(MarcaFrustrada(DateTime(2026, 11, 3), ''), 'qualquer'), isTrue);
    expect(marcaValePara(null, 'x'), isFalse);
    expect(podeDesfazerFrustrada(m, agora: DateTime(2026, 11, 3, 11, 0)), isTrue);
    expect(podeDesfazerFrustrada(m, agora: DateTime(2026, 11, 3, 11, 20)), isFalse);
    final ida = MarcaFrustrada.deJson(m.paraJson())!;
    expect(ida.inicio, m.inicio);
    expect(ida.em, m.em);
  });
}

