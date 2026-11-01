import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'painel_remoto.dart';
import 'sessao.dart';

/// Visita frustrada (pedido do dono, 01/11/2026): o vistoriador foi e a vistoria não aconteceu
/// (morador ausente, sem acesso, imóvel impedido, cancelada na hora). A Renova cobra a visita,
/// então o app guarda a PROVA: motivo + foto + local (GPS) + horário, tudo automático e obrigatório.
///
/// Sem internet o registro (com a foto) fica numa fila no aparelho e sobe na próxima conexão,
/// com a hora real em que foi registrado. Servidor: `rv_app_frustrada_registrar` (idempotente).

/// Motivos prontos (chave que o servidor entende → texto na tela).
const motivosFrustrada = <String, String>{
  'morador_ausente': 'Inquilino/morador não apareceu ou atrasou',
  'sem_acesso': 'Chave não abre / sem acesso ao imóvel',
  'imovel_impedido': 'Imóvel impedido (obra, ocupado, em uso)',
  'cancelada_na_hora': 'Cancelada na hora pelo cliente',
};

class FrustradaPendente {
  final String agendaId;
  final String motivo;
  final String? obs;
  final String foto; // caminho da cópia no aparelho
  final double? lat;
  final double? lng;
  final DateTime em;

  const FrustradaPendente({required this.agendaId, required this.motivo, this.obs, required this.foto, this.lat, this.lng, required this.em});

  Map<String, Object?> paraJson() => {
        'agenda_id': agendaId,
        'motivo': motivo,
        if (obs != null && obs!.isNotEmpty) 'obs': obs,
        'foto': foto,
        'lat': lat,
        'lng': lng,
        'em': em.toUtc().toIso8601String(),
      };

  static FrustradaPendente? deJson(Object? j) {
    if (j is! Map) return null;
    final id = '${j['agenda_id'] ?? ''}'.trim();
    final motivo = '${j['motivo'] ?? ''}';
    final foto = '${j['foto'] ?? ''}';
    if (id.isEmpty || !motivosFrustrada.containsKey(motivo) || foto.isEmpty) return null;
    return FrustradaPendente(
      agendaId: id,
      motivo: motivo,
      obs: j['obs'] is String && (j['obs'] as String).trim().isNotEmpty ? (j['obs'] as String).trim() : null,
      foto: foto,
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      em: DateTime.tryParse('${j['em'] ?? ''}') ?? DateTime.now(),
    );
  }

  /// Caminho da foto no armazenamento (a regra do servidor exige `frustradas/<agenda_id>/`).
  String get caminhoNuvem => 'frustradas/$agendaId/${em.toUtc().millisecondsSinceEpoch}.jpg';
}

/// Puro (testável): regra de tela — só dá para marcar com motivo e foto.
bool podeRegistrarFrustrada({required String? motivo, required String? foto}) =>
    motivo != null && motivosFrustrada.containsKey(motivo) && foto != null && foto.isNotEmpty;

/// Puro: a última marcação de cada agendamento vale.
List<FrustradaPendente> enfileirarFrustrada(List<FrustradaPendente> fila, FrustradaPendente p) =>
    [for (final x in fila) if (x.agendaId != p.agendaId) x, p];

class VisitaFrustradaApp {
  VisitaFrustradaApp._();

  static const _arquivo = 'frustrada_fila.json';

  /// Muda quando a fila ou as já enviadas mudam (a agenda se redesenha).
  static final versao = ValueNotifier<int>(0);

  /// Agendamentos já marcados como frustrados (enviados ou na fila): o cartão mostra o selo.
  static final Set<String> marcadas = {};

  /// Guarda a prova no aparelho e tenta enviar. Verdadeiro = o painel já recebeu;
  /// falso = ficou na fila (sem internet). Lança [ErroPainel] se o servidor recusou (regra).
  static Future<bool> registrar({
    required String agendaId,
    required String motivo,
    String? obs,
    required String fotoTemporaria,
    double? lat,
    double? lng,
  }) async {
    final foto = await _guardarFoto(agendaId, fotoTemporaria);
    final p = FrustradaPendente(agendaId: agendaId, motivo: motivo, obs: obs, foto: foto, lat: lat, lng: lng, em: DateTime.now());
    await _salvar(enfileirarFrustrada(await _ler(), p));
    marcadas.add(agendaId);
    versao.value++;
    try {
      await _enviar(p);
      await _salvar([for (final x in await _ler()) if (x.agendaId != agendaId) x]);
      await _apagar(foto);
      versao.value++;
      return true;
    } on ErroPainel catch (e) {
      if (e.indisponivel || e.temporario) return false;
      await _salvar([for (final x in await _ler()) if (x.agendaId != agendaId) x]);
      marcadas.remove(agendaId);
      versao.value++;
      rethrow;
    } on _SemInternet {
      return false;
    }
  }

