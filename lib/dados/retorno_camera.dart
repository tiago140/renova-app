import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../dominio/galeria_camera.dart';
import '../dominio/lentes.dart';
import 'trava_app.dart';

const _canal = MethodChannel('br.com.renovavistoria/retorno_camera');

bool get _android => !kIsWeb && Platform.isAndroid;

Future<T?> _invocar<T>(String metodo, [Map<String, Object?>? args]) async {
  if (!_android) return null;
  try {
    return await _canal.invokeMethod<T>(metodo, args);
  } on PlatformException {
    // Falha nativa não deve travar a vistoria.
    return null;
  } on MissingPluginException {
    // Engine sem o canal (ex.: testes).
    return null;
  }
}

/// Eventos que o Android manda ao Dart (ditado do plano B, foto nova da câmera do celular) e os pedidos do
/// ditado do plano B.
class PonteNativa {
  PonteNativa._();

  static final _ouvintes = <void Function(String evento, Map<String, Object?> dados)>[];
  static bool _ligada = false;

  static void ouvir(void Function(String evento, Map<String, Object?> dados) f) {
    _ouvintes.add(f);
    if (_ligada || !_android) return;
    _ligada = true;
    _canal.setMethodCallHandler((chamada) async {
      final a = chamada.arguments;
      final dados = a is Map ? {for (final e in a.entries) '${e.key}': e.value as Object?} : <String, Object?>{};
      for (final o in List.of(_ouvintes)) {
        try {
          o(chamada.method, dados);
        } catch (_) {}
      }
      return null;
    });
  }

  static Future<bool> ditadoNativoDisponivel() async => await _invocar<bool>('ditadoNativoDisponivel') ?? false;

  /// [ouvir]: o microfone já estava aberto e continua; falso = arma e espera a próxima foto.
  static Future<bool> armarDitadoNativo({bool ouvir = true}) async =>
      await _invocar<bool>('ditadoNativoArmar', {'ouvir': ouvir}) ?? false;

  static Future<void> desarmarDitadoNativo() => _invocar<void>('ditadoNativoDesarmar');
}

/// Bolha "Voltar ao Renova" sobre a câmera do celular (só Android).
///
/// Um serviço nativo mostra a bolha por cima da câmera e uma notificação com
/// a ação "Voltar ao Renova" (funciona mesmo se o celular bloquear a bolha).
/// As duas mostram quantas fotos novas já foram tiradas. NUNCA volta sozinho:
/// o vistoriador tira quantas fotos quiser e volta quando terminar. Quando o
/// app volta para a frente, o serviço é parado aqui mesmo.
class RetornoCamera {
  RetornoCamera._();

  static AppLifecycleListener? _vigia;
  static bool _saiu = false;

  /// Bolha ligada (o vistoriador está na câmera do celular): a volta não trava o app.
  static bool get ativa => _vigia != null;

  /// Chave em `preferencias.json`: o vistoriador recusou a bolha ("Usar sem a bolha"). Vale para o app
  /// inteiro e entre aberturas — a tela do item não pergunta de novo. "Preparar o celular" apaga a chave
  /// quando ele pede a bolha de propósito (regra de 21/12/2026: a pergunta voltava a cada item).
  static const chaveBolhaRecusada = 'bolha_recusada';

  static Future<bool> temPermissao() async => await _invocar<bool>('temPermissao') ?? false;

  /// Abre a tela do sistema "Sobrepor a outros apps" para este app.
  static Future<void> pedirPermissao() => _invocar<void>('pedirPermissao');

  /// Chamar ANTES de abrir a câmera (o Android só deixa iniciar o serviço
  /// com o app em primeiro plano). Sem permissão de sobreposição fica só a
  /// notificação.
  static Future<void> iniciar() async {
    if (!_android) return;
    _saiu = false;
    TravaApp.instancia.saindoParaOutroApp();
    // Na volta do app (bolha, notificação ou "voltar" do sistema) a bolha some.
    _vigia ??= AppLifecycleListener(
      onHide: () => _saiu = true,
      onPause: () => _saiu = true,
      onResume: () {
        if (!_saiu) return;
        _saiu = false;
        parar();
      },
    );
    await _invocar<void>('iniciar');
  }

