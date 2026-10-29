/// Revisão da vistoria no painel Renova: situação (em revisão, liberada…) e os
/// pedidos de "refazer" que o escritório manda de volta ao vistoriador.
/// Tudo puro (testado em test/revisao_test.dart); as chamadas ao servidor ficam
/// em dados/painel_remoto.dart e a cópia local em dados/banco.dart.
library;

import 'modelos.dart';

/// Situação da revisão no painel (rv_revisoes.situacao).
enum SituacaoPainel { emRevisao, liberada, emContestacao, encerrada }

SituacaoPainel? situacaoDoPainel(Object? valor) => switch ('${valor ?? ''}'.trim().toLowerCase()) {
      'em_revisao' => SituacaoPainel.emRevisao,
      'liberada' => SituacaoPainel.liberada,
      'em_contestacao' => SituacaoPainel.emContestacao,
      'encerrada' => SituacaoPainel.encerrada,
      _ => null,
    };

String codigoSituacao(SituacaoPainel s) => switch (s) {
      SituacaoPainel.emRevisao => 'em_revisao',
      SituacaoPainel.liberada => 'liberada',
      SituacaoPainel.emContestacao => 'em_contestacao',
      SituacaoPainel.encerrada => 'encerrada',
    };

/// Uma linha de rv_app_situacoes.
class SituacaoRevisao {
  final String vistoriaId;
  final String? codigoRv;

  /// Nula = a vistoria ainda não entrou na revisão do painel.
  final SituacaoPainel? situacao;
  final DateTime? liberadaEm;

  /// Liberada sozinha pela Nova (a IA do painel), sem revisor humano.
  final bool liberadaPelaIa;
  final int refazerPendentes;

  const SituacaoRevisao({
    required this.vistoriaId,
    this.codigoRv,
    this.situacao,
    this.liberadaEm,
    this.liberadaPelaIa = false,
    this.refazerPendentes = 0,
  });

  factory SituacaoRevisao.deJson(Map<String, Object?> j) => SituacaoRevisao(
        vistoriaId: _txt(j['vistoria_id']),
        codigoRv: _txt(j['codigo_rv'] ?? j['codigo']).isEmpty ? null : _txt(j['codigo_rv'] ?? j['codigo']),
        situacao: situacaoDoPainel(j['situacao']),
        liberadaEm: DateTime.tryParse(_txt(j['liberada_em']))?.toLocal(),
        liberadaPelaIa: j['liberada_pela_ia'] == true || j['liberada_pela_ia'] == 'true',
        refazerPendentes: _int(j['refazer_pendentes']),
      );

  Map<String, Object?> paraJson() => {
        'vistoria_id': vistoriaId,
        'codigo_rv': codigoRv,
        'situacao': situacao == null ? null : codigoSituacao(situacao!),
        'liberada_em': liberadaEm?.toUtc().toIso8601String(),
        'liberada_pela_ia': liberadaPelaIa,
        'refazer_pendentes': refazerPendentes,
      };

  bool get liberadaOuDepois =>
      situacao == SituacaoPainel.liberada || situacao == SituacaoPainel.emContestacao || situacao == SituacaoPainel.encerrada;

  /// Texto do selo no início ("Em revisão", "Liberada pela Nova"…); nulo = sem selo.
  String? get rotulo => switch (situacao) {
        null => null,
        SituacaoPainel.emRevisao => 'Em revisão',
        SituacaoPainel.liberada => liberadaPelaIa ? 'Liberada pela Nova' : 'Liberada',
        SituacaoPainel.emContestacao => 'Em contestação',
        SituacaoPainel.encerrada => 'Encerrada',
      };

  /// "Refazer · 2" (nulo sem pedidos).
  String? get rotuloRefazer => refazerPendentes > 0 ? 'Refazer · $refazerPendentes' : null;
}

/// Lê a resposta de rv_app_situacoes (lista; aceita também {"itens": [...]}).
/// Linhas sem vistoria_id são ignoradas.
List<SituacaoRevisao> lerSituacoes(Object? dados) {
  final lista = dados is List ? dados : (dados is Map && dados['itens'] is List ? dados['itens'] as List : const []);
  return [
    for (final e in lista)
      if (e is Map && _txt(e['vistoria_id']).isNotEmpty) SituacaoRevisao.deJson(e.cast<String, Object?>()),
  ];
}

/// Estado local de um pedido de refazer.
/// - pendente: veio do painel, ainda não reaberto;
/// - aberto: item reaberto para ajuste (só ele pode ser editado);
/// - enviado: ajuste salvo e na fila de envio; falta avisar o painel (rv_app_refazer_feito);
/// - feito: painel avisado.
enum EstadoPedido { pendente, aberto, enviado, feito }

