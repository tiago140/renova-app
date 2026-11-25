import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'agenda_remota.dart';
import 'sessao.dart';

/// "Nova vistoria" para o vistoriador: o sistema atribui (automática ou pela equipe) e o
/// app avisa sozinho, sem precisar abrir a agenda.
///
/// - Confere a Edge Function `agenda-app?novidades=1` (só as vistorias do próprio
///   vistoriador, versão leve) ao abrir/voltar para o app (AgendaPage) e na tarefa
///   periódica do WorkManager (app fechado, ~15 min; sincronizacao.dart).
/// - O que não estava na última conferência vira notificação local
///   ("Nova vistoria: Entrada · Rua X, 10 · Hoje 10:30 (RV-2026-00012)") e ganha o
///   selo "Novo" na Agenda até o vistoriador tocar em Iniciar (ou 3 dias).
/// - Na primeira conferência de um usuário nada é avisado (só guarda o que já existe).
/// - Sem FCM: o projeto não tem Firebase configurado.

/// Item leve de `agenda-app?novidades=1`.
class NovidadeAgenda {
  final String id;
  final DateTime dia;
  final String inicio;
  final TipoAgenda tipo;
  final String endereco;
  final String codigo;

  /// Ainda precisa ser aceita ou recusada pelo vistoriador (aceite_agenda.dart).
  final bool pendenteAceite;

  const NovidadeAgenda({
    required this.id,
    required this.dia,
    this.inicio = '',
    this.tipo = TipoAgenda.entrada,
    this.endereco = '',
    this.codigo = '',
    this.pendenteAceite = false,
  });

  factory NovidadeAgenda.deItem(AgendaItem a) => NovidadeAgenda(
      id: a.id, dia: a.dia, inicio: a.inicio, tipo: a.tipo, endereco: a.endereco, codigo: a.codigo, pendenteAceite: a.pendenteAceite);
}

/// Puro (testado): lê a resposta de `agenda-app?novidades=1` (mesmo formato da agenda).
List<NovidadeAgenda> lerNovidades(String json) => [for (final a in lerAgenda(json)) NovidadeAgenda.deItem(a)];

/// Estado guardado no aparelho (por usuário).
class EstadoNovidades {
  final String email;
  final Set<String> conhecidos;

  /// Agendamentos com selo "Novo" → quando chegaram.
  final Map<String, DateTime> novos;

  const EstadoNovidades({required this.email, this.conhecidos = const {}, this.novos = const {}});

  Map<String, Object?> paraJson() => {
        'versao': 1,
        'email': email,
        'conhecidos': conhecidos.toList(),
        'novos': {for (final e in novos.entries) e.key: e.value.toUtc().toIso8601String()},
      };

  static EstadoNovidades? deJson(Object? j) {
    if (j is! Map) return null;
    final email = '${j['email'] ?? ''}'.trim().toLowerCase();
    if (email.isEmpty) return null;
    final novos = <String, DateTime>{};
    final n = j['novos'];
    if (n is Map) {
      for (final e in n.entries) {
        final d = DateTime.tryParse('${e.value}');
        if (d != null) novos['${e.key}'] = d;
      }
    }
    final c = j['conhecidos'];
    return EstadoNovidades(email: email, conhecidos: {if (c is List) for (final x in c) '$x'}, novos: novos);
  }
}

/// Quanto tempo o selo "Novo" fica sem o vistoriador abrir a vistoria.
const validadeSeloNovo = Duration(days: 3);
const _maxConhecidos = 500;

