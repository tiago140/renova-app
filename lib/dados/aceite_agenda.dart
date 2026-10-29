import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'agenda_remota.dart';
import 'painel_remoto.dart';
import 'sessao.dart';

/// Aceite ou recusa de uma vistoria recém-atribuída (regra do dono: "ele pode aceitar e negar;
/// se aceitar ela vai para a agenda; se negar volta pro painel com um aviso de recusada").
///
/// - O servidor manda a vistoria com `aceite: 'pendente'`; o app mostra em "Novas vistorias
///   para aceitar" e não deixa iniciar antes do aceite.
/// - Aceitar → `rv_app_aceitar`; recusar → `rv_app_recusar(motivo)`. O servidor tira o
///   vistoriador do agendamento, avisa a equipe e (modo automático) oferece ao próximo.
/// - Sem internet a resposta fica numa fila no aparelho e é enviada na próxima vez que o app
///   falar com o painel (ao abrir, voltar ou puxar a agenda). Enquanto isso a tela já reflete
///   a resposta (aceita vai para a agenda; recusada some).

/// Motivos prontos da recusa; "Outro" pede um texto.
const motivosRecusa = ['Agenda cheia', 'Longe', 'Imprevisto', 'Outro'];

class RespostaAceite {
  final String agendaId;
  final bool aceitar;
  final String? motivo;
  final DateTime em;

  const RespostaAceite({required this.agendaId, required this.aceitar, this.motivo, required this.em});

  Map<String, Object?> paraJson() => {
        'agenda_id': agendaId,
        'aceitar': aceitar,
        if (motivo != null && motivo!.isNotEmpty) 'motivo': motivo,
        'em': em.toUtc().toIso8601String(),
      };

  static RespostaAceite? deJson(Object? j) {
    if (j is! Map) return null;
    final id = '${j['agenda_id'] ?? ''}'.trim();
    if (id.isEmpty || j['aceitar'] is! bool) return null;
    final m = j['motivo'];
    return RespostaAceite(
      agendaId: id,
      aceitar: j['aceitar'] as bool,
      motivo: m is String && m.trim().isNotEmpty ? m.trim() : null,
      em: DateTime.tryParse('${j['em'] ?? ''}') ?? DateTime.now(),
    );
  }
}

// ---------------------------------------------------------------------------
// Puro (testado em test/aceite_test.dart).

/// Monta o motivo que vai para o painel: a opção escolhida e, em "Outro", o texto digitado.
String? montarMotivo(String? opcao, String? texto) {
  final o = (opcao ?? '').trim();
  final t = (texto ?? '').trim();
  if (o.isEmpty) return t.isEmpty ? null : t;
  if (o == 'Outro') return t.isEmpty ? 'Outro' : t;
  return t.isEmpty ? o : '$o — $t';
}

/// Aplica uma resposta à lista da agenda: aceita vira item normal; recusada sai da lista.
List<AgendaItem> aplicarResposta(List<AgendaItem> itens, RespostaAceite r) => [
      for (final a in itens)
        if (a.id != r.agendaId)
          a
        else if (r.aceitar)
          AgendaItem.fromJson({...a.toJson(), 'aceite': 'aceita'}),
    ];

/// Aplica todas as respostas ainda não confirmadas pelo servidor (fila + respondidas nesta sessão).
List<AgendaItem> aplicarRespostas(List<AgendaItem> itens, Iterable<RespostaAceite> respostas) {
  var l = itens;
  for (final r in respostas) {
    l = aplicarResposta(l, r);
  }
  return l;
}

/// Põe a resposta na fila (a última resposta de um agendamento vale).
List<RespostaAceite> enfileirar(List<RespostaAceite> fila, RespostaAceite r) =>
    [for (final x in fila) if (x.agendaId != r.agendaId) x, r];

List<RespostaAceite> filaDeJson(Object? j) {
  if (j is! Map) return const [];
  final l = j['fila'];
  return [if (l is List) for (final e in l) ?RespostaAceite.deJson(e)];
}

Map<String, Object?> filaParaJson(String email, List<RespostaAceite> fila) => {
      'versao': 1,
      'email': email.trim().toLowerCase(),
      'fila': [for (final r in fila) r.paraJson()],
    };

/// Erro que vale tentar de novo depois (sem internet, servidor fora). Erro de regra
/// ("não está atribuída a você", "já aceita") não fica na fila.
bool erroTemporario(ErroPainel e) => e.indisponivel || e.temporario;

