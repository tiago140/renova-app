import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../dominio/jornada.dart';
import '../dominio/modelos.dart';
import 'banco.dart';
import 'localizacao.dart';
import 'painel_remoto.dart';
import 'preferencias.dart';
import 'relatorio_erros.dart';
import 'sessao.dart';

/// Localização do expediente para o escritório (painel › Operação).
///
/// - Check-in: ao COMEÇAR e ao CONCLUIR uma vistoria da agenda, grava onde o
///   vistoriador estava e a bateria (`rv_app_checkin` → `portal_checkins`).
/// - Posição: enquanto [emExpediente] (da primeira vistoria começada no dia à
///   última concluída, 6h–22h), uma posição a cada 1–2 min (`rv_app_posicoes`),
///   com o nível da bateria. Sem internet, fica numa fila e sobe depois em lote.
/// - Segundo plano (Android): no expediente, um serviço do Android com
///   notificação fixa ("Renova · expediente em andamento") mantém as leituras com
///   o app minimizado/no bolso. Liga com o app na tela quando o expediente começa
///   (com qualquer permissão de localização: "durante o uso" vale para o app
///   minimizado; "o tempo todo" também com o app fechado), desliga quando acaba ou
///   às 22h, e não liga sozinho ao reiniciar o celular.
/// - Tarefa periódica do WorkManager (já usada no envio das fotos): no
///   expediente, manda a última posição conhecida do Android ([posicaoEmSegundoPlano]).
///
/// Fora do expediente nada é lido (LGPD). Ver painel/OPERACAO.md.
class Rastreio extends ChangeNotifier with WidgetsBindingObserver {
  Rastreio._();
  static final instancia = Rastreio._();

  static const _chaveFila = 'rastreio.fila';
  static const _chaveCheckins = 'rastreio.checkins';
  static const chaveExplicacaoMostrada = 'rastreio.explicacao_mostrada';
  static const _tique = Duration(minutes: 1);

  Banco? _banco;
  Timer? _timer;
  bool _ocupado = false;
  PontoGps? _ultimo;
  StreamSubscription<Position>? _fluxo;
  bool _primeiroPlano = true;

  /// Para o Perfil: está compartilhando agora? e quando foi a última posição enviada.
  bool compartilhando = false;
  DateTime? ultimoEnvio;

  /// Para o Perfil: "Localização no expediente: Ativa / Ativa (com o app aberto ou minimizado) / Desligada".
  EstadoLocalizacao estado = EstadoLocalizacao.desligada;

  /// O serviço de segundo plano (notificação fixa) está ligado?
  bool get noFundo => _fluxo != null;

  void iniciar(Banco banco) {
    _banco = banco;
    if (_timer == null) WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(_tique, (_) => tique());
    unawaited(tique());
  }