  /// Manda o que ficou na fila (ao abrir/puxar a agenda). Devolve quantas subiram.
  static Future<int> enviarPendentes() async {
    final fila = await _ler();
    for (final p in fila) {
      marcadas.add(p.agendaId);
    }
    if (fila.isEmpty) return 0;
    var n = 0;
    final resto = <FrustradaPendente>[];
    for (final p in fila) {
      try {
        await _enviar(p);
        await _apagar(p.foto);
        n++;
      } on ErroPainel catch (e) {
        if (e.indisponivel || e.temporario) {
          resto.add(p);
        } else {
          debugPrint('VisitaFrustrada: ${p.agendaId} descartada: $e');
          marcadas.remove(p.agendaId);
          await _apagar(p.foto);
        }
      } on _SemInternet {
        resto.add(p);
      }
    }
    if (resto.length != fila.length) {
      await _salvar(resto);
      versao.value++;
    }
    return n;
  }

  static Future<void> limpar() async {
    marcadas.clear();
    try {
      final f = await _arquivoFila();
      if (await f.exists()) await f.delete();
    } catch (_) {}
    versao.value++;
  }

  // ---- envio ----

  static Future<void> _enviar(FrustradaPendente p) async {
    final caminho = p.caminhoNuvem;
    await _subirFoto(caminho, p.foto);
    await PainelRemoto.frustradaRegistrar(
      agendaId: p.agendaId,
      motivo: p.motivo,
      fotoPath: caminho,
      registradaEm: p.em,
      obs: p.obs,
      lat: p.lat,
      lng: p.lng,
    );
  }

  /// Envio simples da foto (sobrescreve: repetir é seguro).
  static Future<void> _subirFoto(String caminho, String arquivo) async {
    final f = File(arquivo);
    if (!await f.exists()) throw const ErroPainel('A foto da visita frustrada não está mais no aparelho.');
    final token = await Sessao.tokenValido();
    if (token == null) throw const _SemInternet();
    final c = http.Client();
    try {
      final r = await c
          .post(
            Uri.parse('${Sessao.url}/storage/v1/object/vistorias/${caminho.split('/').map(Uri.encodeComponent).join('/')}'),
            headers: {'apikey': Sessao.chaveAnon, 'Authorization': 'Bearer $token', 'Content-Type': 'image/jpeg', 'x-upsert': 'true'},
            body: await f.readAsBytes(),
          )
          .timeout(const Duration(minutes: 2));
      if (r.statusCode >= 200 && r.statusCode < 300) return;
      throw erroDoPainel(r.statusCode, utf8.decode(r.bodyBytes));
    } on SocketException {
      throw const _SemInternet();
    } on http.ClientException {
      throw const _SemInternet();
    } on TimeoutException {
      throw const _SemInternet();
    } finally {
      c.close();
    }
  }

  // ---- arquivos ----

  static Future<Directory> _pasta() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}frustradas');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<String> _guardarFoto(String agendaId, String origem) async {
    final d = await _pasta();
    final destino = '${d.path}${Platform.pathSeparator}${agendaId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.jpg';
    await File(origem).copy(destino);
    try {
      await File(origem).delete();
    } catch (_) {}
    return destino;
  }

  static Future<void> _apagar(String arquivo) async {
    try {
      await File(arquivo).delete();
    } catch (_) {}
  }

  static Future<File> _arquivoFila() async {
    final base = await getApplicationSupportDirectory();
    return File('${base.path}${Platform.pathSeparator}$_arquivo');
  }

  static Future<List<FrustradaPendente>> _ler() async {
    try {
      final f = await _arquivoFila();
      if (!await f.exists()) return const [];
      final j = jsonDecode(await f.readAsString());
      if (j is! Map || '${j['email'] ?? ''}' != (Sessao.email ?? '').trim().toLowerCase()) return const [];
      final l = j['fila'];
      return [if (l is List) for (final e in l) ?FrustradaPendente.deJson(e)];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _salvar(List<FrustradaPendente> fila) async {
    try {
      final f = await _arquivoFila();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(
          jsonEncode({'versao': 1, 'email': (Sessao.email ?? '').trim().toLowerCase(), 'fila': [for (final p in fila) p.paraJson()]}),
          flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('VisitaFrustrada: não salvou a fila: $e');
    }
  }
}

class _SemInternet implements Exception {
  const _SemInternet();
}
