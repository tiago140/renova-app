import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Medição leve do envio para a nuvem (bytes, duração, kbps, fotos por rodada,
/// falhas), em memória e num arquivinho no celular (`medida_envio.json`). Serve
/// ao painel de gerência (resumo `app_sync_estado`, ver docs/SYNC_ESTADO.md).
/// Nunca atrapalha o envio: qualquer erro de leitura/gravação é ignorado.

/// Puro (testável): velocidade em kbit/s de [bytes] enviados em [duracao]. Zero se não deu para medir.
double kbpsDe(int bytes, Duration duracao) {
  final ms = duracao.inMilliseconds;
  if (bytes <= 0 || ms <= 0) return 0;
  return bytes * 8 / ms; // bits por ms = kbit/s
}

/// Puro (testável): média móvel (EWMA) da velocidade; a primeira medida vira a média.
double mediaMovel(double atual, double nova, {double peso = 0.3}) {
  if (nova <= 0) return atual;
  if (atual <= 0) return nova;
  return atual * (1 - peso) + nova * peso;
}

/// Puro (testável): vale gravar o resumo no servidor agora? No máximo 1x por
/// [intervaloMinimo]; se nada aconteceu, só como "sinal de vida" a cada [batida].
bool deveEnviarResumo(DateTime agora, DateTime? ultimo,
    {required bool houveTrabalho,
    Duration intervaloMinimo = const Duration(minutes: 1),
    Duration batida = const Duration(minutes: 5)}) {
  if (ultimo == null) return true;
  final passou = agora.difference(ultimo);
  if (passou < intervaloMinimo) return false;
  return houveTrabalho || passou >= batida;
}

/// Resultado de uma rodada de envio.
@immutable
class RodadaMedida {
  final int bytes;
  final int fotos;
  final int falhas;
  final Duration duracao;
  const RodadaMedida({required this.bytes, required this.fotos, required this.falhas, required this.duracao});

  double get kbps => kbpsDe(bytes, duracao);

  /// Aconteceu alguma coisa (enviou ou falhou)?
  bool get houveTrabalho => fotos > 0 || bytes > 0 || falhas > 0;
}

class MedidaEnvio {
  MedidaEnvio({this.arquivo});

  /// Medida compartilhada pelo app (o motor usa esta, a não ser que receba outra).
  static final instancia = MedidaEnvio();

  /// Onde guarda (nulo = descobre a pasta do app na primeira gravação; nos testes, passa-se um arquivo).
  File? arquivo;

  /// Identificador estável deste aparelho (gerado uma vez).
  String aparelhoId = '';

  int bytesTotal = 0;
  int fotosTotal = 0;
  int falhasTotal = 0;
  int rodadasTotal = 0;

  /// Velocidade média (kbit/s), média móvel das rodadas que enviaram bytes.
  double kbpsMedio = 0;
  double kbpsUltima = 0;

  DateTime? ultimaRodadaEm;
  DateTime? ultimoSucessoEm;
  DateTime? ultimoResumoEm;
  String? ultimoErro;
  DateTime? ultimoErroEm;

  RodadaMedida? ultimaRodada;

  int _bytesRodada = 0;
  int _fotosRodada = 0;
  int _falhasRodada = 0;
  DateTime? _inicioRodada;

  /// Um envio de foto/vídeo foi confirmado ([bytes] = tudo que subiu por ela).
  void registrarEnvio(int bytes, {int fotos = 1}) {
    _bytesRodada += bytes;
    _fotosRodada += fotos;
    bytesTotal += bytes;
    fotosTotal += fotos;
  }

  /// Falhas de rede seguidas dentro desta janela contam como uma queda só (com 10 fotos em andamento, uma
  /// queda derrubava 10 de uma vez e inflava o número sem perder foto nenhuma).
  static const janelaQueda = Duration(seconds: 20);
  DateTime? _ultimaQueda;

  /// Quando cada falha contada aconteceu (as mais novas por último; no máximo [maxFalhasGuardadas]), para "últimas 24 h".
  final falhasRecentes = <DateTime>[];
  static const maxFalhasGuardadas = 500;

  /// Um envio falhou ([mensagem] = o texto que o vistoriador vê). [rede] = falta de internet: várias seguidas
  /// (dentro de [janelaQueda]) contam uma vez só.
  void registrarFalha(String mensagem, {DateTime? agora, bool rede = false}) {
    final t = agora ?? DateTime.now();
    ultimoErro = mensagem;
    ultimoErroEm = t;
    if (rede) {
      final u = _ultimaQueda;
      _ultimaQueda = t;
      if (u != null && t.difference(u) < janelaQueda) return;
    }
    _falhasRodada++;
    falhasTotal++;
    falhasRecentes.add(t);
    if (falhasRecentes.length > maxFalhasGuardadas) falhasRecentes.removeRange(0, falhasRecentes.length - maxFalhasGuardadas);
  }

  /// Falhas contadas nas últimas 24 horas.
  int falhasNasUltimas24h([DateTime? agora]) {
    final corte = (agora ?? DateTime.now()).subtract(const Duration(hours: 24));
    return falhasRecentes.where((t) => t.isAfter(corte)).length;
  }

  void abrirRodada([DateTime? agora]) {
    _inicioRodada = agora ?? DateTime.now();
    _bytesRodada = 0;
    _fotosRodada = 0;
    _falhasRodada = 0;
  }

  /// Fecha a rodada e atualiza as médias. Nulo se nenhuma rodada estava aberta.
  RodadaMedida? fecharRodada([DateTime? agora]) {
    final inicio = _inicioRodada;
    if (inicio == null) return null;
    _inicioRodada = null;
    final fim = agora ?? DateTime.now();
    final r = RodadaMedida(bytes: _bytesRodada, fotos: _fotosRodada, falhas: _falhasRodada, duracao: fim.difference(inicio));
    ultimaRodada = r;
    ultimaRodadaEm = fim;
    if (r.houveTrabalho) rodadasTotal++;
    if (r.bytes > 0) {
      kbpsUltima = r.kbps;
      kbpsMedio = mediaMovel(kbpsMedio, r.kbps);
    }
    if (r.fotos > 0 && r.falhas == 0) ultimoSucessoEm = fim;
    return r;
  }

  Map<String, Object?> paraJson() => {
        'aparelho_id': aparelhoId,
        'bytes_total': bytesTotal,
        'fotos_total': fotosTotal,
        'falhas_total': falhasTotal,
        'falhas_recentes': [for (final t in falhasRecentes) t.toUtc().toIso8601String()],
        'rodadas_total': rodadasTotal,
        'kbps_medio': kbpsMedio,
        'kbps_ultima': kbpsUltima,
        'ultima_rodada_em': ultimaRodadaEm?.toUtc().toIso8601String(),
        'ultimo_sucesso_em': ultimoSucessoEm?.toUtc().toIso8601String(),
        'ultimo_resumo_em': ultimoResumoEm?.toUtc().toIso8601String(),
        'ultimo_erro': ultimoErro,
        'ultimo_erro_em': ultimoErroEm?.toUtc().toIso8601String(),
      };

  /// Puro (testável): aplica um JSON salvo (campos que faltam ou vêm errados são ignorados).
  void aplicarJson(Object? j) {
    if (j is! Map) return;
    int inteiro(String k) => (j[k] is num) ? (j[k] as num).toInt() : 0;
    double real(String k) => (j[k] is num) ? (j[k] as num).toDouble() : 0;
    DateTime? data(String k) => j[k] is String ? DateTime.tryParse(j[k] as String)?.toLocal() : null;
    if (j['aparelho_id'] is String && (j['aparelho_id'] as String).isNotEmpty) aparelhoId = j['aparelho_id'] as String;
    bytesTotal = max(bytesTotal, inteiro('bytes_total'));
    fotosTotal = max(fotosTotal, inteiro('fotos_total'));
    falhasTotal = max(falhasTotal, inteiro('falhas_total'));
    if (falhasRecentes.isEmpty && j['falhas_recentes'] is List) {
      final corte = DateTime.now().subtract(const Duration(hours: 48));
      for (final x in j['falhas_recentes'] as List) {
        final t = x is String ? DateTime.tryParse(x)?.toLocal() : null;
        if (t != null && t.isAfter(corte)) falhasRecentes.add(t);
      }
    }
    rodadasTotal = max(rodadasTotal, inteiro('rodadas_total'));
    if (kbpsMedio <= 0) kbpsMedio = real('kbps_medio');
    if (kbpsUltima <= 0) kbpsUltima = real('kbps_ultima');
    ultimaRodadaEm ??= data('ultima_rodada_em');
    ultimoSucessoEm ??= data('ultimo_sucesso_em');
    ultimoResumoEm ??= data('ultimo_resumo_em');
    if (ultimoErro == null && j['ultimo_erro'] is String) {
      ultimoErro = j['ultimo_erro'] as String;
      ultimoErroEm = data('ultimo_erro_em');
    }
  }

  Future<File?> _arquivo() async {
    if (arquivo != null) return arquivo;
    try {
      final dir = await getApplicationSupportDirectory();
      return arquivo = File('${dir.path}/medida_envio.json');
    } catch (_) {
      return null;
    }
  }

  /// Lê o que ficou guardado (e cria o id do aparelho, se ainda não há). Nunca lança.
  Future<void> carregar() async {
    try {
      final a = await _arquivo();
      if (a != null && await a.exists()) aplicarJson(jsonDecode(await a.readAsString()));
    } catch (_) {}
    if (aparelhoId.isEmpty) {
      aparelhoId = const Uuid().v4();
      await salvar();
    }
  }

  /// Guarda no celular (arquivo temporário + renomear). Nunca lança.
  Future<void> salvar() async {
    try {
      final a = await _arquivo();
      if (a == null) return;
      final tmp = File('${a.path}.tmp');
      await tmp.writeAsString(jsonEncode(paraJson()), flush: true);
      await tmp.rename(a.path);
    } catch (_) {}
  }
}

/// Puro (testável): a linha de `app_sync_estado` (ver docs/SYNC_ESTADO.md).
/// [rede]: 'wifi', 'movel' ou 'desconhecida'.
Map<String, Object?> linhaSyncEstado({
  required String usuarioId,
  required String email,
  required String aparelhoId,
  required String versaoApp,
  required int fotosPendentes,
  required int dadosPendentes,
  required bool? wifi,
  required MedidaEnvio medida,
  DateTime? agora,
}) {
  String? iso(DateTime? d) => d?.toUtc().toIso8601String();
  return {
    'id': '$usuarioId:$aparelhoId',
    'user_id': usuarioId,
    'email': email,
    'aparelho_id': aparelhoId,
    'versao_app': versaoApp,
    'fotos_pendentes': fotosPendentes,
    'dados_pendentes': dadosPendentes,
    'ultima_sync_em': iso(medida.ultimoSucessoEm),
    'kbps_medio': double.parse(medida.kbpsMedio.toStringAsFixed(1)),
    'kbps_ultima': double.parse(medida.kbpsUltima.toStringAsFixed(1)),
    'rede': switch (wifi) { true => 'wifi', false => 'movel', null => 'desconhecida' },
    'fotos_enviadas_total': medida.fotosTotal,
    'bytes_enviados_total': medida.bytesTotal,
    'falhas_total': medida.falhasTotal,
    'erro_recente': medida.ultimoErro,
    'erro_em': iso(medida.ultimoErroEm),
    'atualizado_em': iso(agora ?? DateTime.now()),
  };
}
