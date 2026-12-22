import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'retorno_camera.dart';
import 'sessao.dart';

/// Assinatura do vistoriador (Tiago, 16/11/2026).
///
/// 1. Ele desenha a assinatura UMA vez e aceita o termo ([cadastrar]).
/// 2. Em cada vistoria, assina ao concluir ([registrar]), depois de confirmar o bloqueio do celular (digital, PIN…).
///
/// Tudo funciona sem internet: o cadastro e cada assinatura ficam guardados no celular e sobem quando der
/// ([enviarPendentes], chamado depois que os dados da vistoria sobem). O servidor só aceita a assinatura da própria
/// conta, e só de vistoria dela (backend/supabase/sql/assinatura_desenhada.sql).
class Assinatura {
  Assinatura._();

  /// Versão do termo aceito no cadastro (a mesma de rv_assinatura_termo_versao no servidor).
  static const termoVersao = '2026-11-16';

  static const termo =
      'Autorizo a Renova Vistorias a usar esta assinatura nos laudos das vistorias que eu concluir neste aplicativo. '
      'Ela só é aplicada quando eu mesmo confirmo "Assinar e concluir" em cada vistoria, e cada assinatura fica '
      'registrada com data, hora, local e aparelho. Posso refazer a assinatura quando quiser.';

  static String get _eu => (Sessao.email ?? '').trim().toLowerCase();
  static String get _chaveTem => 'assinatura_tem_$_eu';
  static String get _chaveCadastro => 'assinatura_cadastro_$_eu';
  static String get _chaveFila => 'assinatura_fila_$_eu';

  /// Já tenho assinatura (cadastrada no servidor ou desenhada aqui, esperando subir)?
  ///
  /// Armazenamento do celular sem responder (22/12/2026, REVIST-2026-00513): responde que sim. A assinatura nunca
  /// impede de concluir; se ela ainda não existir, o painel mostra a vistoria sem assinatura do vistoriador.
  static Future<bool> tenho() async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return true;
    }
    if (prefs.getBool(_chaveTem) == true || prefs.getString(_chaveCadastro) != null) return true;
    // Celular novo ou app reinstalado: pergunta ao servidor (sem internet: ainda não tem).
    try {
      if (!Sessao.iniciada || !Sessao.logado) return false;
      final r = await Supabase.instance.client.rpc('rv_assinatura_minha').timeout(const Duration(seconds: 8));
      if (r is Map && r['tem'] == true) {
        await prefs.setBool(_chaveTem, true);
        return true;
      }
    } catch (_) {
      // sem internet ou servidor sem a função: o app pede o desenho e guarda aqui
    }
    return false;
  }

  /// Guarda o desenho ([tracos]: traços com x e y entre 0 e 1) e tenta subir na hora.
  static Future<void> cadastrar(List<List<List<double>>> tracos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveCadastro, jsonEncode({'tracos': tracos, 'termo': termoVersao}));
    await enviarPendentes();
  }

  /// A vistoria [vistoriaId] foi assinada agora. Fica na fila e sobe depois dos dados da vistoria.
  static Future<void> registrar(
    String vistoriaId, {
    required String metodo,
    double? latitude,
    double? longitude,
    String? hash,
  }) async {
    final prefs = await _guardado();
    if (prefs == null) {
      // sem onde guardar agora: fica na memória e sobe com o app aberto (a vistoria já está concluída no banco)
      _naMemoria.add({
        'vistoria': vistoriaId, 'metodo': metodo, 'em': DateTime.now().toUtc().toIso8601String(), //
        'lat': latitude, 'lng': longitude, 'hash': hash,
      });
      return;
    }
    final fila = _lerFila(prefs)..removeWhere((e) => e['vistoria'] == vistoriaId);
    fila.add({
      'vistoria': vistoriaId,
      'metodo': metodo,
      'em': DateTime.now().toUtc().toIso8601String(),
      'lat': latitude,
      'lng': longitude,
      'hash': hash,
    });
    await prefs.setString(_chaveFila, jsonEncode(fila));
  }

  static List<Map<String, Object?>> _lerFila(SharedPreferences prefs) {
    try {
      final bruto = jsonDecode(prefs.getString(_chaveFila) ?? '[]');
      if (bruto is! List) return [];
      return [
        for (final e in bruto)
          if (e is Map) e.map((k, v) => MapEntry('$k', v as Object?)),
      ];
    } catch (_) {
      return [];
    }
  }

  static bool _enviando = false;

  static final List<Map<String, Object?>> _naMemoria = [];

  static Future<SharedPreferences?> _guardado() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  /// Sobe o cadastro (se houver) e as assinaturas da fila. Não lança: o que falhar fica para a próxima.
  static Future<void> enviarPendentes() async {
    if (_enviando || _eu.isEmpty) return;
    _enviando = true;
    try {
      if (!Sessao.iniciada || !Sessao.logado) return;
      final prefs = await SharedPreferences.getInstance();
      final cliente = Supabase.instance.client;
      String aparelho = '';
      try {
        final info = await Aparelho.info();
        aparelho = '${info?['fabricante'] ?? ''} ${info?['modelo'] ?? ''}'.trim();
      } catch (_) {
        // sem os dados do aparelho: segue sem
      }
      final cadastro = prefs.getString(_chaveCadastro);
      if (cadastro != null) {
        final c = jsonDecode(cadastro) as Map;
        await cliente.rpc('rv_assinatura_cadastrar', params: {
          'p_tracos': c['tracos'],
          'p_termo': c['termo'],
          'p_aparelho': aparelho,
        }).timeout(const Duration(seconds: 15));
        await prefs.remove(_chaveCadastro);
        await prefs.setBool(_chaveTem, true);
      }
      final fila = [..._lerFila(prefs), ..._naMemoria];
      _naMemoria.clear();
      if (fila.isEmpty) return;
      await prefs.setString(_chaveFila, jsonEncode(fila));
      final resto = <Map<String, Object?>>[];
      for (final e in fila) {
        try {
          await cliente.rpc('rv_assinar_vistoria', params: {
            'p_vistoria': e['vistoria'],
            'p_metodo': e['metodo'],
            'p_assinado_em': e['em'],
            'p_lat': e['lat'],
            'p_lng': e['lng'],
            'p_aparelho': aparelho,
            'p_hash': e['hash'],
          }).timeout(const Duration(seconds: 15));
        } catch (_) {
          // a vistoria ainda não subiu, ou sem internet: tenta de novo depois
          resto.add(e);
        }
      }
      await prefs.setString(_chaveFila, jsonEncode(resto));
    } catch (_) {
      // fica para a próxima
    } finally {
      _enviando = false;
    }
  }

  /// Confirma o bloqueio do celular (digital, PIN, padrão ou senha). Resposta: 'ok', 'cancelado',
  /// 'semBloqueio' (celular sem bloqueio de tela) ou 'falhou'.
  static Future<String> confirmarBloqueio() => Aparelho.confirmarBloqueio(
        'Assinar a vistoria',
        'Confirme que é você para assinar e concluir.',
      );
}
