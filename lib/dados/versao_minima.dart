// Versão mínima do app (Tiago, 05/12/2026, migração de 07/12): abaixo dela o app não começa vistoria NOVA e pede para
// atualizar. A que já está em andamento termina normalmente. O número fica no servidor (rv_ajustes 'app_versao_minima'),
// lido com internet e guardado para usar sem internet.
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'fila_envio.dart' show ServidorNuvem;
import 'preferencias.dart';
import 'relatorio_erros.dart';
import 'sessao.dart';

class VersaoMinima {
  static const _chave = 'app.versao_minima';

  /// Número deste APK (VERSAO=apk-213 → 213). Em desenvolvimento (sem número), nunca bloqueia.
  static int? get minhaVersao => int.tryParse(RelatorioErros.versao.replaceFirst(RegExp(r'^apk-'), ''));

  static ({int minima, String texto}) get guardada {
    try {
      final m = jsonDecode(Preferencias.instancia.lerTexto(_chave) ?? '{}') as Map;
      return (minima: (m['minima'] as num?)?.toInt() ?? 0, texto: '${m['texto'] ?? ''}');
    } catch (_) {
      return (minima: 0, texto: '');
    }
  }

  /// Lê do servidor (com internet). Falhou: fica a guardada.
  static Future<void> atualizar() async {
    if (!Sessao.logado) return;
    final cliente = http.Client();
    try {
      final r = await ServidorNuvem(cliente: cliente, url: Sessao.url, chaveAnon: Sessao.chaveAnon, token: Sessao.tokenValido)
          .rpc('rv_app_versao_minima', {})
          .timeout(const Duration(seconds: 8));
      if (r is Map) Preferencias.instancia.gravarTexto(_chave, jsonEncode(r));
    } catch (_) {
      // sem internet: segue com a guardada
    } finally {
      cliente.close();
    }
  }

  /// Mensagem para o vistoriador quando este app está abaixo da mínima (nulo = pode seguir).
  static Future<String?> bloqueio() async {
    await atualizar();
    final eu = minhaVersao;
    final g = guardada;
    if (eu == null || g.minima <= 0 || eu >= g.minima) return null;
    return g.texto.isNotEmpty
        ? g.texto
        : 'Este app (versão $eu) está desatualizado. Instale a versão ${g.minima} ou mais nova antes de começar uma vistoria nova. '
            'Peça o app novo ao escritório.';
  }
}