  /// Espera o serviço ficar no ar (o Android sobe ele logo depois do pedido). Com o serviço no ar e o Renova ainda
  /// na tela, o microfone aberto continua valendo com a câmera do celular na frente. No máximo [limite].
  static Future<bool> esperarServico({Duration limite = const Duration(milliseconds: 700)}) async {
    if (!_android) return false;
    final r = Stopwatch()..start();
    while (r.elapsed < limite) {
      if (await _invocar<bool>('servicoNoAr') ?? false) return true;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    return false;
  }

  static Future<void> parar() async {
    _vigia?.dispose();
    _vigia = null;
    await _invocar<void>('parar');
  }
}

/// Dados do aparelho vindos do Android: memória, núcleos, câmeras traseiras e
/// o estado das liberações da tela "Preparar o celular".
class Aparelho {
  Aparelho._();

  /// Bateria, temperatura e processador agora (nulo fora do Android).
  static Future<Map<String, Object?>?> consumo() async {
    final m = await _invocar<Map<Object?, Object?>>('consumo');
    return m?.map((k, v) => MapEntry('$k', v));
  }

  /// Memória total (bytes), núcleos, fabricante, modelo… (nulo fora do Android).
  static Future<Map<String, Object?>?> info() async {
    final m = await _invocar<Map<Object?, Object?>>('infoAparelho');
    return m?.map((k, v) => MapEntry('$k', v));
  }

  /// Há versão mais nova na Play Store? estado: 'nova', 'em_dia' ou 'sem_play' (instalado por APK, Play fora do ar).
  static Future<({String estado, int versao})> conferirAtualizacao() async {
    final m = await _invocar<Map<Object?, Object?>>('conferirAtualizacao');
    return (estado: '${m?['estado'] ?? 'sem_play'}', versao: (m?['versao'] as num?)?.toInt() ?? 0);
  }

  /// Abre a atualização da Play em tela cheia (baixa, instala e reabre o app). Falso = recusou ou falhou.
  static Future<bool> atualizarPelaPlay() async => await _invocar<bool>('atualizarPelaPlay') ?? false;

  /// Xiaomi / Redmi / POCO (têm liberações extras no MIUI/HyperOS).
  static Future<bool> ehXiaomi() async => (await info())?['xiaomi'] == true;

  /// Estado das liberações verificáveis: chave → liberada (mais 'xiaomi').
  static Future<Map<String, bool>> estadoLiberacoes() async {
    final m = await _invocar<Map<Object?, Object?>>('estadoLiberacoes');
    return {for (final e in (m ?? const {}).entries) '${e.key}': e.value == true};
  }

  /// Apaga da galeria (sem confirmação, se o "Gerenciar mídia" estiver liberado) os ids pedidos.
  /// Devolve os ids que saíram; os outros ficam para o caminho com confirmação do sistema.
  static Future<List<String>> apagarMidias(List<String> ids) async {
    final r = await _invocar<List<Object?>>('apagarMidias', {'ids': ids});
    return [for (final x in r ?? const []) '$x'];
  }

  /// Dos ids pedidos, os que ainda estão na galeria (foto ou vídeo). Fora do Android ou sem resposta: nenhum
  /// (a varredura só não faz nada; nunca apaga às cegas).
  static Future<List<String>> midiasExistentes(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final saida = <String>[];
    // Em lotes (limite de parâmetros da consulta do Android).
    for (var i = 0; i < ids.length; i += 400) {
      final lote = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
      final r = await _invocar<List<Object?>>('midiasExistentes', {'ids': lote});
      saida.addAll([for (final x in r ?? const []) '$x']);
    }
    return saida;
  }

  /// Quantos dos [ids] ainda estão na galeria; nulo = o Android não respondeu (não dá para afirmar que saiu).
  static Future<int?> quantasFicaram(List<String> ids) async =>
      (await _invocar<List<Object?>>('midiasExistentes', {'ids': ids}))?.length;

