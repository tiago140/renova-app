import 'package:supabase_flutter/supabase_flutter.dart';

import 'sessao.dart';

/// Termo de privacidade em vigor que esta conta ainda não aceitou (Tiago, 27/12/2026).
/// O texto e o registro do aceite ficam no servidor (rv_privacidade_*); aqui só se lê e se confirma.
class TermoPrivacidade {
  final String versao, titulo, texto;
  const TermoPrivacidade(this.versao, this.titulo, this.texto);

  static const _tempo = Duration(seconds: 10);

  static TermoPrivacidade? ler(Object? r) {
    if (r is! Map || r['versao'] is! String || r['texto'] is! String) return null;
    return TermoPrivacidade(r['versao'] as String, '${r['titulo'] ?? 'Termo de privacidade'}', r['texto'] as String);
  }

  /// null = nada a aceitar, sem login ou sem internet: nunca segura o trabalho.
  static Future<TermoPrivacidade?> pendente() async {
    if (!Sessao.logado) return null;
    try {
      return ler(await Supabase.instance.client.rpc('rv_privacidade_pendente').timeout(_tempo));
    } catch (_) {
      return null;
    }
  }

  Future<void> aceitar() =>
      Supabase.instance.client.rpc('rv_privacidade_aceitar', params: {'p_versao': versao}).timeout(_tempo);
}
