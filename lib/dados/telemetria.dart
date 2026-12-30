// Telemetria do app Android em rv_app_desempenho (a mesma tabela que o app do iPhone já usa, pela função
// rv_app_desempenho_registrar). Criada em 20/12/2026 para saber, por modelo de celular, se a câmera libera a
// lente 0,5 (zoom mínimo e câmeras traseiras), o tamanho das fotos e as fotos guardadas com
// alerta para o revisor (escura, vazia, mão, tremida). Nunca trava nada: sem internet ou sem login, guarda até
// [maximoPendentes] medidas na memória e tenta de novo na próxima.
import 'dart:async';

import 'package:http/http.dart' as http;

import 'fila_envio.dart' show ServidorNuvem;
import 'relatorio_erros.dart';
import 'retorno_camera.dart';
import 'sessao.dart';

class Telemetria {
  Telemetria._();
  static final instancia = Telemetria._();

  static const maximoPendentes = 200;

  final _pendentes = <Map<String, Object?>>[];
  bool _enviando = false;
  String? _aparelho;

  /// Junta as medidas de um minuto num envio só: cada envio acorda o rádio do celular (bateria).
  static const juntarPor = Duration(minutes: 1);
  Timer? _depois;

  /// "Samsung SM-A175F" (fabricante + modelo, como o Android informa).
  Future<String> aparelho() async {
    final ja = _aparelho;
    if (ja != null) return ja;
    try {
      final info = await Aparelho.info();
      final txt = '${info?['fabricante'] ?? ''} ${info?['modelo'] ?? ''}'.trim();
      return _aparelho = txt.isEmpty ? 'android' : txt;
    } catch (_) {
      return 'android';
    }
  }

  /// Registra uma medida; o envio sai junto com as do mesmo minuto.
  void anotar(String tipo, {int? ms, String? vistoria, Map<String, Object?>? extra}) {
    _pendentes.add(medida(tipo, ms: ms, vistoria: vistoria, extra: extra));
    if (_pendentes.length > maximoPendentes) _pendentes.removeRange(0, _pendentes.length - maximoPendentes);
    if (!Sessao.logado) return;
    _depois ??= Timer(juntarPor, () {
      _depois = null;
      unawaited(_enviar());
    });
  }

  Future<void> _enviar() async {
    if (_enviando || _pendentes.isEmpty || !Sessao.logado) return;
    _enviando = true;
    final lote = List<Map<String, Object?>>.of(_pendentes);
    final cliente = http.Client();
    try {
      await ServidorNuvem(cliente: cliente, url: Sessao.url, chaveAnon: Sessao.chaveAnon, token: Sessao.tokenValido)
          .rpc('rv_app_desempenho_registrar',
              {'p_aparelho': await aparelho(), 'p_versao': RelatorioErros.versao, 'p_medidas': lote})
          .timeout(const Duration(seconds: 10));
      _pendentes.removeRange(0, lote.length.clamp(0, _pendentes.length));
    } catch (_) {
      // Sem internet: fica para a próxima medida.
    } finally {
      cliente.close();
      _enviando = false;
    }
  }
}

/// Puro (testável): uma medida no formato de rv_app_desempenho_registrar.
Map<String, Object?> medida(String tipo, {int? ms, String? vistoria, Map<String, Object?>? extra, DateTime? em}) => {
      'tipo': tipo,
      'em': (em ?? DateTime.now()).toUtc().toIso8601String(),
      'ms': ?ms,
      'vistoria': ?vistoria,
      'extra': ?extra,
    };
