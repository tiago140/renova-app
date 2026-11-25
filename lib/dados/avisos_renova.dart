import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'sessao.dart';

/// Aviso da Renova para o vistoriador (Tiago, 25/11/2026): a equipe escreve no painel
/// (Operação › "Enviar aviso") e ele chega aqui como notificação do celular e pop-up no app
/// ("Não esqueça de fotografar as chaves"), com o botão "Entendi".
///
/// - O app pergunta ao servidor (`rv_app_avisos`) ao abrir/voltar para a Agenda, a cada minuto
///   com o app aberto e na tarefa de segundo plano (app fechado, ~15 min; sincronizacao.dart).
/// - Aviso que ainda não foi mostrado neste aparelho vira notificação local; todos os que o
///   vistoriador ainda não marcou como visto ficam em [AvisosRenova.pendentes] (o pop-up lê dali).
/// - "Entendi" avisa o servidor (`rv_app_aviso_visto`); sem internet, fica guardado e vai depois.
/// - Sem FCM: o projeto não tem Firebase configurado.
class AvisoRenova {
  final String id;
  final String titulo;
  final String texto;

  const AvisoRenova({required this.id, required this.titulo, required this.texto});
}

/// Puro (testado): lê a resposta de `rv_app_avisos` — lista de {id, titulo, texto}.
/// Item sem id ou sem texto fica de fora; sem título vira "Aviso da Renova".
List<AvisoRenova> lerAvisos(String corpo) {
  try {
    final j = jsonDecode(corpo);
    if (j is! List) return const [];
    final saida = <AvisoRenova>[];
    for (final x in j) {
      if (x is! Map) continue;
      final id = '${x['id'] ?? ''}'.trim();
      final texto = '${x['texto'] ?? ''}'.trim();
      if (id.isEmpty || texto.isEmpty) continue;
      final titulo = '${x['titulo'] ?? ''}'.trim();
      saida.add(AvisoRenova(id: id, titulo: titulo.isEmpty ? 'Aviso da Renova' : titulo, texto: texto));
    }
    return saida;
  } catch (_) {
    return const [];
  }
}

class AvisosRenova {
  AvisosRenova._();

  static const _arquivo = 'avisos_renova.json';
  static const _intervaloMinimo = Duration(seconds: 45);
  static const _maxGuardados = 200;

  /// Avisos que o vistoriador ainda não marcou como visto (o pop-up do app mostra um por vez).
  static final pendentes = ValueNotifier<List<AvisoRenova>>(const []);

  static DateTime? _ultima;
  static Future<int>? _emAndamento;

  /// Confere os avisos e notifica os novos. Devolve quantos chegaram (0 se não deu para falar com o servidor).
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
      if (t == null) return 0;
      final c = cliente ?? http.Client();
      final List<AvisoRenova> recebidos;
      try {
        final r = await c
            .post(Uri.parse('${Sessao.url}/rest/v1/rpc/rv_app_avisos'), headers: _cabecalhos(t), body: '{}')
            .timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) return 0;
        recebidos = lerAvisos(utf8.decode(r.bodyBytes));
        // "Entendi" dado sem internet: manda agora (o servidor ainda devolveu o aviso).
        final guardado = await _ler();
        for (final a in recebidos) {
          if (guardado.vistos.contains(a.id)) await _enviarVisto(c, t, a.id);
        }
      } finally {
        if (cliente == null) c.close();
      }
      final estado = await _ler();
      final atuais = [for (final a in recebidos) if (!estado.vistos.contains(a.id)) a];
      final novos = [for (final a in atuais) if (!estado.avisados.contains(a.id)) a];
      if (novos.isNotEmpty) {
        await _salvar(_Guardado(avisados: {...estado.avisados, for (final a in novos) a.id}, vistos: estado.vistos));
        await _notificar(novos);
      }
      pendentes.value = atuais;
      return novos.length;
    } catch (e) {
      debugPrint('AvisosRenova: $e');
      return 0;
    }
  }

  /// O vistoriador tocou em "Entendi": some do app na hora e o painel fica sabendo.
  static Future<void> visto(AvisoRenova a) async {
    pendentes.value = [for (final x in pendentes.value) if (x.id != a.id) x];
    try {
      final estado = await _ler();
      await _salvar(_Guardado(avisados: estado.avisados, vistos: {...estado.vistos, a.id}));
      final t = Sessao.logado ? await Sessao.tokenValido() : null;
      if (t == null) return;
      final c = http.Client();
      try {
        await _enviarVisto(c, t, a.id);
      } finally {
        c.close();
      }
    } catch (e) {
      debugPrint('AvisosRenova: visto não enviado: $e');
    }
  }

  /// Ao sair da conta.
  static Future<void> limpar() async {
    pendentes.value = const [];
    try {
      final f = await _arquivoEstado();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Map<String, String> _cabecalhos(String token) =>
      {'Authorization': 'Bearer $token', 'apikey': Sessao.chaveAnon, 'Content-Type': 'application/json'};

  static Future<void> _enviarVisto(http.Client c, String token, String id) async {
    try {
      await c
          .post(Uri.parse('${Sessao.url}/rest/v1/rpc/rv_app_aviso_visto'),
              headers: _cabecalhos(token), body: jsonEncode({'p_id': id}))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      debugPrint('AvisosRenova: visto não enviado: $e');
    }
  }

  // ---------- o que este aparelho já mostrou / já marcou como visto ----------

  static Future<File> _arquivoEstado() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$_arquivo');
  }

  static Future<_Guardado> _ler() async {
    try {
      final f = await _arquivoEstado();
      if (!await f.exists()) return const _Guardado();
      final j = jsonDecode(await f.readAsString());
      if (j is! Map) return const _Guardado();
      final a = j['avisados'];
      final v = j['vistos'];
      return _Guardado(
        avisados: {if (a is List) for (final x in a) '$x'},
        vistos: {if (v is List) for (final x in v) '$x'},
      );
    } catch (_) {
      return const _Guardado();
    }
  }

  static Future<void> _salvar(_Guardado g) async {
    try {
      final f = await _arquivoEstado();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(
          jsonEncode({
            'avisados': _ultimos(g.avisados),
            'vistos': _ultimos(g.vistos),
          }),
          flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('AvisosRenova: não salvou: $e');
    }
  }

  static List<String> _ultimos(Set<String> ids) {
    final l = ids.toList();
    return l.length <= _maxGuardados ? l : l.sublist(l.length - _maxGuardados);
  }

  // ---------- notificação local (Android) ----------

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _pronto = false;

  static const _canal = AndroidNotificationDetails(
    'avisos_renova',
    'Avisos da Renova',
    channelDescription: 'Avisos e lembretes que a Renova manda para os vistoriadores',
    importance: Importance.max,
    priority: Priority.high,
    category: AndroidNotificationCategory.message,
  );

  static Future<void> _notificar(List<AvisoRenova> lista) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      if (!_pronto) {
        await _plugin.initialize(
          settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        );
        _pronto = true;
      }
      const detalhes = NotificationDetails(android: _canal);
      for (final a in lista) {
        await _plugin.show(
          id: a.id.hashCode & 0x7fffffff,
          title: a.titulo,
          body: a.texto,
          notificationDetails: detalhes,
          payload: 'aviso:${a.id}',
        );
      }
    } catch (e) {
      debugPrint('AvisosRenova: sem notificação: $e');
    }
  }
}

/// O que fica guardado no aparelho: avisos já notificados e os que o vistoriador já viu.
class _Guardado {
  final Set<String> avisados;
  final Set<String> vistos;

  const _Guardado({this.avisados = const {}, this.vistos = const {}});
}