  void parar() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
    _pararFundo();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _primeiroPlano = state == AppLifecycleState.resumed;
    // Voltou (ex.: das configurações de permissão): confere de novo na hora.
    if (_primeiroPlano) unawaited(tique());
  }

  /// Chamado a cada minuto, a cada leitura do serviço e ao abrir/concluir vistoria.
  Future<void> tique() async {
    final banco = _banco;
    if (banco == null || _ocupado || !Sessao.logado) return;
    _ocupado = true;
    try {
      await _enviarCheckinsPendentes();
      final vistorias = await banco.vistorias();
      final agora = DateTime.now();
      final ativo = emExpediente(vistorias, agora);
      final novoEstado = await lerEstadoLocalizacao();
      if (ativo != compartilhando || novoEstado != estado) {
        compartilhando = ativo;
        estado = novoEstado;
        notifyListeners();
      }
      switch (decidirServicoFundo(expediente: ativo, estado: estado, rodando: noFundo, primeiroPlano: _primeiroPlano)) {
        case AcaoServicoFundo.iniciar:
          _iniciarFundo();
        case AcaoServicoFundo.parar:
          _pararFundo();
        case AcaoServicoFundo.manter:
          break;
      }
      // Com o serviço ligado, as leituras chegam por ele; senão, lê aqui (no
      // máximo uma por minuto, precisão "equilibrada" para poupar bateria).
      final ultimo = _ultimo;
      final podeLer = ultimo == null || agora.toUtc().difference(ultimo.em) >= intervaloMinimoPosicao;
      if (ativo && !noFundo && podeLer) {
        final p = await _lerSemPedir(vistoriaAtual(vistorias), precisao: LocationAccuracy.medium);
        if (p != null) _guardar(p);
      }
      final fila = lerFila(Preferencias.instancia.lerLista(_chaveFila));
      if (deveEnviarFila(
        tamanho: fila.length,
        maisAntigo: fila.isEmpty ? null : fila.first.em,
        agora: agora,
        primeiroPlano: _primeiroPlano,
        expediente: ativo,
      )) {
        await _enviarFila();
      }
    } catch (e) {
      debugPrint('Rastreio: $e');
    } finally {
      _ocupado = false;
    }
  }

  void _guardar(PontoGps p) {
    if (!deveEnviarPosicao(ultimo: _ultimo, novo: p)) return;
    _ultimo = p;
    Preferencias.instancia.gravarLista(_chaveFila, filaComPonto(Preferencias.instancia.lerLista(_chaveFila), p));
  }

  // ---------- Serviço de segundo plano (Android) ----------

  /// Leituras pelo serviço do Android (geolocator), com a notificação fixa.
  /// Precisão "equilibrada" (Wi-Fi/antenas + GPS quando precisa) e uma leitura
  /// por minuto; a regra dos 100 m / 1–2 min fica em [deveEnviarPosicao].
  /// Sem filtro de distância no sistema: parado, o Android não entregaria nada
  /// e o celular dormiria sem mandar o "estou aqui" dos 2 min.
  static LocationSettings configuracaoFundo() => AndroidSettings(
        accuracy: LocationAccuracy.medium,
        distanceFilter: 0,
        intervalDuration: const Duration(minutes: 1),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: tituloNotificacaoExpediente,
          notificationText: textoNotificacaoExpediente,
          notificationChannelName: 'Expediente',
          setOngoing: true,
        ),
      );

  void _iniciarFundo() {
    if (kIsWeb || !Platform.isAndroid || _fluxo != null) return;
    try {
      _fluxo = Geolocator.getPositionStream(locationSettings: configuracaoFundo()).listen(
        _aoReceber,
        onError: (Object e) {
          debugPrint('Rastreio: serviço parou: $e');
          _pararFundo();
        },
        cancelOnError: true,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Rastreio: serviço não ligou: $e');
      _fluxo = null;
    }
  }

  void _pararFundo() {
    final f = _fluxo;
    if (f == null) return;
    _fluxo = null;
    unawaited(f.cancel());
    notifyListeners();
  }

  Future<void> _aoReceber(Position pos) async {
    final banco = _banco;
    if (banco == null) return;
    try {
      final vistorias = await banco.vistorias();
      // Garantia extra (LGPD): leitura fora do expediente é descartada.
      if (!emExpediente(vistorias, DateTime.now())) {
        _pararFundo();
        return;
      }
      final atual = vistoriaAtual(vistorias);
      _guardar(PontoGps(
        latitude: pos.latitude,
        longitude: pos.longitude,
        precisao: pos.accuracy,
        velocidade: pos.speed,
        bateria: await nivelBateria(),
        em: pos.timestamp.toUtc(),
        agendaId: atual?.agendaId,
        vistoriaId: atual?.id,
      ));
    } catch (e) {
      debugPrint('Rastreio: $e');
    }
    unawaited(tique());
  }

  // ---------- Permissão "Permitir o tempo todo" ----------

  /// Lê o estado atual (sem pedir nada).
  static Future<EstadoLocalizacao> lerEstadoLocalizacao() async {
    try {
      final ligado = await Geolocator.isLocationServiceEnabled();
      return estadoDaPermissao(await Geolocator.checkPermission(), gpsLigado: ligado);
    } catch (_) {
      return EstadoLocalizacao.desligada;
    }
  }

  /// Botão "Continuar"/"Corrigir" da tela de explicação: GPS desligado abre as
  /// configurações de localização; sem permissão pede a de uso; com a de uso pede
  /// "o tempo todo" (no Android 11+ o sistema abre a tela de configurações);
  /// negada de vez abre as configurações do app. Recusou o "tempo todo": segue com
  /// o app aberto ou minimizado.
  Future<EstadoLocalizacao> pedirPermissaoFundo() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        await Geolocator.openLocationSettings();
      } else {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.whileInUse) perm = await Geolocator.requestPermission();
        // Android 11+: o pedido não mostra "o tempo todo" (a segunda chamada não faz nada e a tela ficava parada).
        // Quem só tem "durante o uso" vai direto para as configurações do app (Permissões → Localização).
        if (perm == LocationPermission.deniedForever || perm == LocationPermission.whileInUse) await Geolocator.openAppSettings();
      }
    } catch (e) {
      debugPrint('Rastreio: permissão: $e');
    }
    estado = await lerEstadoLocalizacao();
    notifyListeners();
    unawaited(tique());
    return estado;
  }

  /// GPS sem abrir pedido de permissão (o pedido aparece só quando o vistoriador conclui).
  Future<PontoGps?> _lerSemPedir(Vistoria? atual, {LocationAccuracy precisao = LocationAccuracy.high}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.always && perm != LocationPermission.whileInUse) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: precisao, timeLimit: const Duration(seconds: 20)),
      );
      return PontoGps(
        latitude: pos.latitude,
        longitude: pos.longitude,
        precisao: pos.accuracy,
        velocidade: pos.speed,
        bateria: await nivelBateria(),
        em: pos.timestamp.toUtc(),
        agendaId: atual?.agendaId,
        vistoriaId: atual?.id,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _enviarFila() async {
    final fila = lerFila(Preferencias.instancia.lerLista(_chaveFila));
    if (fila.isEmpty) return;
    var enviados = 0;
    var mandou = false; // posição descartada por erro do painel não conta como enviada
    try {
      for (final lote in lotes(fila)) {
        await PainelRemoto.posicoes([for (final p in lote) p.paraJson()]);
        enviados += lote.length;
        mandou = true;
      }
    } on ErroPainel catch (e, pilha) {
      // Função ainda não instalada / sem permissão: descarta para não crescer à toa,
      // mas registra (o painel mostra o GPS só se as posições chegam).
      RelatorioErros.instancia.registrar(e, pilha, origem: 'rastreio');
      if (e.indisponivel || e.mensagem.contains('Só vistoriadores')) enviados = fila.length;
    }
    if (enviados > 0) {
      // A tarefa de segundo plano lê isto para não mandar a posição de novo (ver [posicaoRecente]).
      if (mandou) Preferencias.instancia.gravarTexto(_chaveUltimoEnvio, DateTime.now().toUtc().toIso8601String());
      final resto = Preferencias.instancia.lerLista(_chaveFila);
      Preferencias.instancia.gravarLista(_chaveFila, resto.length > enviados ? resto.sublist(enviados) : const []);
      ultimoEnvio = DateTime.now();
      notifyListeners();
    }
  }

  /// Check-in de início ('inicio') ou conclusão ('fim') de uma vistoria da agenda.
  /// [posicao] já lida (conclusão) evita ler o GPS duas vezes. Nunca trava a tela:
  /// sem GPS, segue sem check-in; sem internet, guarda e manda depois.
  Future<void> checkin(Vistoria v, String tipo, {Posicao? posicao}) async {
    final agenda = v.agendaId;
    if (agenda == null || agenda.isEmpty || !Sessao.logado) return;
    Posicao? p = posicao;
    if (p == null) {
      final lida = await _lerSemPedir(v);
      if (lida != null) p = Posicao(lida.latitude, lida.longitude, lida.precisao ?? 0);
    }
    if (p == null) return;
    final corpo = corpoCheckin(
      agendaId: agenda,
      tipo: tipo,
      latitude: p.latitude,
      longitude: p.longitude,
      precisao: p.precisao,
      bateria: await nivelBateria(),
      em: DateTime.now(),
    );
    try {
      await PainelRemoto.checkin(corpo);
    } on ErroPainel catch (e) {
      // Sem internet / servidor fora: tenta de novo no próximo minuto. Recusado pela regra: desiste.
      if (e.temporario) {
        Preferencias.instancia.gravarLista(_chaveCheckins, [...Preferencias.instancia.lerLista(_chaveCheckins), jsonEncode(corpo)]);
      }
    }
    unawaited(tique());
  }

  Future<void> _enviarCheckinsPendentes() async {
    final pend = Preferencias.instancia.lerLista(_chaveCheckins);
    if (pend.isEmpty) return;
    final restam = <String>[];
    for (final t in pend) {
      try {
        await PainelRemoto.checkin((jsonDecode(t) as Map).cast<String, Object?>());
      } on ErroPainel catch (e) {
        if (e.temporario) restam.add(t);
      } catch (_) {
        // item ilegível: descarta
      }
    }
    Preferencias.instancia.gravarLista(_chaveCheckins, restam);
  }
}

