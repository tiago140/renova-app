import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Ditado por voz (reconhecimento do Google no Android) direto no card da descrição.
///
/// Uma vez ligado, fica ouvindo até o vistoriador tocar de novo no microfone:
/// quando o celular encerra um trecho sozinho (pausa, silêncio, tempo), o
/// trecho fica guardado e o app volta a ouvir num trecho novo. Depois de
/// [silencioMaximo] sem ninguém falar, desliga sozinho.
class Ditado {
  Ditado({this.silencioMaximo = const Duration(seconds: 60)});

  final Duration silencioMaximo;
  final _voz = SpeechToText();
  bool _pronto = false;
  bool _ativo = false;
  int _trecho = -1;
  int _falhasSeguidas = 0;

  /// Sem internet (subsolo, área sem sinal): passa a reconhecer no próprio
  /// celular, quando o pacote de português offline está instalado.
  bool _noAparelho = false;
  DateTime _ultimaFala = DateTime.now();
  Timer? _vigia;
  Timer? _reabrir;
  void Function(int trecho, String palavras)? _aoResultado;
  void Function()? _aoParar;

  bool get ouvindo => _ativo;

  /// [aoResultado] recebe, a cada pedaço reconhecido, o número do trecho e as
  /// palavras do trecho até agora (o mesmo trecho chega várias vezes, cada vez
  /// mais completo; um trecho novo nunca substitui o anterior).
  /// [aoParar] avisa quando o ditado terminou (toque, silêncio longo ou erro).
  /// Devolve falso se o celular não tem reconhecimento de voz ou sem permissão.
  Future<bool> iniciar({
    required void Function(int trecho, String palavras) aoResultado,
    required void Function() aoParar,
  }) async {
    if (_ativo) await parar();
    _aoResultado = aoResultado;
    _aoParar = aoParar;
    if (!_pronto) {
      try {
        _pronto = await _voz.initialize(onStatus: _aoStatus, onError: _aoErro);
      } catch (_) {
        _pronto = false;
      }
    }
    if (!_pronto) return false;
    _ativo = true;
    _trecho = -1;
    _falhasSeguidas = 0;
    _noAparelho = false;
    _ultimaFala = DateTime.now();
    _vigia = Timer.periodic(const Duration(seconds: 1), (_) {
      if (DateTime.now().difference(_ultimaFala) >= silencioMaximo) parar();
    });
    await _ouvir();
    return true;
  }

  Future<void> _ouvir() async {
    if (!_ativo || _voz.isListening) return;
    final trecho = ++_trecho;
    try {
      await _voz.listen(
        onResult: (SpeechRecognitionResult r) {
          if (!_ativo) return;
          if (r.recognizedWords.trim().isEmpty) return; // vazio não apaga nem conta como fala
          _ultimaFala = DateTime.now();
          _falhasSeguidas = 0;
          _aoResultado?.call(trecho, r.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          localeId: 'pt_BR',
          partialResults: true,
          listenMode: ListenMode.dictation,
          onDevice: _noAparelho,
          cancelOnError: true,
          autoPunctuation: true,
          pauseFor: const Duration(seconds: 30), // espera: pensar/olhar o item não pode encerrar o ditado
          listenFor: const Duration(minutes: 5),
        ),
      );
    } catch (_) {
      _falhasSeguidas++;
      _voltarAOuvir();
    }
  }

  /// Falhas seguidas do reconhecedor (sobe a espera antes de reabrir).
  int get falhasSeguidas => _falhasSeguidas;

  void _aoStatus(String s) {
    if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) _voltarAOuvir();
  }

  void _aoErro(SpeechRecognitionError e) {
    final msg = e.errorMsg;
    // Caiu a internet: tenta o reconhecimento no próprio celular (sem gastar
    // as tentativas). Se o celular não tem o português offline, cai no aviso abaixo.
    if (!_noAparelho && _erroDeRede(msg)) {
      _noAparelho = true;
      _voltarAOuvir();
      return;
    }
    // Sem permissão / idioma indisponível: não adianta insistir.
    if (msg.contains('permission') || msg.contains('language') || msg.contains('not_supported')) {
      parar();
      return;
    }
    // Silêncio e "não entendi" são normais no meio do ditado: só volta a ouvir. Outras falhas (reconhecedor
    // ocupado, áudio) também não desligam (Tiago, 20/12/2026: só a regra do silêncio desliga); só esperam um
    // pouco mais a cada falha seguida.
    if (msg != 'error_no_match' && msg != 'error_speech_timeout') _falhasSeguidas++;
    _voltarAOuvir();
  }