/// Puro (testado): compara a lista atual com a última conferência.
/// Devolve o novo estado e o que avisar (o que apareceu desde a última vez).
({EstadoNovidades estado, List<NovidadeAgenda> avisar}) aplicarNovidades(
  EstadoNovidades? anterior,
  String email,
  List<NovidadeAgenda> atuais,
  DateTime agora,
) {
  final eu = email.trim().toLowerCase();
  final ids = {for (final n in atuais) n.id};
  if (anterior == null || anterior.email != eu) {
    // Primeira vez deste usuário no aparelho: só guarda o que já existe.
    return (estado: EstadoNovidades(email: eu, conhecidos: ids), avisar: const <NovidadeAgenda>[]);
  }
  final avisar = [for (final n in atuais) if (!anterior.conhecidos.contains(n.id)) n];
  final novos = <String, DateTime>{
    for (final e in anterior.novos.entries)
      if (ids.contains(e.key) && agora.difference(e.value) < validadeSeloNovo) e.key: e.value,
    for (final n in avisar) n.id: agora,
  };
  // Guarda os atuais e o resto dos antigos até o limite (um agendamento que some e volta não avisa de novo).
  final conhecidos = <String>{...ids, ...anterior.conhecidos.where((c) => !ids.contains(c)).take(_maxConhecidos)};
  return (estado: EstadoNovidades(email: eu, conhecidos: conhecidos, novos: novos), avisar: avisar);
}

/// Puro (testado): corpo da notificação — "Entrada · Rua X, 10 · Hoje 10:30 (RV-2026-00012)";
/// pendente de aceite: "… — toque para aceitar ou recusar".
String textoNovidade(NovidadeAgenda n, {DateTime? hoje}) {
  final quando = [rotuloDia(n.dia, hoje: hoje), horarioDe(n.inicio)].where((s) => s.isNotEmpty).join(' ');
  final partes = [n.tipo.rotulo, if (n.endereco.isNotEmpty) n.endereco, if (quando.isNotEmpty) quando];
  final base = partes.join(' · ') + (n.codigo.isNotEmpty ? ' (${n.codigo})' : '');
  return n.pendenteAceite ? '$base — toque para aceitar ou recusar' : base;
}

/// Puro (testado): título — "Nova vistoria agendada" (pendente de aceite), "Nova vistoria" ou "3 novas vistorias".
String tituloNovidades(int n, {bool pendente = false}) =>
    n == 1 ? (pendente ? 'Nova vistoria agendada' : 'Nova vistoria') : '$n novas vistorias${pendente ? ' agendadas' : ''}';

/// Puro (testado): e-mail de dentro do access_token (JWT) — a tarefa de segundo plano
/// não tem a sessão do Supabase aberta.
String? emailDoToken(String? jwt) {
  final partes = (jwt ?? '').split('.');
  if (partes.length != 3) return null;
  try {
    final j = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))));
    final e = j is Map ? '${j['email'] ?? ''}'.trim().toLowerCase() : '';
    return e.isEmpty ? null : e;
  } catch (_) {
    return null;
  }
}

class NovidadesAgenda {
  NovidadesAgenda._();

  static const _arquivo = 'novidades_agenda.json';
  static const _intervaloMinimo = Duration(minutes: 2);

  /// Muda quando o conjunto de "Novo" muda (a Agenda se redesenha).
  static final versao = ValueNotifier<int>(0);

  /// Vistorias novas que pedem aceite e ainda não foram mostradas no pop-up "Deseja aceitar?" (agenda_page.dart).
  static final paraAceitar = ValueNotifier<List<NovidadeAgenda>>(const []);

  static DateTime? _ultima;
  static Future<int>? _emAndamento;

  /// Confere as novidades e avisa. Devolve quantas chegaram (0 se não deu para falar com o servidor).
  /// [token]: na tarefa de segundo plano, o token salvo no aparelho.
  static Future<int> conferir({http.Client? cliente, Future<String?> Function()? token, bool forcar = false}) {
    final agora = DateTime.now();
    if (!forcar && _ultima != null && agora.difference(_ultima!) < _intervaloMinimo) return Future.value(0);
    return _emAndamento ??= _conferir(cliente: cliente, token: token).whenComplete(() {
      _emAndamento = null;
      _ultima = DateTime.now();
    });
  }