/// O que o geolocator diz → estado do Perfil.
EstadoLocalizacao estadoDaPermissao(LocationPermission p, {required bool gpsLigado}) => estadoLocalizacao(
      gpsLigado: gpsLigado,
      permiteUso: p == LocationPermission.whileInUse || p == LocationPermission.always,
      permiteSempre: p == LocationPermission.always,
    );

/// Nível da bateria (0–100), ou nulo se o celular não informar.
Future<int?> nivelBateria() async {
  try {
    return bateriaValida(await Battery().batteryLevel.timeout(const Duration(seconds: 2)));
  } catch (_) {
    return null;
  }
}

const _chaveUltimoEnvio = 'rastreio.ultimo_envio';

/// Puro: o app mandou a posição há menos de 3 minutos? Aí o rastreio está vivo e a tarefa não precisa repetir. Sem
/// registro, ou registro velho (o rastreio parou), a tarefa manda.
bool posicaoRecente(String ultima, DateTime agora) {
  final em = DateTime.tryParse(ultima);
  return em != null && agora.difference(em).abs() < const Duration(minutes: 3);
}

/// Tarefa periódica do WorkManager (app fechado, a cada ~15 min): no expediente
/// e com "Permitir o tempo todo", manda a última posição conhecida do Android se
/// for recente. Não liga o GPS nem o serviço, não mexe na fila do app (outro
/// processo) e não guarda nada: sem internet, simplesmente não manda. O painel
/// descarta repetidas (mesmo minuto).
Future<void> posicaoEmSegundoPlano(
  Banco banco, {
  required http.Client cliente,
  required Future<String?> Function() token,
}) async {
  if (kIsWeb || !Platform.isAndroid) return;
  try {
    final vistorias = await banco.vistorias();
    final agora = DateTime.now();
    if (!emExpediente(vistorias, agora)) return;
    if (posicaoRecente(Preferencias.instancia.lerTexto(_chaveUltimoEnvio) ?? '', agora)) return;
    if (await Geolocator.checkPermission() != LocationPermission.always) return;
    final pos = await Geolocator.getLastKnownPosition();
    if (pos == null || !ultimaConhecidaServe(pos.timestamp, agora)) return;
    final t = await token();
    if (t == null) return;
    final atual = vistoriaAtual(vistorias);
    final ponto = PontoGps(
      latitude: pos.latitude,
      longitude: pos.longitude,
      precisao: pos.accuracy,
      velocidade: pos.speed,
      bateria: await nivelBateria(),
      em: pos.timestamp.toUtc(),
      agendaId: atual?.agendaId,
      vistoriaId: atual?.id,
    );
    await cliente
        .post(Uri.parse('${Sessao.url}/rest/v1/rpc/rv_app_posicoes'),
            headers: {'apikey': Sessao.chaveAnon, 'Authorization': 'Bearer $t', 'Content-Type': 'application/json'},
            body: jsonEncode({
              'p_pontos': [ponto.paraJson()],
            }))
        .timeout(const Duration(seconds: 20));
  } catch (e) {
    debugPrint('Rastreio (segundo plano): $e');
  }
}
