import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../dominio/revisao.dart';
import 'banco.dart';
import 'preferencias.dart';
import 'sessao.dart';

/// Chamadas ao painel Renova (RPCs `rv_app_*`). Todas ficam aqui: se o servidor
/// ainda não tiver a função ("function does not exist"), o app segue como antes,
/// sem selo de situação e sem pedidos de refazer.
///
/// - `rv_app_situacoes(p_ids uuid[])` → [{vistoria_id, codigo_rv, situacao, liberada_em, liberada_pela_ia, refazer_pendentes}]
/// - `rv_app_refazer(p_vistoria_id uuid)` → [{id, ambiente_id, ambiente, item_id, item, motivo, situacao, em}]
/// - `rv_app_refazer_feito(p_refazer_id uuid)`
class PainelRemoto {
  PainelRemoto._();

  static const _timeout = Duration(seconds: 20);

  /// Só nos testes: troca a chamada HTTP por uma resposta pronta.
  @visibleForTesting
  static Future<Object?> Function(String nome, Map<String, Object?> parametros)? rpcDeTeste;

  /// Situação da revisão de cada vistoria. Nulo = não deu para saber agora
  /// (sem login, sem internet ou servidor sem a função).
  static Future<List<SituacaoRevisao>?> situacoes(List<String> ids) async {
    if (ids.isEmpty) return const [];
    try {
      return lerSituacoes(await _rpc('rv_app_situacoes', {'p_ids': ids}));
    } on ErroPainel {
      return null;
    }
  }

  /// Pedidos de refazer pendentes da vistoria. Nulo = não deu para saber agora.
  static Future<List<PedidoRefazer>?> refazer(String vistoriaId) async {
    try {
      return lerPedidosRefazer(await _rpc('rv_app_refazer', {'p_vistoria_id': vistoriaId}), vistoriaId: vistoriaId);
    } on ErroPainel {
      return null;
    }
  }

  /// Avisa o painel que o item foi refeito. Falso = tentar de novo depois.
  static Future<bool> refazerFeito(String refazerId) async {
    try {
      await _rpc('rv_app_refazer_feito', {'p_refazer_id': refazerId});
      return true;
    } on ErroPainel catch (e) {
      // O pedido não existe mais (cancelado no painel): nada a avisar.
      return e.naoEncontrado;
    }
  }

  /// Check-in de início/fim da vistoria (`rv_app_checkin`, mesmo formato do Renova Campo).
  /// Lança [ErroPainel] (sem internet, sem permissão ou função ainda não instalada).
  /// Usa `rv_app_checkin_v2` (grava a hora real, `p_em`); servidor sem ela cai na versão antiga.
  static Future<Object?> checkin(Map<String, Object?> corpo) async {
    try {
      return await _rpc('rv_app_checkin_v2', corpo);
    } on ErroPainel catch (e) {
      if (!e.indisponivel) rethrow;
      return _rpc('rv_app_checkin', {...corpo}..remove('p_em'));
    }
  }

  /// Lote de posições do expediente (`rv_app_posicoes`). Devolve {gravadas, ignoradas}.
  static Future<Object?> posicoes(List<Map<String, Object?>> pontos) => _rpc('rv_app_posicoes', {'p_pontos': pontos});

  /// Aceite/recusa de uma vistoria recém-atribuída (`rv_app_aceitar` / `rv_app_recusar`; só o
  /// vistoriador atribuído; idempotentes). Lança [ErroPainel]; a fila fica em dados/aceite_agenda.dart.
  static Future<Object?> aceitar(String agendaId) => _rpc('rv_app_aceitar', {'agenda_id': agendaId});
  static Future<Object?> recusar(String agendaId, String? motivo) =>
      _rpc('rv_app_recusar', {'agenda_id': agendaId, 'motivo': motivo});

  /// Cancelar a vistoria pelo app (`rv_app_cancelar_vistoria`; só o vistoriador atribuído, com o motivo; sem
  /// fotos enviadas). Depois de aceita, só ele cancela (Tiago, 26/11/2026). Lança [ErroPainel].
  static Future<Object?> cancelarVistoria(String agendaId, String motivo) =>
      _rpc('rv_app_cancelar_vistoria', {'agenda_id': agendaId, 'motivo': motivo});

