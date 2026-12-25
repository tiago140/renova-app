import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Escolhas do vistoriador que o app lembra entre aberturas (ex.: blocos da
/// tela do item abertos ou fechados). Sem arquivo, valem os padrões.
class Preferencias {
  Preferencias._();
  static final instancia = Preferencias._();

  final Map<String, Object?> _valores = {};
  File? _arquivo;
  Future<void>? _carga;

  /// Pode ser chamado várias vezes: lê o arquivo uma vez só.
  Future<void> carregar() => _carga ??= _ler();

  Future<void> _ler() async {
    try {
      final dir = await getApplicationSupportDirectory();
      _arquivo = File('${dir.path}/preferencias.json');
      if (await _arquivo!.exists()) {
        _valores.addAll((jsonDecode(await _arquivo!.readAsString()) as Map).cast<String, Object?>());
      }
    } catch (_) {
      // Arquivo ilegível: segue com os padrões.
    }
  }

  bool lerBool(String chave, {bool padrao = false}) => _valores[chave] is bool ? _valores[chave] as bool : padrao;

  void gravarBool(String chave, bool valor) => _gravar(chave, valor);

  int lerInt(String chave, {int padrao = 0}) => _valores[chave] is int ? _valores[chave] as int : padrao;

  void gravarInt(String chave, int valor) => _gravar(chave, valor);

  String? lerTexto(String chave) => _valores[chave] is String ? _valores[chave] as String : null;

  void gravarTexto(String chave, String valor) => _gravar(chave, valor);

  List<String> lerLista(String chave) =>
      _valores[chave] is List ? [for (final e in _valores[chave] as List) '$e'] : const [];

  void gravarLista(String chave, List<String> valor) => _gravar(chave, valor);

  /// Grava e espera o arquivo chegar ao disco (para o que não pode se perder se o celular fechar o app logo
  /// em seguida, como a hora de saída para a câmera do celular).
  Future<void> gravarAgora(String chave, Object valor) async {
    _valores[chave] = valor;
    try {
      await _arquivo?.writeAsString(jsonEncode(_valores), flush: true);
    } catch (_) {}
  }

  /// Tira a chave (e espera gravar).
  Future<void> remover(String chave) async {
    if (_valores.remove(chave) == null) return;
    try {
      await _arquivo?.writeAsString(jsonEncode(_valores), flush: true);
    } catch (_) {}
  }

  void _gravar(String chave, Object valor) {
    _valores[chave] = valor;
    _arquivo?.writeAsString(jsonEncode(_valores)).ignore();
  }
}

/// Tema escolhido no Perfil, como no iPhone (Tiago, 25/12/2026). Antes o Android só seguia o celular.
enum TemaApp { aparelho, claro, escuro }

String rotuloTema(TemaApp t) => switch (t) {
      TemaApp.aparelho => 'Auto',
      TemaApp.claro => 'Claro',
      TemaApp.escuro => 'Escuro',
    };

/// Aparência para uso em campo: letras maiores e alto contraste (sol forte).
class Aparencia extends ChangeNotifier {
  Aparencia._();
  static final instancia = Aparencia._();

  static const _letras = 'aparencia.letras';
  static const _contraste = 'aparencia.contraste';
  static const _tema = 'aparencia.tema';

  /// 0 = normal (padrão), 1 = grande, 2 = extra grande. Os mesmos tamanhos do iPhone (Tiago, 24/12/2026).
  int get letras => (Preferencias.instancia._valores[_letras] as int?) ?? 0;
  bool get altoContraste => Preferencias.instancia.lerBool(_contraste);

  double get escala => switch (letras) {
    0 => 1.0,
    2 => 1.25,
    1 => 1.12,
    _ => 1.0,
  };

  /// Sem escolha guardada: segue o celular (como sempre foi no Android).
  TemaApp get tema =>
      TemaApp.values.where((t) => t.name == Preferencias.instancia.lerTexto(_tema)).firstOrNull ?? TemaApp.aparelho;

  set tema(TemaApp t) {
    Preferencias.instancia.gravarTexto(_tema, t.name);
    notifyListeners();
  }

  /// Puro: claro ou escuro que vale agora, dado o do celular.
  bool escuroAgora({required bool celularEscuro}) => switch (tema) {
        TemaApp.aparelho => celularEscuro,
        TemaApp.claro => false,
        TemaApp.escuro => true,
      };

  set letras(int v) {
    Preferencias.instancia._gravar(_letras, v.clamp(0, 2));
    notifyListeners();
  }

  set altoContraste(bool v) {
    Preferencias.instancia.gravarBool(_contraste, v);
    notifyListeners();
  }
}
