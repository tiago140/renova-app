import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/revisao.dart';

Vistoria _v(StatusVistoria s) =>
    Vistoria(id: 'v', endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026), status: s);

void main() {
  const liberada = SituacaoRevisao(vistoriaId: 'v', situacao: SituacaoPainel.liberada);
  const emRevisao = SituacaoRevisao(vistoriaId: 'v', situacao: SituacaoPainel.emRevisao);

  test('vistoriador padrão não abre a vistoria depois do laudo liberado', () {
    expect(travadaAposLiberar(_v(StatusVistoria.enviada), liberada), isTrue);
    expect(travadaAposLiberar(_v(StatusVistoria.enviada),
        const SituacaoRevisao(vistoriaId: 'v', situacao: SituacaoPainel.encerrada)), isTrue);
  });

  test('adm master e equipe interna continuam podendo abrir', () {
    expect(travadaAposLiberar(_v(StatusVistoria.enviada), liberada, master: true), isFalse);
    expect(travadaAposLiberar(_v(StatusVistoria.enviada), liberada, gestor: true), isFalse);
  });

  test('antes da liberação, com refazer pedido ou vistoria não concluída: abre', () {
    expect(travadaAposLiberar(_v(StatusVistoria.enviada), emRevisao), isFalse);
    expect(travadaAposLiberar(_v(StatusVistoria.enviada), null), isFalse);
    expect(travadaAposLiberar(_v(StatusVistoria.enviada),
        const SituacaoRevisao(vistoriaId: 'v', situacao: SituacaoPainel.liberada, refazerPendentes: 1)), isFalse);
    expect(travadaAposLiberar(_v(StatusVistoria.emAndamento), liberada), isFalse);
  });
}
