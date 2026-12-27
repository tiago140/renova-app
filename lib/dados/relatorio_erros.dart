import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'sessao.dart';

/// Relatório automático de erros: todo travamento ou erro inesperado do app
/// fica guardado no celular e sobe para o servidor (tabela app_erros) quando
/// houver internet. Assim o gestor vê o problema sem depender de print.
class RelatorioErros {
  RelatorioErros._();
  static final instancia = RelatorioErros._();

  /// Versão do APK (o CI passa o número da compilação).
  static const versao = String.fromEnvironment('VERSAO', defaultValue: 'dev');

  static const _maxGuardados = 200;
  static const _timeout = Duration(seconds: 15);

  File? _arquivo;
  final _pendentes = <Map<String, Object?>>[];
  bool _enviando = false;
  Timer? _espera;

  /// Última tela/ação, para ajudar a entender o erro.
  String contexto = '';

  /// Erros registrados desde que o app abriu e os mais recentes (para o contador de desempenho).
  int errosNaSessao = 0;
  final recentes = <({DateTime quando, String origem, String texto})>[];

  /// Quantos erros ainda não subiram para o servidor (sem internet).
  int get aguardandoEnvio => _pendentes.length;

  /// Liga a captura. Chamar logo no começo do main.
  Future<void> iniciar() async {
    final anterior = FlutterError.onError;
    FlutterError.onError = (detalhes) {
      anterior?.call(detalhes);
      registrar(detalhes.exception, detalhes.stack, origem: 'flutter');
    };
    PlatformDispatcher.instance.onError = (erro, pilha) {
      registrar(erro, pilha, origem: 'plataforma');
      return true; // não derruba o app
    };
    try {
      final dir = await getApplicationSupportDirectory();
      _arquivo = File('${dir.path}/erros_pendentes.json');
      if (await _arquivo!.exists()) {
        final lista = jsonDecode(await _arquivo!.readAsString());
        if (lista is List) _pendentes.addAll(lista.whereType<Map>().map((m) => m.cast<String, Object?>()));
      }
    } catch (_) {
      // Sem arquivo: segue só com a memória.
    }
    _agendarEnvio();
  }

  /// Registra um erro (também pode ser chamado à mão num catch importante).
  void registrar(Object erro, StackTrace? pilha, {String origem = 'app'}) {
    final registro = montarRegistro(
      erro: erro,
      pilha: pilha,
      origem: origem,
      email: Sessao.email,
      contexto: contexto,
      quando: DateTime.now(),
    );
    errosNaSessao++;
    recentes.insert(0, (quando: DateTime.now(), origem: origem, texto: textoCurtoDoErro(erro)));
    while (recentes.length > 10) {
      recentes.removeLast();
    }
    // Não repete o mesmo erro em sequência (ex.: erro de desenho a cada quadro).
    if (_pendentes.isNotEmpty && _pendentes.last['erro'] == registro['erro']) return;
    _pendentes.add(registro);
    while (_pendentes.length > _maxGuardados) {
      _pendentes.removeAt(0);
    }
    _gravar();
    _agendarEnvio();
  }

  void _gravar() => _arquivo?.writeAsString(jsonEncode(_pendentes)).ignore();

  void _agendarEnvio() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 5), enviar);
  }

  /// Sobe o que estiver guardado; o que falhar fica para a próxima.
  Future<void> enviar() async {
    if (_enviando || _pendentes.isEmpty) return;
    _enviando = true;
    try {
      final lote = List.of(_pendentes.take(20));
      // Primeiro a rota com limite de frequência (api-v1); se ela ainda não existe no servidor ou
      // recusa o lote, cai no envio direto de sempre. Nenhum erro se perde (ver [aposRotaErros]).
      var acao = AcaoErros.manter;
      try {
        final r = await http
            .post(
              Uri.parse('${Sessao.url}/functions/v1/api-v1/v1/erros'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'linhas': lote}),
            )
            .timeout(_timeout);
        acao = aposRotaErros(r.statusCode);
      } catch (_) {
        acao = AcaoErros.manter; // sem internet ou rota fora do ar: tenta de novo depois
      }
      if (acao == AcaoErros.enviarDireto) {
        // `anotarFalha: false`: é este o caminho que registra a falta de token; anotar
        // aqui geraria erro atrás de erro.
        final token = await Sessao.tokenValido(anotarFalha: false);
        final resp = await http
            .post(
              Uri.parse('${Sessao.url}/rest/v1/app_erros'),
              headers: {
                'Content-Type': 'application/json',
                'apikey': Sessao.chaveAnon,
                'Authorization': 'Bearer ${token ?? Sessao.chaveAnon}',
                'Prefer': 'return=minimal',
              },
              body: jsonEncode(lote),
            )
            .timeout(_timeout);
        if (resp.statusCode >= 200 && resp.statusCode < 300) acao = AcaoErros.apagar;
      }
      if (acao == AcaoErros.apagar) {
        _pendentes.removeRange(0, lote.length);
        _gravar();
        if (_pendentes.isNotEmpty) _agendarEnvio();
      }
    } catch (_) {
      // Sem internet: tenta de novo no próximo erro ou na próxima abertura.
    } finally {
      _enviando = false;
    }
  }
}

/// O que fazer com o lote conforme a resposta da rota `POST /v1/erros`.
enum AcaoErros { apagar, enviarDireto, manter }

/// Puro (testável): 200 apaga; 404/405 (rota ainda não publicada), 400 e 413 (lote recusado) seguem
/// pelo envio direto; 429, 5xx e o resto ficam na fila para tentar de novo (nunca contornam o limite).
AcaoErros aposRotaErros(int status) {
  if (status >= 200 && status < 300) return AcaoErros.apagar;
  if (status == 404 || status == 405 || status == 400 || status == 413) return AcaoErros.enviarDireto;
  return AcaoErros.manter;
}

/// Puro (testável): o erro em uma linha curta para mostrar na tela.
String textoCurtoDoErro(Object erro, {int max = 140}) {
  final t = '$erro'.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= max ? t : '${t.substring(0, max - 1)}…';
}

/// Puro (testável): a linha da tabela app_erros, com textos cortados nos limites do servidor.
Map<String, Object?> montarRegistro({
  required Object erro,
  required StackTrace? pilha,
  required String origem,
  required String? email,
  required String contexto,
  required DateTime quando,
}) {
  String cortar(String s, int max) => s.length <= max ? s : s.substring(0, max);
  return {
    'ocorrido_em': quando.toUtc().toIso8601String(),
    'email': email,
    'versao': RelatorioErros.versao,
    'plataforma': kIsWeb ? 'web' : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'aparelho': kIsWeb ? '' : Platform.localHostname,
    'erro': cortar('$erro', 4000),
    'pilha': pilha == null ? null : cortar('$pilha', 12000),
    'contexto': {'origem': origem, if (contexto.isNotEmpty) 'tela': contexto},
  };
}