  /// Visita frustrada (`rv_app_frustrada_registrar`; só o vistoriador atribuído; idempotente).
  /// A foto já está em `vistorias/frustradas/<agenda_id>/…`. Lança [ErroPainel].
  static Future<Object?> frustradaRegistrar({
    required String agendaId,
    required String motivo,
    required String fotoPath,
    required DateTime registradaEm,
    String? obs,
    double? lat,
    double? lng,
  }) =>
      _rpc('rv_app_frustrada_registrar', {
        'agenda_id': agendaId,
        'motivo': motivo,
        'foto_path': fotoPath,
        'registrada_em': registradaEm.toUtc().toIso8601String(),
        'obs': obs,
        'lat': lat,
        'lng': lng,
      });

  /// Desfaz a visita frustrada ("o morador chegou"; `rv_app_frustrada_desfazer`; só quem
  /// registrou, em até 2 horas; idempotente). Lança [ErroPainel].
  static Future<Object?> frustradaDesfazer(String agendaId) => _rpc('rv_app_frustrada_desfazer', {'agenda_id': agendaId});

  /// O que este login pode fazer no app (`rv_app_perfil` → {master, gestor, pode_criar_vistoria}).
  /// Guarda a última resposta por e-mail: sem internet vale a última; sem nenhuma, é
  /// vistoriador padrão (não cria vistoria). Nulo só sem login.
  static Future<PerfilApp?> perfil() async {
    final email = Sessao.email?.trim().toLowerCase();
    if (rpcDeTeste == null && (!Sessao.logado || email == null)) return null;
    final chave = chavePerfil(email ?? '');
    try {
      final p = PerfilApp.deJson(await _rpc('rv_app_perfil', {}));
      Preferencias.instancia.gravarBool(chave, p.podeCriarVistoria);
      Preferencias.instancia.gravarBool(chaveMedidoresNoInicio, p.medidoresNoInicio);
      return p;
    } on ErroPainel {
      return PerfilApp(podeCriarVistoria: Preferencias.instancia.lerBool(chave), medidoresNoInicio: medidoresNoInicio());
    }
  }

  /// Regras de início da vistoria deste vistoriador (`rv_app_inicio_regras`: medidor obrigatório e trava de GPS,
  /// ligados pela equipe no painel › Ajustes). Guarda a última resposta; sem internet vale a última, e sem nenhuma
  /// as travas ficam desligadas.
  static Future<void> atualizarRegrasInicio() async {
    try {
      final r = await _rpc('rv_app_inicio_regras', const {});
      if (r is Map) {
        Preferencias.instancia.gravarBool(chaveMedidorObrigatorio, r['medidor'] == true);
        Preferencias.instancia.gravarBool(chaveGpsNoInicio, r['gps'] == true);
        Preferencias.instancia.gravarBool(chaveTextoObrigatorio, r['texto'] != false);
      }
    } on ErroPainel {
      // sem internet: fica a última resposta
    }
  }

  /// A equipe liberou o início desta vistoria fora do endereço? Sem internet, não.
  static Future<bool> inicioLiberado(String agendaId) async {
    try {
      return await _rpc('rv_app_inicio_liberado', {'p_agenda': agendaId}) == true;
    } on ErroPainel {
      return false;
    }
  }

  /// O Tiago liberou começar esta vistoria sem finalizar a anterior (22/12/2026: só ele libera)? Sem internet, não.
  static Future<bool> proximaLiberada(String agendaId) async {
    try {
      return await _rpc('rv_app_proxima_liberada', {'p_agenda': agendaId}) == true;
    } on ErroPainel {
      return false;
    }
  }

  /// Pede ao Tiago para começar sem finalizar a anterior.
  static Future<bool> pedirProxima(String agendaId, String anteriorId) async {
    try {
      await _rpc('rv_app_proxima_pedir', {'p_agenda': agendaId, 'p_anterior': anteriorId});
      return true;
    } on ErroPainel {
      return false;
    }
  }

  /// Avisa a equipe que o vistoriador está longe do endereço (aparece no histórico do agendamento).
  static Future<bool> avisarInicioFora(String agendaId, int? metros) async {
    try {
      await _rpc('rv_app_inicio_pedir', {'p_agenda': agendaId, 'p_metros': metros});
      return true;
    } on ErroPainel {
      return false;
    }
  }