/// Agenda "normal" (sem as pendentes de aceite).
List<AgendaItem> somenteAceitas(List<AgendaItem> itens) => [for (final a in itens) if (!a.pendenteAceite) a];

/// As que ainda esperam resposta, na ordem da agenda.
List<AgendaItem> pendentesDeAceite(List<AgendaItem> itens) => [for (final a in itens) if (a.pendenteAceite) a];

// ---------------------------------------------------------------------------

class AceiteAgenda {
  AceiteAgenda._();

  static const _arquivo = 'aceite_fila.json';

  /// Muda quando a fila ou as respostas desta sessão mudam (a Agenda se redesenha).
  static final versao = ValueNotifier<int>(0);

  /// Respostas já confirmadas pelo servidor nesta sessão (até a agenda ser baixada de novo).
  static final List<RespostaAceite> _confirmadas = [];

  /// Respostas que o servidor ainda não recebeu (fila do aparelho) + confirmadas nesta sessão.
  static Future<List<RespostaAceite>> respostasPendentes() async => [...await _lerFila(), ..._confirmadas];

  /// Responde ao painel. Devolve true se o servidor recebeu agora; false se ficou na fila
  /// (sem internet). Lança [ErroPainel] quando o servidor recusou a resposta (não é dele, já aceita…).
  static Future<bool> responder(RespostaAceite r) async {
    try {
      await _enviar(r);
      _confirmadas.add(r);
      await _salvarFila([for (final x in await _lerFila()) if (x.agendaId != r.agendaId) x]);
      versao.value++;
      return true;
    } on ErroPainel catch (e) {
      if (!erroTemporario(e)) rethrow;
      await _salvarFila(enfileirar(await _lerFila(), r));
      versao.value++;
      return false;
    }
  }

  /// Manda o que ficou na fila. Devolve quantas foram enviadas.
  static Future<int> enviarPendentes() async {
    final fila = await _lerFila();
    if (fila.isEmpty) return 0;
    var n = 0;
    final resto = <RespostaAceite>[];
    for (final r in fila) {
      try {
        await _enviar(r);
        _confirmadas.add(r);
        n++;
      } on ErroPainel catch (e) {
        if (erroTemporario(e)) {
          resto.add(r);
        } else {
          // O servidor recusou (ex.: o prazo venceu e a vistoria foi para outro
          // vistoriador). O vistoriador PRECISA saber: a Agenda mostra o aviso.
          debugPrint('AceiteAgenda: resposta de ${r.agendaId} descartada: $e');
          recusadasPeloServidor.add((resposta: r, motivo: e.mensagem));
        }
      }
    }
    if (resto.length != fila.length) {
      await _salvarFila(resto);
      versao.value++;
    }
    return n;
  }

  /// Respostas dadas sem internet que o servidor não aceitou quando chegaram.
  /// A Agenda mostra e esvazia ([avisosVistos]).
  static final List<({RespostaAceite resposta, String motivo})> recusadasPeloServidor = [];

  static void avisosVistos() => recusadasPeloServidor.clear();

  /// A agenda foi baixada do servidor: o que ele já sabe não precisa mais ser sobreposto.
  static void agendaBaixada() {
    if (_confirmadas.isEmpty) return;
    _confirmadas.clear();
    versao.value++;
  }

  /// Ao sair da conta.
  static Future<void> limpar() async {
    _confirmadas.clear();
    try {
      final f = await _arquivoFila();
      if (await f.exists()) await f.delete();
    } catch (_) {}
    versao.value++;
  }

  static Future<void> _enviar(RespostaAceite r) =>
      r.aceitar ? PainelRemoto.aceitar(r.agendaId) : PainelRemoto.recusar(r.agendaId, r.motivo);

  static Future<File> _arquivoFila() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$_arquivo');
  }

  static Future<List<RespostaAceite>> _lerFila() async {
    try {
      final f = await _arquivoFila();
      if (!await f.exists()) return const [];
      final j = jsonDecode(await f.readAsString());
      // Fila de outro usuário no mesmo celular não vale.
      if (j is Map && '${j['email'] ?? ''}' != (Sessao.email ?? '').trim().toLowerCase()) return const [];
      return filaDeJson(j);
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _salvarFila(List<RespostaAceite> fila) async {
    try {
      final f = await _arquivoFila();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(filaParaJson(Sessao.email ?? '', fila)), flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('AceiteAgenda: não salvou a fila: $e');
    }
  }
}