  static Future<int> _conferir({http.Client? cliente, Future<String?> Function()? token}) async {
    try {
      final t = token != null ? await token() : (Sessao.logado ? await Sessao.tokenValido() : null);
      final email = emailDoToken(t) ?? (token == null ? Sessao.email : null);
      if (t == null || email == null) return 0;
      final c = cliente ?? http.Client();
      final List<NovidadeAgenda> atuais;
      try {
        final r = await c.get(Uri.parse('${Sessao.url}/functions/v1/agenda-app?novidades=1'),
            headers: {'Authorization': 'Bearer $t', 'apikey': Sessao.chaveAnon}).timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) return 0;
        atuais = lerNovidades(utf8.decode(r.bodyBytes));
      } finally {
        if (cliente == null) c.close();
      }
      final anterior = await _ler();
      final res = aplicarNovidades(anterior, email, atuais, DateTime.now());
      await _salvar(res.estado);
      if (!mapEquals(anterior?.novos, res.estado.novos)) versao.value++;
      if (res.avisar.isNotEmpty) await _notificar(res.avisar);
      final aceitar = [for (final n in res.avisar) if (n.pendenteAceite) n];
      if (aceitar.isNotEmpty) paraAceitar.value = [...paraAceitar.value, ...aceitar];
      return res.avisar.length;
    } catch (e) {
      debugPrint('NovidadesAgenda: $e');
      return 0;
    }
  }

  /// Agendamentos com o selo "Novo".
  static Future<Set<String>> novos() async {
    final e = await _ler();
    if (e == null || e.email != (Sessao.email ?? '').toLowerCase()) return const {};
    final agora = DateTime.now();
    return {for (final x in e.novos.entries) if (agora.difference(x.value) < validadeSeloNovo) x.key};
  }

  /// O vistoriador abriu (Iniciar): some o selo "Novo".
  static Future<void> visto(String agendaId) async {
    final e = await _ler();
    if (e == null || !e.novos.containsKey(agendaId)) return;
    await _salvar(EstadoNovidades(email: e.email, conhecidos: e.conhecidos, novos: {...e.novos}..remove(agendaId)));
    versao.value++;
  }

  /// Ao sair da conta.
  static Future<void> limpar() async {
    paraAceitar.value = const [];
    try {
      final f = await _arquivoEstado();
      if (await f.exists()) await f.delete();
    } catch (_) {}
    versao.value++;
  }

  static Future<File> _arquivoEstado() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$_arquivo');
  }

  static Future<EstadoNovidades?> _ler() async {
    try {
      final f = await _arquivoEstado();
      if (!await f.exists()) return null;
      return EstadoNovidades.deJson(jsonDecode(await f.readAsString()));
    } catch (_) {
      return null;
    }
  }

  static Future<void> _salvar(EstadoNovidades e) async {
    try {
      final f = await _arquivoEstado();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(e.paraJson()), flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('NovidadesAgenda: não salvou: $e');
    }
  }

  // ---------- notificação local (Android) ----------

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _pronto = false;

  static const _canal = AndroidNotificationDetails(
    'agenda_novas',
    'Novas vistorias',
    channelDescription: 'Aviso quando o sistema manda uma vistoria nova para você',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
  );

  static Future<void> _notificar(List<NovidadeAgenda> lista) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      if (!_pronto) {
        await _plugin.initialize(
          settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        );
        _pronto = true;
      }
      const detalhes = NotificationDetails(android: _canal);
      if (lista.length <= 3) {
        for (final n in lista) {
          await _plugin.show(
            id: n.id.hashCode & 0x7fffffff,
            title: tituloNovidades(1, pendente: n.pendenteAceite),
            body: textoNovidade(n),
            notificationDetails: detalhes,
            payload: n.id,
          );
        }
      } else {
        await _plugin.show(
          id: 0x4e4f5641, // "NOVA"
          title: tituloNovidades(lista.length, pendente: lista.any((n) => n.pendenteAceite)),
          body: lista.take(3).map(textoNovidade).join('\n'),
          notificationDetails: detalhes,
        );
      }
    } catch (e) {
      debugPrint('NovidadesAgenda: sem notificação: $e');
    }
  }
}