  /// Atualiza a cópia local: avisa o painel dos ajustes já enviados ([naNuvem]
  /// diz se a vistoria inteira já subiu), busca a situação das vistorias
  /// concluídas e os pedidos de refazer de quem tem algum. Devolve falso se
  /// não falou com o painel (fica a última cópia).
  static Future<bool> atualizar(Banco banco, {required Future<bool> Function(String vistoriaId) naNuvem}) async {
    if (!Sessao.logado && rpcDeTeste == null) return false;
    try {
      await confirmarAjustes(banco, naNuvem: naNuvem);
      final concluidas = [for (final v in await banco.vistorias()) if (concluidaNoApp(v)) v.id];
      final lista = await situacoes(concluidas);
      if (lista == null) return false;
      await banco.salvarSituacoes(lista);
      for (final s in lista) {
        final temLocal = (await banco.pedidosRefazer(s.vistoriaId)).isNotEmpty;
        if (s.refazerPendentes == 0 && !temLocal) continue;
        final pedidos = await refazer(s.vistoriaId);
        if (pedidos != null) await banco.salvarPedidosRefazer(s.vistoriaId, pedidos);
      }
      return true;
    } catch (e) {
      debugPrint('PainelRemoto: não atualizou: $e');
      return false;
    }
  }

  /// Ajustes já salvos ("enviado") cuja vistoria já está toda no servidor:
  /// marca cada pedido como feito no painel. Os outros esperam a próxima vez.
  static Future<int> confirmarAjustes(Banco banco, {required Future<bool> Function(String vistoriaId) naNuvem}) async {
    var feitos = 0;
    final jaConferidas = <String, bool>{};
    for (final p in await banco.pedidosAguardandoPainel()) {
      final pronta = jaConferidas[p.vistoriaId] ??= await naNuvem(p.vistoriaId);
      if (!pronta) continue;
      if (!await refazerFeito(p.id)) break;
      await banco.marcarPedidoFeito(p.id);
      feitos++;
    }
    return feitos;
  }

  static Future<Object?> _rpc(String nome, Map<String, Object?> parametros) async {
    final teste = rpcDeTeste;
    if (teste != null) return teste(nome, parametros);
    final acesso = await Sessao.tokenOuMotivo();
    final token = acesso.token;
    // Falta de rede na renovação do token NÃO é perda de acesso (Tiago, 21/12/2026):
    // vira erro temporário, como os outros daqui, e a resposta fica na fila do aparelho.
    if (token == null) throw erroSemToken(acesso.motivo ?? MotivoSemToken.semSessao);
    final c = http.Client();
    try {
      final r = await c
          .post(Uri.parse('${Sessao.url}/rest/v1/rpc/$nome'),
              headers: {
                'apikey': Sessao.chaveAnon,
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode(parametros))
          .timeout(_timeout);
      final corpo = utf8.decode(r.bodyBytes);
      if (r.statusCode >= 200 && r.statusCode < 300) return corpo.trim().isEmpty ? null : jsonDecode(corpo);
      throw erroDoPainel(r.statusCode, corpo);
    } on TimeoutException {
      throw const ErroPainel('O painel demorou para responder.', temporario: true);
    } on SocketException {
      throw const ErroPainel('Sem internet.', temporario: true);
    } on http.ClientException {
      throw const ErroPainel('Sem conexão com o painel.', temporario: true);
    } on FormatException {
      throw const ErroPainel('Resposta inesperada do painel.');
    } finally {
      c.close();
    }
  }
}

class ErroPainel implements Exception {
  final String mensagem;

  /// O servidor ainda não tem a função (painel em implantação).
  final bool indisponivel;

  /// O registro pedido não existe (P0002 / 404 da regra).
  final bool naoEncontrado;

  /// Falha de rede ou do servidor (sem internet, demora, erro 5xx): vale tentar de novo.
  final bool temporario;

  const ErroPainel(this.mensagem, {this.indisponivel = false, this.naoEncontrado = false, this.temporario = false});