class PedidoRefazer {
  final String id;
  final String vistoriaId;
  final String ambienteId;
  final String ambiente;

  /// Nulo = o ambiente inteiro.
  final String? itemId;
  final String item;
  final String motivo;
  final DateTime? em;
  final EstadoPedido estado;

  const PedidoRefazer({
    required this.id,
    required this.vistoriaId,
    this.ambienteId = '',
    this.ambiente = '',
    this.itemId,
    this.item = '',
    this.motivo = '',
    this.em,
    this.estado = EstadoPedido.pendente,
  });

  factory PedidoRefazer.deJson(Map<String, Object?> j, {String vistoriaId = ''}) {
    final item = _txt(j['item_id']);
    return PedidoRefazer(
      id: _txt(j['id'] ?? j['refazer_id']),
      vistoriaId: _txt(j['vistoria_id']).isEmpty ? vistoriaId : _txt(j['vistoria_id']),
      ambienteId: _txt(j['ambiente_id']),
      ambiente: _txt(j['ambiente'] ?? j['ambiente_nome']),
      itemId: item.isEmpty ? null : item,
      item: _txt(j['item'] ?? j['item_nome']),
      motivo: _txt(j['motivo']),
      em: DateTime.tryParse(_txt(j['em'] ?? j['criado_em']))?.toLocal(),
      estado: EstadoPedido.values.asNameMap()[_txt(j['estado'])] ?? EstadoPedido.pendente,
    );
  }

  Map<String, Object?> paraJson() => {
        'id': id,
        'vistoria_id': vistoriaId,
        'ambiente_id': ambienteId,
        'ambiente': ambiente,
        'item_id': itemId,
        'item': item,
        'motivo': motivo,
        'em': em?.toUtc().toIso8601String(),
        'estado': estado.name,
      };

  PedidoRefazer comEstado(EstadoPedido e) => PedidoRefazer(
        id: id,
        vistoriaId: vistoriaId,
        ambienteId: ambienteId,
        ambiente: ambiente,
        itemId: itemId,
        item: item,
        motivo: motivo,
        em: em,
        estado: e,
      );

  bool get ambienteInteiro => itemId == null;

  /// "Sala › Paredes" (ou só "Sala" quando é o ambiente inteiro).
  String get titulo {
    final a = ambiente.isEmpty ? 'Ambiente' : ambiente;
    if (ambienteInteiro) return '$a (ambiente inteiro)';
    return '$a › ${item.isEmpty ? 'Item' : item}';
  }
}

/// Lê a resposta de rv_app_refazer. Pedidos sem id ou cancelados/feitos no
/// painel ficam de fora (só interessa o que está pendente).
List<PedidoRefazer> lerPedidosRefazer(Object? dados, {required String vistoriaId}) {
  final lista = dados is List ? dados : (dados is Map && dados['itens'] is List ? dados['itens'] as List : const []);
  final r = <PedidoRefazer>[];
  for (final e in lista) {
    if (e is! Map) continue;
    final j = e.cast<String, Object?>();
    final situacao = _txt(j['situacao']).toLowerCase();
    if (situacao.isNotEmpty && situacao != 'pendente') continue;
    final p = PedidoRefazer.deJson({...j, 'estado': null}, vistoriaId: vistoriaId);
    if (p.id.isNotEmpty) r.add(p);
  }
  return r;
}

/// Junta o que veio do painel ([remotos], só pendentes) com o que o celular já
/// tem ([locais]):
/// - pedido novo entra como pendente;
/// - pedido conhecido mantém o estado local (aberto/enviado/feito) e pega o motivo atualizado;
/// - pedido que sumiu do painel (cancelado ou já marcado feito) sai, menos o
///   "enviado", que ainda precisa avisar o painel (o aviso repetido é inofensivo).
List<PedidoRefazer> mesclarPedidos(List<PedidoRefazer> locais, List<PedidoRefazer> remotos) {
  final porId = {for (final l in locais) l.id: l};
  final idsRemotos = {for (final r in remotos) r.id};
  return [
    for (final r in remotos) porId[r.id] == null ? r : r.comEstado(porId[r.id]!.estado),
    for (final l in locais)
      if (!idsRemotos.contains(l.id) && l.estado == EstadoPedido.enviado) l,
  ];
}

