import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'sessao.dart';

/// Alerta de imóvel sem energia, água ou gás (Tiago, 02/12/2026): na hora em que o vistoriador marca o medidor como
/// desligado, o servidor avisa a equipe Renova e a imobiliária (`rv_app_alerta_fornecimento`, um por medidor e por
/// vistoria). Sem internet, o alerta fica guardado no aparelho e sai na próxima tentativa.
class AlertaFornecimento {
  AlertaFornecimento._();
  static const _chave = 'alertas_fornecimento_pendentes';

  static Future<void> disparar({
    required String vistoriaId,
    required String? agendaId,
    required String endereco,
    required String tipoVistoria,
    required String tipo,
    required Map<String, String> estado,
  }) async {
    final p = <String, dynamic>{
      'vistoria_id': vistoriaId,
      'agenda_id': agendaId ?? '',
      'endereco': endereco,
      'tipo_vistoria': tipoVistoria,
      'tipo': tipo,
      'estado': estado,
    };
    if (!await _enviar(p)) await _guardar(p);
    await reenviar();
  }

  /// Tenta de novo os alertas que não saíram (sem internet na hora).
  static Future<void> reenviar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lista = prefs.getStringList(_chave) ?? const [];
      if (lista.isEmpty) return;
      final ficam = <String>[];
      for (final s in lista) {
        final ok = await _enviar((jsonDecode(s) as Map).cast<String, dynamic>());
        if (!ok) ficam.add(s);
      }
      await prefs.setStringList(_chave, ficam);
    } catch (_) {
      // nunca atrapalha a vistoria
    }
  }

  static Future<bool> _enviar(Map<String, dynamic> p) async {
    try {
      if (!Sessao.iniciada || !Sessao.logado) return false;
      await Supabase.instance.client.rpc('rv_app_alerta_fornecimento', params: {'p': p}).timeout(const Duration(seconds: 10));
      return true;
    } on PostgrestException catch (e) {
      // recusado pelo servidor (dados inválidos, sem permissão): não adianta repetir
      return e.code == '22023' || e.code == '42501';
    } catch (_) {
      return false;
    }
  }

  static Future<void> _guardar(Map<String, dynamic> p) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lista = [...(prefs.getStringList(_chave) ?? const <String>[]), jsonEncode(p)];
      await prefs.setStringList(_chave, lista.length > 30 ? lista.sublist(lista.length - 30) : lista);
    } catch (_) {}
  }
}