  @override
  String toString() => mensagem;
}

/// Regra do dono: o sistema web manda; o app só faz vistoria. Vistoriador padrão não
/// cria a própria vistoria — elas chegam pela agenda do sistema. Só o adm master
/// (tabela rv_masters no servidor) cria vistoria pelo app.
class PerfilApp {
  final bool master;
  final bool gestor;
  final bool podeCriarVistoria;

  /// Ajuste da Renova (painel › Ajustes): medidores antes dos ambientes. Padrão ligado.
  final bool medidoresNoInicio;

  const PerfilApp({
    this.master = false,
    this.gestor = false,
    this.podeCriarVistoria = false,
    this.medidoresNoInicio = true,
  });

  /// Resposta de `rv_app_perfil`. Qualquer coisa fora do formato = vistoriador padrão.
  factory PerfilApp.deJson(Object? j) {
    if (j is! Map) return const PerfilApp();
    bool b(String k) => j[k] == true;
    return PerfilApp(
      master: b('master'),
      gestor: b('gestor'),
      podeCriarVistoria: b('pode_criar_vistoria') || b('master'),
      medidoresNoInicio: j['medidores_no_inicio'] != false,
    );
  }
}

/// Onde o app guarda o último "medidores no início" que o painel mandou.
const chaveMedidoresNoInicio = 'medidores_no_inicio';

/// Medidores antes dos ambientes? A última resposta do painel; sem nenhuma, ligado (a regra de 27/10).
bool medidoresNoInicio() => Preferencias.instancia.lerBool(chaveMedidoresNoInicio, padrao: true);

/// Regras de início por vistoriador (Tiago, 17/12/2026): onde o app guarda a última resposta do painel.
const chaveMedidorObrigatorio = 'inicio_medidor_obrigatorio';
const chaveGpsNoInicio = 'inicio_gps_travado';

/// Só começa a próxima com a anterior finalizada, com texto em todos os itens (Tiago, 22/12/2026): ligada para todos; o
/// painel só a desliga mandando `texto: false`.
const chaveTextoObrigatorio = 'texto_obrigatorio';
bool textoObrigatorio() => Preferencias.instancia.lerBool(chaveTextoObrigatorio, padrao: true);

/// Este vistoriador só inicia com a foto de cada medidor (ou da comprovação de que não há leitura)?
bool medidorObrigatorio() => Preferencias.instancia.lerBool(chaveMedidorObrigatorio);

/// Este vistoriador só inicia a até 150 m do endereço?
bool gpsNoInicio() => Preferencias.instancia.lerBool(chaveGpsNoInicio);

/// Puro (testável): o erro do painel para cada motivo de ficar sem token.
/// Só a recusa do servidor manda entrar de novo; rede é temporário.
ErroPainel erroSemToken(MotivoSemToken motivo) =>
    ErroPainel(mensagemSemToken(motivo), temporario: semTokenEhTemporario(motivo));

/// Puro (testável): só cria vistoria pelo app quem está logado e é master.
bool podeCriarVistoria({required bool logado, PerfilApp? perfil}) => logado && (perfil?.podeCriarVistoria ?? false);

String chavePerfil(String email) => 'perfil_pode_criar:${email.trim().toLowerCase()}';

/// Puro (testável): "function does not exist" do PostgREST (PGRST202 / 42883)?
bool funcaoInexistente(int status, String corpo) {
  final c = corpo.toLowerCase();
  return c.contains('pgrst202') ||
      c.contains('42883') ||
      c.contains('could not find the function') ||
      (c.contains('function') && c.contains('does not exist'));
}

/// Puro (testável): traduz o erro do servidor.
ErroPainel erroDoPainel(int status, String corpo) {
  if (funcaoInexistente(status, corpo)) {
    return const ErroPainel('O painel ainda não está pronto para isso.', indisponivel: true);
  }
  var mensagem = '';
  var codigo = '';
  try {
    final j = jsonDecode(corpo);
    if (j is Map) {
      mensagem = '${j['message'] ?? j['erro'] ?? ''}';
      codigo = '${j['code'] ?? ''}';
    }
  } catch (_) {}
  if (codigo == 'P0002') return ErroPainel(mensagem.isEmpty ? 'Não encontrado.' : mensagem, naoEncontrado: true);
  return ErroPainel(mensagem.isEmpty ? 'Erro $status no painel.' : mensagem, temporario: status >= 500);
}
