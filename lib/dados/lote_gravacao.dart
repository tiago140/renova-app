import 'dart:async';

import 'fila_envio.dart' show ErroEnvio;

/// Gravação em lote das linhas de `app_fotos`: várias fotos já enviadas ao
/// Storage esperam uma janela curta (~80 ms) e vão juntas numa única
/// requisição (o servidor aceita lista). Cada foto só é dada como gravada
/// quando o servidor confirmou a linha dela: quem chama espera o resultado.
///
/// Se o lote for recusado pelo servidor (ex.: uma foto com `foto_divergente` ou
/// `foto_ausente` derruba o lote inteiro), cada linha é gravada sozinha, para
/// cada foto ter o seu próprio resultado e o app reenviar do zero só a que
/// divergiu. Falha de rede ou do servidor ocupado não cai para o individual
/// (seria repetir o mesmo problema N vezes): todas esperam e tentam depois.

/// Puro (testável): o lote falhou por recusa do servidor (e não por rede/ocupado/login)?
/// Só nesse caso vale gravar cada linha sozinha.
bool recusadoPeloServidor(Object e) => e is ErroEnvio && e.permanente && !e.semLogin;

class ColetorGravacao {
  /// Grava várias linhas de uma vez (um único pedido ao servidor).
  final Future<void> Function(List<Map<String, Object?>> linhas) gravarLote;

  /// Grava uma linha (o mesmo pedido, com uma linha só).
  final Future<void> Function(Map<String, Object?> linha) gravarUma;

  final Duration janela;
  final int maximo;

  /// Quantos lotes saíram (para os testes e a medição).
  int lotes = 0;

  ColetorGravacao({
    required this.gravarLote,
    required this.gravarUma,
    this.janela = const Duration(milliseconds: 80),
    this.maximo = 20,
  });

  final _fila = <({Map<String, Object?> linha, Completer<void> pronto})>[];
  Timer? _timer;

  /// Entra no próximo lote. Completa quando o servidor confirmou ESTA linha; lança o erro dela se não.
  Future<void> gravar(Map<String, Object?> linha) {
    final c = Completer<void>();
    _fila.add((linha: linha, pronto: c));
    if (_fila.length >= maximo) {
      _timer?.cancel();
      _timer = null;
      unawaited(_descarregar());
    } else {
      _timer ??= Timer(janela, () {
        _timer = null;
        unawaited(_descarregar());
      });
    }
    return c.future;
  }

  Future<void> _descarregar() async {
    if (_fila.isEmpty) return;
    final lote = List.of(_fila);
    _fila.clear();
    lotes++;
    // Mesma foto duas vezes no lote: o servidor recusaria; vale a última.
    final porId = <Object?, Map<String, Object?>>{};
    for (final e in lote) {
      porId[e.linha['id']] = e.linha;
    }
    try {
      if (lote.length == 1) {
        await gravarUma(lote.first.linha);
      } else {
        await gravarLote(porId.values.toList());
      }
      for (final e in lote) {
        e.pronto.complete();
      }
    } catch (erro) {
      if (lote.length == 1 || !recusadoPeloServidor(erro)) {
        for (final e in lote) {
          e.pronto.completeError(erro);
        }
        return;
      }
      // O servidor recusou o lote: cada foto tem o seu resultado.
      await Future.wait([
        for (final e in lote)
          () async {
            try {
              await gravarUma(e.linha);
              e.pronto.complete();
            } catch (err) {
              e.pronto.completeError(err);
            }
          }(),
      ]);
    }
  }
}