  static bool _erroDeRede(String msg) =>
      msg == 'error_network' || msg == 'error_network_timeout' || msg == 'error_server' || msg == 'error_server_disconnected';

  /// Ditado está usando o reconhecimento offline do celular.
  bool get semInternet => _noAparelho;

  /// O celular encerrou o trecho sozinho: abre outro, sem apagar o que já foi dito.
  void _voltarAOuvir() {
    if (!_ativo || (_reabrir?.isActive ?? false)) return;
    final espera = Duration(milliseconds: (350 + 250 * _falhasSeguidas).clamp(350, 2000));
    _reabrir = Timer(espera, () {
      if (_ativo && !_voz.isListening) _ouvir();
    });
  }

  /// Desliga o microfone. O que já apareceu na tela fica (vale como confirmado).
  Future<void> parar() async {
    final avisar = _ativo;
    _ativo = false;
    _vigia?.cancel();
    _reabrir?.cancel();
    try {
      await _voz.stop();
    } catch (_) {}
    if (avisar) _aoParar?.call();
  }
}

/// Texto da descrição com o ditado encaixado, e onde o cursor fica (logo
/// depois do que foi ditado).
typedef TextoDitado = ({String texto, int cursor});

/// Junta o que foi ditado ao texto que já existia, SEM apagar nada.
///
/// [textoBase] é o texto de quando o microfone foi ligado; [cursor] é onde
/// entra o ditado (fim do texto, ou onde o cursor estava). Cada trecho
/// confirmado entra em ordem, e o [parcial] (o trecho que está sendo falado)
/// por último. Emendas no padrão das frases do app: depois de um texto
/// terminado sem ponto, começa frase nova ("… em bom estado. Com manchas");
/// entre trechos de uma mesma fala, vírgula ("com manchas, na parte de baixo").
/// [continuando] indica que o primeiro trecho continua uma palavra já no texto
/// (a pessoa digitou no meio da fala): emenda só com espaço.
TextoDitado juntarDitado(String textoBase, int cursor, List<String> segmentosConfirmados, String parcial,
    {bool continuando = false}) {
  final c = cursor.clamp(0, textoBase.length);
  var antes = textoBase.substring(0, c);
  final depois = textoBase.substring(c);
  final falas = [...segmentosConfirmados, parcial].map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  if (falas.isEmpty) return (texto: textoBase, cursor: c);

  final noMeio = depois.trim().isNotEmpty;
  var ditado = '';
  for (final fala in falas) {
    ditado = ditado.isEmpty ? fala : _emendar(ditado, fala, entreTrechos: true);
  }

  String inicio;
  if (antes.trim().isEmpty) {
    inicio = '$antes${_maiusculaInicial(ditado)}';
  } else if (continuando || noMeio) {
    // No meio do texto (ou continuando a mesma fala): só um espaço, sem pontuação nova.
    final sep = RegExp(r'\s$').hasMatch(antes) ? '' : ' ';
    final fimDeFrase = RegExp(r'[.!?]\s*$').hasMatch(antes);
    inicio = '$antes$sep${fimDeFrase ? _maiusculaInicial(ditado) : _minusculaInicial(ditado)}';
  } else {
    antes = antes.trimRight();
    inicio = _emendar(antes, ditado, entreTrechos: false);
  }

  var resto = depois;
  if (resto.isNotEmpty && !RegExp(r'^[\s,.;:!?)]').hasMatch(resto)) resto = ' $resto';
  return (texto: '$inicio$resto', cursor: inicio.length);
}

String _emendar(String a, String b, {required bool entreTrechos}) {
  if (RegExp(r'[.!?]$').hasMatch(a)) return '$a ${_maiusculaInicial(b)}';
  if (RegExp(r'[,;:]$').hasMatch(a)) return '$a ${_minusculaInicial(b)}';
  if (RegExp(r'^[,.;:!?]').hasMatch(b)) return '$a$b';
  return entreTrechos ? '$a, ${_minusculaInicial(b)}' : '$a. ${_maiusculaInicial(b)}';
}

