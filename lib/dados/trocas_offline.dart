// Banco de correções para usar SEM internet (04/12/2026, Tiago). O servidor junta as trocas de
// escrita que a equipe já aprovou (rv_app_trocas: Nova aceita com tipo "escrita" e correções do
// revisor; mínimo 3 usos em 3 vistorias, a mesma troca em >= 80% das vezes, nada com número e,
// nas manuais, nada com negação). O celular baixa a lista com internet (ao abrir e a cada 12 h)
// e o corretor do celular passa a usá-la quando a Nova não está disponível. Custo de IA: zero.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../dominio/redator.dart';
import 'preferencias.dart';
import 'fila_envio.dart' show ServidorNuvem;
import 'sessao.dart';

class TrocasOffline {
  static const _chave = 'nova.trocas_offline';
  static const _chaveEm = 'nova.trocas_offline.em';
  static Timer? _laco;

  /// Liga no main: carrega a lista guardada e atualiza pelo servidor de tempos em tempos.
  static void iniciar() {
    carregarGuardada();
    Timer(const Duration(seconds: 25), () => unawaited(atualizar()));
    _laco ??= Timer.periodic(const Duration(hours: 1), (_) => unawaited(atualizar()));
  }

  static void carregarGuardada() {
    TrocasAprendidas.usar(lerLista(Preferencias.instancia.lerTexto(_chave)));
  }

  /// [[de, para], ...] em JSON → pares.
  static List<(String, String)> lerLista(String? json) {
    if (json == null || json.isEmpty) return const [];
    try {
      final l = jsonDecode(json);
      if (l is! List) return const [];
      return [
        for (final x in l)
          if (x is List && x.length >= 2 && '${x[0]}'.trim().isNotEmpty && '${x[1]}'.trim().isNotEmpty)
            ('${x[0]}'.trim(), '${x[1]}'.trim()),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Baixa a lista (no máximo a cada 12 h). Sem internet ou login: fica a guardada.
  static Future<void> atualizar({bool forcar = false}) async {
    if (!Sessao.logado) return;
    final em = DateTime.tryParse(Preferencias.instancia.lerTexto(_chaveEm) ?? '');
    if (!forcar && em != null && DateTime.now().difference(em) < const Duration(hours: 12)) return;
    final cliente = http.Client();
    try {
      final r = await ServidorNuvem(cliente: cliente, url: Sessao.url, chaveAnon: Sessao.chaveAnon, token: Sessao.tokenValido)
          .rpc('rv_app_trocas_offline', {});
      if (r is! Map || r['trocas'] is! List) return;
      final json = jsonEncode(r['trocas']);
      Preferencias.instancia
        ..gravarTexto(_chave, json)
        ..gravarTexto(_chaveEm, DateTime.now().toIso8601String());
      TrocasAprendidas.usar(lerLista(json));
    } catch (_) {
      // Sem internet: segue com a lista que já tem.
    } finally {
      cliente.close();
    }
  }
}