  /// Fichas da galeria (tamanho, datas, nome, pasta) dos ids pedidos que ainda estão lá. Fora do Android ou
  /// sem resposta: nenhuma (a varredura só não faz nada; nunca apaga às cegas).
  static Future<List<FichaGaleria>> fichasDaGaleria(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final saida = <FichaGaleria>[];
    for (var i = 0; i < ids.length; i += 400) {
      final lote = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
      final r = await _invocar<List<Object?>>('fichasDaGaleria', {'ids': lote});
      for (final x in r ?? const []) {
        if (x is Map) {
          final f = FichaGaleria.deMapa(x);
          if (f != null) saida.add(f);
        }
      }
    }
    return saida;
  }

  /// Pede uma liberação. Resposta: 'liberada', 'negada', 'bloqueada'
  /// (só nas configurações do app), 'aberta' (tela do sistema aberta) ou 'falhou'.
  static Future<String> pedirLiberacao(String chave) async =>
      await _invocar<String>('pedirLiberacao', {'chave': chave}) ?? 'falhou';

  /// Pede o bloqueio do celular (digital, PIN, padrão ou senha) antes de assinar a vistoria. Resposta: 'ok',
  /// 'cancelado', 'semBloqueio' (celular sem bloqueio de tela) ou 'falhou' (também fora do Android).
  static Future<String> confirmarBloqueio(String titulo, String texto) async =>
      await _invocar<String>('confirmarBloqueio', {'titulo': titulo, 'texto': texto}) ?? 'falhou';

  /// Celular tem bloqueio de tela (PIN, padrão, senha ou digital)? Fora do Android: verdadeiro.
  static Future<bool> temBloqueioTela() async {
    if (!_android) return true;
    // Sem resposta do Android (falha rara): não prende o vistoriador fora do app.
    return await _invocar<bool>('temBloqueioTela') ?? true;
  }

  /// Abre a tela do sistema onde se cria o bloqueio de tela.
  static Future<bool> abrirConfigBloqueio() async => await _invocar<bool>('abrirConfigBloqueio') ?? false;

  /// Tela de detalhes do app nas configurações (Permissões, Bateria…).
  static Future<bool> abrirDetalhesApp() async => await _invocar<bool>('abrirDetalhesApp') ?? false;

  // ---------- Grande-angular (0,5 / 0,6) ----------

  static Future<GrandeAngular>? _grande;

  /// Se a câmera traseira libera a grande-angular para apps. Detectado uma vez
  /// e guardado (aparelho.json); as próximas consultas são instantâneas.
  static Future<GrandeAngular> grandeAngular() => _grande ??= _carregarGrande();

  static Future<File?> _arquivo() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}/aparelho.json');
    } catch (_) {
      return null;
    }
  }

  static Future<GrandeAngular> _carregarGrande() async {
    if (!_android) return GrandeAngular.nenhuma;
    final arq = await _arquivo();
    try {
      if (arq != null && await arq.exists()) {
        final mapa = jsonDecode(await arq.readAsString()) as Map;
        final g = mapa['grandeAngular'];
        if (g is Map) return GrandeAngular.deMapa(g);
      }
    } catch (_) {
      // Arquivo estragado: detecta de novo.
    }
    final lista = await _invocar<List<Object?>>('camerasTraseiras');
    if (lista == null) return GrandeAngular.nenhuma; // não guarda: tenta de novo na próxima
    final g = avaliarGrandeAngular([
      for (final c in lista)
        if (c is Map) CameraTraseira.deMapa(c),
    ]);
    await _guardar(arq, g);
    return g;
  }

  static Future<void> _guardar(File? arq, GrandeAngular g) async {
    try {
      await arq?.writeAsString(jsonEncode({'grandeAngular': g.paraMapa()}));
    } catch (_) {}
  }

  /// A câmera do app não conseguiu usar a grande-angular detectada: daqui em
  /// diante o 0,6× vai direto para a câmera do celular.
  static Future<void> marcarSemGrandeAngular() async {
    _grande = Future.value(GrandeAngular.nenhuma);
    await _guardar(await _arquivo(), GrandeAngular.nenhuma);
  }
}