String _maiusculaInicial(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Minúscula na primeira letra, menos em siglas (MDF, PVC…).
String _minusculaInicial(String s) {
  if (s.isEmpty) return s;
  final primeira = s.split(RegExp(r'\s')).first;
  if (primeira.length > 1 && primeira == primeira.toUpperCase()) return s;
  return s[0].toLowerCase() + s.substring(1);
}

/// Uma sessão de ditado (do toque no microfone até parar): guarda o texto de
/// antes, cada trecho reconhecido e o que a pessoa digitou no meio. Sem
/// plugin, para dar para testar.
class SessaoDitado {
  String _base;
  int _cursor;
  bool _continuando = false;
  final _trechos = <int, String>{};

  /// Palavras de cada trecho que já foram para o texto base (a pessoa digitou
  /// enquanto falava); o reconhecedor repete o trecho inteiro, então descontamos.
  final _jaNoTexto = <int, int>{};
  late TextoDitado _atual;

  SessaoDitado(String textoBase, int cursor)
      : _base = textoBase,
        _cursor = cursor.clamp(0, textoBase.length) {
    _atual = (texto: _base, cursor: _cursor);
  }

  String get texto => _atual.texto;
  int get cursor => _atual.cursor;

  /// Chegou mais um pedaço do [trecho] (substitui só esse trecho).
  ///
  /// O reconhecedor do Android pode entregar o resultado final de um trecho já com o trecho SEGUINTE aberto
  /// (depois de uma pausa) e então ele chega com o número errado. Para isso nunca apagar fala já dita:
  /// - resultado vazio não apaga nada;
  /// - resultado que repete o trecho ANTERIOR por inteiro (e talvez mais) atualiza o anterior;
  /// - resultado de OUTRA fala no mesmo número guarda a fala antiga antes de abrir a nova.
  void resultado(int trecho, String palavras) {
    if (palavras.trim().isEmpty) return;
    final anterior = _trechos.keys.where((k) => k < trecho).fold<int?>(null, (a, k) => a == null || k > a ? k : a);
    if (anterior != null && _estende(_trechos[anterior]!, palavras)) {
      _trechos[anterior] = palavras;
      _recalcular();
      return;
    }
    final antigo = _trechos[trecho];
    if (antigo != null && antigo.trim().isNotEmpty && !_continua(antigo, palavras)) {
      (_arquivados[trecho] ??= []).add(antigo);
      _jaNoTexto.remove(trecho);
    }
    _trechos[trecho] = palavras;
    _recalcular();
  }

  /// Falas antigas de um número de trecho que o reconhecedor reutilizou para outra fala (nunca se perdem).
  final _arquivados = <int, List<String>>{};

  static String _norm(String w) => w.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  /// [novo] começa repetindo [antigo] inteiro (mesmas palavras, sem contar maiúscula e pontuação)?
  static bool _estende(String antigo, String novo) {
    final a = _palavras(antigo).map(_norm).where((w) => w.isNotEmpty).toList();
    final b = _palavras(novo).map(_norm).where((w) => w.isNotEmpty).toList();
    if (a.isEmpty || b.length < a.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// [novo] é a mesma fala de [antigo] que ficou mais completa ou foi corrigida? (mesma primeira palavra)
  static bool _continua(String antigo, String novo) {
    String primeira(String t) {
      final p = _palavras(t);
      return p.isEmpty ? '' : p.first.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    }

    final a = primeira(antigo), b = primeira(novo);
    return a.isEmpty || b.isEmpty || a == b;
  }

  /// O texto mudou por fora do ditado (a pessoa digitou ou a IA trocou):
  /// tudo o que está na tela vira a nova base, e o ditado segue de [cursor].
  void recomecar(String texto, int cursor) {
    _continuando = false;
    for (final e in _trechos.entries) {
      final n = _palavras(e.value).length;
      if (n > (_jaNoTexto[e.key] ?? 0)) {
        _jaNoTexto[e.key] = n;
        _continuando = e.key == _ultimo;
      }
    }
    _arquivados.clear(); // o que estava arquivado já está no texto da tela, que vira a nova base
    _base = texto;
    _cursor = cursor.clamp(0, texto.length);
    _atual = (texto: _base, cursor: _cursor);
  }

  int get _ultimo => _trechos.keys.fold(-1, (a, b) => b > a ? b : a);

  void _recalcular() {
    final chaves = _trechos.keys.toList()..sort();
    final falas = [
      for (final k in chaves) ...[
        for (final a in _arquivados[k] ?? const <String>[]) _palavras(a).join(' '),
        _palavras(_trechos[k]!).skip(_jaNoTexto[k] ?? 0).join(' '),
      ],
    ];
    // "continuando" só vale enquanto o primeiro trecho com texto novo for o que foi interrompido.
    final primeiroComTexto = chaves.where((k) => _palavras(_trechos[k]!).length > (_jaNoTexto[k] ?? 0)).firstOrNull;
    final continuando = _continuando && primeiroComTexto != null && _jaNoTexto.containsKey(primeiroComTexto);
    _atual = juntarDitado(_base, _cursor, falas.isEmpty ? const [] : falas.sublist(0, falas.length - 1),
        falas.isEmpty ? '' : falas.last,
        continuando: continuando);
  }

  static List<String> _palavras(String s) => s.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
}