/// Itens que podem ser editados no ajuste (id → motivo). Pedido do ambiente
/// inteiro libera todos os itens daquele ambiente. Os demais ficam só leitura.
Map<String, String> itensLiberados(Iterable<PedidoRefazer> pedidos, Map<String, List<Item>> itensPorAmbiente) {
  final r = <String, String>{};
  void juntar(String id, String motivo) {
    final atual = r[id];
    r[id] = atual == null || atual.isEmpty ? motivo : (motivo.isEmpty || atual == motivo ? atual : '$atual · $motivo');
  }

  for (final p in pedidos) {
    if (p.ambienteInteiro) {
      for (final i in itensPorAmbiente[p.ambienteId] ?? const <Item>[]) {
        juntar(i.id, p.motivo);
      }
    } else {
      final existe = (itensPorAmbiente[p.ambienteId] ?? const <Item>[]).any((i) => i.id == p.itemId) ||
          itensPorAmbiente.values.any((l) => l.any((i) => i.id == p.itemId));
      if (existe) juntar(p.itemId!, p.motivo);
    }
  }
  return r;
}

/// Pedidos que ainda pedem atenção do vistoriador (pendentes ou reabertos).
int pedidosEmAberto(Iterable<PedidoRefazer> pedidos) =>
    pedidos.where((p) => p.estado == EstadoPedido.pendente || p.estado == EstadoPedido.aberto).length;

/// Como o início mostra os pedidos de refazer de uma vistoria.
enum EtapaRefazer {
  /// Nada pedido (ou tudo já confirmado no painel).
  nenhum,

  /// Pedidos esperando o vistoriador ("Refazer · 2", em vermelho).
  pedido,

  /// Itens reabertos, ajuste em andamento ("Em ajuste · 2").
  emAjuste,

  /// Ajustes salvos subindo; falta o painel confirmar ("Ajustes enviados").
  enviado,
}

/// Etapa e quantidade. A cópia local manda (ela sabe do ajuste em andamento);
/// sem nada local, vale o número do painel.
({EtapaRefazer etapa, int quantidade}) etapaRefazer(SituacaoRevisao? s, Iterable<PedidoRefazer> locais) {
  final ativos = locais.where((p) => p.estado != EstadoPedido.feito).toList();
  if (ativos.isNotEmpty) {
    final abertos = ativos.where((p) => p.estado == EstadoPedido.aberto).length;
    final pendentes = ativos.where((p) => p.estado == EstadoPedido.pendente).length;
    if (abertos > 0) return (etapa: EtapaRefazer.emAjuste, quantidade: abertos + pendentes);
    if (pendentes > 0) return (etapa: EtapaRefazer.pedido, quantidade: pendentes);
    return (etapa: EtapaRefazer.enviado, quantidade: ativos.length);
  }
  final n = s?.refazerPendentes ?? 0;
  return n > 0 ? (etapa: EtapaRefazer.pedido, quantidade: n) : (etapa: EtapaRefazer.nenhum, quantidade: 0);
}

/// Texto do selo da etapa ("Refazer · 2"); nulo = sem selo.
String? rotuloEtapaRefazer(({EtapaRefazer etapa, int quantidade}) e) => switch (e.etapa) {
      EtapaRefazer.nenhum => null,
      EtapaRefazer.pedido => 'Refazer · ${e.quantidade}',
      EtapaRefazer.emAjuste => 'Em ajuste · ${e.quantidade}',
      EtapaRefazer.enviado => 'Ajustes enviados',
    };

/// Vistoria concluída no app (só ela entra na revisão do painel).
bool concluidaNoApp(Vistoria v) =>
    v.status == StatusVistoria.finalizadaAguardandoEnvio || v.status == StatusVistoria.enviada;

/// Regra do dono: depois do laudo liberado, só o adm master e a equipe interna
/// (gestor) alteram a vistoria. O vistoriador padrão nem abre a tela de edição,
/// salvo quando o escritório pediu para refazer (aí abre só o ajuste).
bool travadaAposLiberar(Vistoria v, SituacaoRevisao? s, {bool master = false, bool gestor = false}) =>
    concluidaNoApp(v) && (s?.liberadaOuDepois ?? false) && (s?.refazerPendentes ?? 0) == 0 && !master && !gestor;

/// Código RV para mostrar: o da vistoria; senão o que o painel devolveu.
String? codigoParaMostrar(Vistoria v, SituacaoRevisao? s) =>
    (v.codigoRv?.isNotEmpty ?? false) ? v.codigoRv : s?.codigoRv;

String _txt(Object? v) => v == null ? '' : '$v'.trim();

int _int(Object? v) => v is num ? v.toInt() : int.tryParse(_txt(v)) ?? 0;
