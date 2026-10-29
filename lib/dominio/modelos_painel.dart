import 'dart:convert';

/// Item que um ambiente novo já traz, definido pelo painel master.
class ItemModelo {
  final String nome;

  /// Pede as 4 fotos dos cantos (fotos em X).
  final bool cantos;
  final bool subitem;

  const ItemModelo(this.nome, {this.cantos = false, this.subitem = false});
}

enum ModeloAmbiente { painel, vazio }

String rotuloModelo(ModeloAmbiente m) => switch (m) {
      ModeloAmbiente.painel => 'Padrão do painel (Up to Down)',
      ModeloAmbiente.vazio => 'Vazio',
    };

/// Itens e subitens por tipo de ambiente, direcionados pelo painel master.
///
/// O app vem com `assets/modelos_painel.json`; quando o servidor estiver
/// ligado, o painel envia o mesmo formato e substitui este.
class ModelosPainel {
  final List<ItemModelo> _itensPadrao;
  final List<String> _opcionaisPadrao;
  final Map<String, ({List<ItemModelo>? itens, List<String> subitens, List<String> opcionais})> _ambientes;

  ModelosPainel._(this._itensPadrao, this._opcionaisPadrao, this._ambientes);

  factory ModelosPainel.deJson(String texto) {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    List<ItemModelo> itens(List<dynamic> l) => [
          for (final i in l.cast<Map<String, dynamic>>())
            ItemModelo(i['nome'] as String, cantos: (i['cantos'] as bool?) ?? false),
        ];
    List<String> textos(Object? l) => l == null ? const [] : (l as List<dynamic>).cast<String>();
    final ambientes = (j['ambientes'] as Map<String, dynamic>).map((tipo, v) {
      final a = v as Map<String, dynamic>;
      return MapEntry(tipo, (
        itens: a['itens'] == null ? null : itens(a['itens'] as List<dynamic>),
        subitens: textos(a['subitens']),
        opcionais: textos(a['subitens_opcionais']),
      ));
    });
    return ModelosPainel._(itens(j['itens_padrao'] as List<dynamic>), textos(j['subitens_opcionais_padrao']), ambientes);
  }

  List<String> get tiposDeAmbiente => _ambientes.keys.toList()..sort();

  /// Itens principais (ordem Up to Down) do tipo de ambiente. Os subitens não
  /// nascem prontos: o vistoriador pendura cada um no item certo
  /// (Paredes → Planejados; Piso → Vaso sanitário, Sofá).
  List<ItemModelo> itensIniciais(String tipo, ModeloAmbiente modelo) {
    if (modelo == ModeloAmbiente.vazio) return const [];
    return _ambientes[tipo]?.itens ?? _itensPadrao;
  }

  /// Sugestões de subitem para o ambiente: primeiro os mais comuns do tipo
  /// (definidos no painel), depois os opcionais.
  List<String> subitensPara(String nomeAmbiente) {
    final a = _ambientes[_tipoDe(nomeAmbiente)];
    return {...?a?.subitens, ...?a?.opcionais, ..._opcionaisPadrao}.toList();
  }

  /// "Dormitório 2" → "Dormitório".
  String _tipoDe(String nome) {
    if (_ambientes.containsKey(nome)) return nome;
    final semNumero = nome.replaceFirst(RegExp(r' \d+$'), '');
    return semNumero;
  }
}
