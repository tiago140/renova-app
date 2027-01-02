import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;

import 'sessao.dart';

/// IA do laudo (servidor Renova no Supabase, função `descrever-item`).
/// - [IaRemota.descrever]: lê as fotos e os campos e escreve a descrição.
/// - [IaRemota.corrigir]: revisa 100% do texto do vistoriador (ortografia,
///   termos oficiais, concordância, pontuação, ordem Renova) sem inventar fatos.
/// - [IaRemota.comparar]: copiloto da saída (saída × entrada, pendências classificadas).
/// Nos dois primeiros modos a resposta traz também defeitos, contagem e avisos do que faltou.
/// A chave da IA fica só no servidor.
class IaRemota {
  /// Configurada no build:
  /// `--dart-define=IA_URL=https://<proj>.supabase.co/functions/v1/descrever-item`
  /// `--dart-define=IA_CHAVE=<anon key>`
  static const _url = String.fromEnvironment('IA_URL');
  static const _chave = String.fromEnvironment('IA_CHAVE');

  /// Máximo de fotos por pedido (o servidor aceita até 8 desde a v4 da função).
  static const maxFotos = 8;

  /// Fotos que valem a pena mandar (painel/CUSTO_IA.md): ✨ Descrever lê 4 (Haiku no
  /// modo econômico); Corrigir confere com 3; o servidor ignora as demais.
  static const maxFotosDescrever = 4;
  static const maxFotosCorrigir = 3;
  // Lado maior em px, JPEG qualidade 75. 1024 px: detalhe para contar tomadas e ver
  // defeitos (itens críticos da comparação). 768 px (econômico): metade dos tokens
  // de imagem, suficiente para descrever, corrigir e comparar itens comuns.
  static const ladoMaior = 1024;
  static const ladoEconomico = 768;
  static const _qualidade = 75;
  // O servidor espera a IA até 50 s; damos folga para o envio das fotos.
  static const _timeout = Duration(seconds: 65);
  // Comparar: o servidor espera a IA até 80 s (até 8 fotos, esforço médio).
  static const _timeoutComparar = Duration(seconds: 95);

  /// Fotos por lado (entrada e saída) no modo comparar.
  static const maxFotosComparar = 4;

  static bool get configurada => _url.isNotEmpty && _chave.isNotEmpty;

  /// Agendamento da vistoria aberta (a tela informa antes de chamar a Nova). O servidor acha por ele a
  /// imobiliária e, se ela tiver padrão de escrita próprio, escreve nesse padrão. Vazio = padrão Renova.
  static String agendaAtual = '';

  /// Garantia da vistoria aberta (fianca, loft, credaluga…): o servidor aplica a regra "tudo novo" na entrada.
  static String garantiaAtual = '';

  /// Função irmã que identifica o item pela foto (mesmo projeto e mesma chave).
  static String get _urlIdentificar => _url.replaceFirst('descrever-item', 'identificar-item');

  /// "Lens": a Nova olha a foto e sugere nome, ficha, marca e modelo do item. O vistoriador confirma.
  static Future<ItemIdentificado> identificar({
    required List<String> fotos,
    String ambiente = '',
    String itemPai = '',
  }) async {
    if (!configurada) throw const ErroIa('Nova não configurada neste aparelho.');
    final f = await _reduzirTodas(fotos, const [], 3, ladoEconomico);
    if (f.fotos.isEmpty) throw const ErroIa('Não consegui ler a foto. Tire outra.');
    final corpo = await _postar(
      {'fotos': f.fotos, if (ambiente.isNotEmpty) 'ambiente': ambiente, if (itemPai.isNotEmpty) 'itemPai': itemPai},
      _timeout,
      url: _urlIdentificar,
    );
    return lerItemIdentificado(corpo);
  }

  static String get _urlLer => _url.replaceFirst('descrever-item', 'ler-foto');

  /// Fala livre: a Nova separa o que foi falado sobre o [ambiente] pelos [itens] (índices na resposta).
  static Future<({Map<int, String> porItem, String sobra, List<String> novos})> separarFala(
      {required String tipoVistoria, required String ambiente, required List<String> itens, required String fala}) async {
    if (!configurada) throw const ErroIa('Nova não configurada neste aparelho.');
    return lerSeparado(await _postar({'tipoVistoria': normalizarTipoVistoriaIa(tipoVistoria), 'ambiente': ambiente, 'itens': itens, 'fala': fala}, _timeout,
        url: _url.replaceFirst('descrever-item', 'separar-fala')), itens);
  }

  /// "Ler pela foto" (03/12/2026): a Nova lê o que o vistoriador teria de digitar. [modo]: 'medidor' (nº e
  /// leitura), 'chaves' (quantidade e descrição) ou 'estado' (uma opção de cada [campos]). Devolve o JSON da
  /// resposta; certeza ('confianca') baixa não deve ser usada. Sempre o modelo barato.
  static Future<Map<String, Object?>> lerFoto({
    required String modo,
    required List<String> fotos,
    String tipoMedidor = '',
    String item = '',
    String ambiente = '',
    List<Map<String, Object>> campos = const [],
  }) async {
    if (!configurada) throw const ErroIa('Nova não configurada neste aparelho.');
    final f = await _reduzirTodas(fotos, const [], 3, ladoMaior);
    if (f.fotos.isEmpty) throw const ErroIa('Não consegui ler a foto.');
    final corpo = await _postar({
      'modo': modo,
      'fotos': f.fotos,
      if (tipoMedidor.isNotEmpty) 'tipoMedidor': tipoMedidor,
      if (item.isNotEmpty) 'item': item,
      if (ambiente.isNotEmpty) 'ambiente': ambiente,
      if (campos.isNotEmpty) 'campos': campos,
    }, _timeout, url: _urlLer);
    final j = jsonDecode(corpo);
    if (j is! Map) throw const ErroIa('Resposta da Nova fora do formato.');
    return j.cast<String, Object?>();
  }

  /// Escreve a descrição do item a partir das fotos e dos campos.
  /// [fichaId] e [camposEsperados] (rótulos dos campos da ficha do item) deixam a
  /// IA avisar o que faltou ("Faltou o estado da luminária."). [legendas] vai na
  /// mesma ordem de [fotos] (ex.: "canto 1", "detalhe: tomada danificada").
  static Future<RespostaIa> descrever({
    required String tipoVistoria,
    required String ambiente,
    required String item,
    int quantidade = 1,
    String material = '',
    String pintura = '',
    String cor = '',
    String estado = '',
    String textoAtual = '',
    Map<String, Object?>? ficha,
    List<String> fotos = const [], // caminhos JPEG no disco
    String fichaId = '',
    List<String> camposEsperados = const [],
    List<String> legendas = const [],
    int lado = ladoEconomico,
  }) async {
    if (!configurada) throw const ErroIa('Nova não configurada neste aparelho (descrição).');
    final f = await _reduzirTodas(fotos, legendas, maxFotosDescrever, lado);
    final corpo = montarRequisicaoIa(
      modo: ModoIa.descrever,
      tipoVistoria: tipoVistoria,
      ambiente: ambiente,
      item: item,
      quantidade: quantidade,
      material: material,
      pintura: pintura,
      cor: cor,
      estado: estado,
      textoAtual: textoAtual,
      ficha: ficha,
      fichaId: fichaId,
      camposEsperados: camposEsperados,
      fotosBase64: f.fotos,
      legendas: f.legendas,
    );
    return _enviar(corpo);
  }

  /// Corrige 100% do [texto] escrito/ditado pelo vistoriador. As [fotos] e a
  /// [ficha] só servem para conferir e contar: divergências voltam em `avisos`.
  /// Alterações de tipo "fato" (ex.: "queimada" → "quebrada", erro do ditado)
  /// NÃO vêm aplicadas no texto: pergunte ao vistoriador e use
  /// [RespostaIa.textoComFatos] com as que ele aceitar.
  static Future<RespostaIa> corrigir({
    required String texto,
    String item = '',
    String ambiente = '',
    String tipoVistoria = 'entrada',
    Map<String, Object?>? ficha,
    List<String> fotos = const [],
    String fichaId = '',
    List<String> camposEsperados = const [],
    List<String> legendas = const [],
    int lado = ladoEconomico,
  }) async {
    if (!configurada) throw const ErroIa('Nova não configurada neste aparelho (correção).');
    if (texto.trim().isEmpty) throw const ErroIa('Escreva o texto antes de pedir a correção.');
    final f = await _reduzirTodas(fotos, legendas, maxFotosCorrigir, lado);
    final corpo = montarRequisicaoIa(
      modo: ModoIa.corrigir,
      tipoVistoria: tipoVistoria,
      ambiente: ambiente,
      item: item,
      textoAtual: texto,
      ficha: ficha,
      fichaId: fichaId,
      camposEsperados: camposEsperados,
      fotosBase64: f.fotos,
      legendas: f.legendas,
    );
    return _enviar(corpo);
  }

  /// Copiloto da SAÍDA: compara o item na saída com a entrada (textos e até
  /// [maxFotosComparar] fotos de cada lado, caminhos JPEG no disco) e devolve a
  /// sugestão do texto da saída (motivo + reparo; vazio se nada mudou) e as
  /// pendências classificadas (dano, desgaste, alteracao, manutencao, faxina)
  /// com o artigo da Lei 8.245/91 e a regra Renova aplicada.
  /// [situacao]: `'igual'` (vistoriador marcou sem alteração), `'alterado'` ou `''`.
  /// Sem fotos, o servidor compara só pelos textos (Haiku, barato); com fotos, Sonnet.
  /// [lado]: lado maior das fotos ([ladoEconomico]; [ladoMaior] nos itens críticos).
  /// [chave]: impressão digital do item (copiloto_regras.hashRevisaoItem) — o servidor
  /// devolve a resposta já paga quando nada mudou.
  static Future<RespostaComparacao> comparar({
    required String ambiente,
    required String item,
    String textoEntrada = '',
    String textoSaida = '',
    String situacao = '',
    List<String> fotosEntrada = const [],
    List<String> fotosSaida = const [],
    List<String> legendasEntrada = const [],
    List<String> legendasSaida = const [],
    int lado = ladoEconomico,
    int maxFotos = maxFotosComparar,
    String chave = '',
  }) async {
    if (!configurada) throw const ErroIa('Nova não configurada neste aparelho (comparação).');
    if (textoEntrada.trim().isEmpty && textoSaida.trim().isEmpty && fotosEntrada.isEmpty && fotosSaida.isEmpty) {
      throw const ErroIa('Sem texto nem fotos da entrada e da saída para comparar.');
    }
    final n = maxFotos.clamp(0, maxFotosComparar);
    final e = await _reduzirTodas(fotosEntrada, legendasEntrada, n, lado);
    final s = await _reduzirTodas(fotosSaida, legendasSaida, n, lado);
    final corpo = montarRequisicaoComparacao(
      ambiente: ambiente,
      item: item,
      textoEntrada: textoEntrada,
      textoSaida: textoSaida,
      situacao: situacao,
      fotosEntradaBase64: e.fotos,
      fotosSaidaBase64: s.fotos,
      legendasEntrada: e.legendas,
      legendasSaida: s.legendas,
      chave: chave,
    );
    return lerRespostaComparacao(await _postar(corpo, e.fotos.isEmpty && s.fotos.isEmpty ? _timeout : _timeoutComparar));
  }

  /// Reduz as fotos (até [max], lado maior [lado]); foto ilegível é pulada junto com a legenda.
  static Future<({List<String> fotos, List<String> legendas})> _reduzirTodas(
      List<String> caminhos, List<String> legendas, [int max = maxFotos, int lado = ladoMaior]) async {
    final fotos = <String>[];
    final leg = <String>[];
    for (var i = 0; i < caminhos.length && fotos.length < max; i++) {
      final b = await _reduzir(caminhos[i], lado);
      if (b == null) continue;
      fotos.add(b);
      leg.add(i < legendas.length ? legendas[i] : '');
    }
    return (fotos: fotos, legendas: leg.any((l) => l.trim().isNotEmpty) ? leg : const <String>[]);
  }

  static Future<RespostaIa> _enviar(Map<String, Object> corpo) async => lerRespostaIa(await _postar(corpo, _timeout));

  /// Envia o pedido e devolve o corpo da resposta 200 (ou lança [ErroIa]).
  static Future<String> _postar(Map<String, Object> corpo, Duration timeout, {String? url}) async {
    final http.Response resp;
    try {
      resp = await http
          .post(
            Uri.parse(url ?? _url),
            headers: {
              'Content-Type': 'application/json',
              // Com login, vai o token do vistoriador (a IA exige usuário logado).
              'Authorization': 'Bearer ${await Sessao.tokenValido() ?? _chave}',
              'apikey': _chave,
            },
            body: jsonEncode(corpo),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const ErroIa('Tempo esgotado: a Nova demorou demais para responder. Tente de novo.');
    } on SocketException {
      throw const ErroIa('Sem internet. A Nova precisa de conexão.');
    } on HandshakeException {
      throw const ErroIa('Conexão segura com o servidor da IA falhou. Confira a data e a hora do aparelho e a internet.');
    } on http.ClientException {
      throw const ErroIa('Não foi possível falar com o servidor da IA. Confira a internet.');
    }

    if (resp.statusCode != 200) throw ErroIa(mensagemErroIa(resp.statusCode, utf8.decode(resp.bodyBytes, allowMalformed: true)));
    return utf8.decode(resp.bodyBytes, allowMalformed: true);
  }

  /// Reduz para ~[alvo] px no lado maior, JPEG qualidade 75. Foto ilegível é pulada.
  /// O plugin escala até o lado MENOR chegar ao valor pedido; por isso calculamos
  /// esse valor a partir das dimensões da foto original (lidas do cabeçalho JPEG).
  /// Não mexe no arquivo guardado (nem no que vai para a nuvem): só no que a IA recebe.
  static Future<String?> _reduzir(String caminho, [int alvo = ladoMaior]) async {
    try {
      final lado = await _ladoMenorAlvo(caminho, alvo);
      final bytes = await FlutterImageCompress.compressWithFile(
        caminho,
        minWidth: lado,
        minHeight: lado,
        quality: _qualidade,
        format: CompressFormat.jpeg,
      );
      return bytes == null ? null : base64Encode(bytes);
    } catch (_) {
      return null;
    }
  }

  static Future<int> _ladoMenorAlvo(String caminho, int alvo) async {
    RandomAccessFile? f;
    try {
      f = await File(caminho).open();
      final cabecalho = await f.read(256 * 1024);
      return ladoMenorParaLadoMaior(dimensoesJpeg(cabecalho), alvo);
    } catch (_) {
      return ladoMenorParaLadoMaior(null, alvo);
    } finally {
      await f?.close();
    }
  }
}

/// Valor de minWidth/minHeight para o plugin deixar o lado maior com [alvo] px.
/// Sem dimensões, supõe foto 4:3 (768 para 1024).
int ladoMenorParaLadoMaior(({int largura, int altura})? d, int alvo) {
  if (d == null || d.largura <= 0 || d.altura <= 0) return (alvo * 3 / 4).round();
  final maior = d.largura > d.altura ? d.largura : d.altura;
  final menor = d.largura > d.altura ? d.altura : d.largura;
  if (maior <= alvo) return menor; // já é pequena: o plugin não amplia
  return (alvo * menor / maior).round().clamp(1, alvo);
}

/// Lê largura × altura do marcador SOF de um JPEG (sem decodificar a imagem).
/// Devolve null se não for JPEG ou se o SOF não estiver nos [bytes] lidos.
({int largura, int altura})? dimensoesJpeg(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  var i = 2;
  while (i + 3 < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final marca = bytes[i + 1];
    if (marca == 0xFF) {
      i++; // preenchimento
      continue;
    }
    if (marca == 0xD8 || marca == 0x01 || (marca >= 0xD0 && marca <= 0xD7)) {
      i += 2; // marcadores sem tamanho
      continue;
    }
    if (marca == 0xD9 || marca == 0xDA) return null; // fim / início dos dados: sem SOF antes
    final tam = (bytes[i + 2] << 8) | bytes[i + 3];
    final ehSof = marca >= 0xC0 && marca <= 0xCF && marca != 0xC4 && marca != 0xC8 && marca != 0xCC;
    if (ehSof) {
      if (i + 8 >= bytes.length) return null;
      final altura = (bytes[i + 5] << 8) | bytes[i + 6];
      final largura = (bytes[i + 7] << 8) | bytes[i + 8];
      return (largura: largura, altura: altura);
    }
    i += 2 + tam;
  }
  return null;
}

enum ModoIa { descrever, corrigir }

/// Uma troca feita pela correção: trecho original → como ficou, e o motivo
/// (ortografia, reconhecimento de voz, termo oficial, concordância, pontuação,
/// clareza, padrão Renova).
///
/// [tipo]:
/// - `'escrita'` (padrão; servidor antigo não manda): não muda fato e já vem
///   aplicada no texto — o app aplica sozinho;
/// - `'fato'`: proposta que muda quantidade, defeito, material, cor, estado,
///   funcionamento ou localização (só erro de reconhecimento de voz, ex.:
///   "queimada" → "quebrada"). NÃO vem aplicada: o app pergunta ao vistoriador.
///   Aqui [de] é o trecho como está no texto devolvido e [para] é a proposta.
class Alteracao {
  final String de;
  final String para;
  final String motivo;
  final String tipo;

  const Alteracao({required this.de, required this.para, required this.motivo, this.tipo = 'escrita'});

  bool get ehFato => tipo == 'fato';
}

/// Defeito encontrado + reparo sugerido (seção "Sugestão de reparos" do laudo).
class DefeitoIa {
  final String descricao; // ex.: "mancha próxima ao rodapé"
  final String reparo; // ex.: "Fazer pintura"

  const DefeitoIa({required this.descricao, required this.reparo});
}

/// Uma linha da contagem de componentes (pelas fotos, pelo texto e pela ficha),
/// separada por estado: 3 tomadas em bom estado + 1 danificada = duas linhas.
class ContagemIa {
  final String componente; // singular, ex.: "tomada"
  final int quantidade;
  final String material; // pode ser ''
  final String estado; // termo oficial ou ''
  final String certeza; // 'alta' | 'media' | 'baixa'
  final String observacao;

  /// Tipo próprio da peça, marca visível, lâmpada e contagens (podem vir vazios).
  final String tipo;
  final String marca;
  final String lampada;
  final int lampadasPorPeca;
  final int queimadas;

  const ContagemIa({
    required this.componente,
    required this.quantidade,
    this.material = '',
    this.estado = '',
    this.certeza = 'media',
    this.observacao = '',
    this.tipo = '',
    this.marca = '',
    this.lampada = '',
    this.lampadasPorPeca = 0,
    this.queimadas = 0,
  });

  bool get certezaBaixa => certeza == 'baixa';
}

class RespostaIa {
  final String texto;
  final List<Alteracao> alteracoes; // só no modo corrigir
  final List<String> citados; // componentes e defeitos que o texto menciona
  final List<String> avisos; // divergências texto × fotos × ficha, o que faltou
  final List<DefeitoIa> defeitos;
  final List<ContagemIa> contagem;

  /// O texto veio no padrão de escrita da imobiliária: o corretor de termos Renova do celular não mexe nele.
  final bool padraoProprio;

  const RespostaIa({
    required this.texto,
    this.alteracoes = const [],
    this.citados = const [],
    this.avisos = const [],
    this.defeitos = const [],
    this.contagem = const [],
    this.padraoProprio = false,
  });

  /// Alterações de escrita (já aplicadas no [texto]).
  List<Alteracao> get alteracoesDeEscrita => [for (final a in alteracoes) if (!a.ehFato) a];

  /// Propostas de fato (não aplicadas): pergunte ao vistoriador.
  List<Alteracao> get propostasDeFato => [for (final a in alteracoes) if (a.ehFato) a];

  /// [texto] com as propostas de fato que o vistoriador [aceitas] aplicadas
  /// (troca a primeira ocorrência de `de` por `para`). Proposta cujo trecho não
  /// está no texto é ignorada.
  String textoComFatos(Iterable<Alteracao> aceitas) {
    var t = texto;
    for (final a in aceitas) {
      if (!a.ehFato || a.de.isEmpty) continue;
      final i = t.indexOf(a.de);
      if (i >= 0) t = t.replaceRange(i, i + a.de.length, a.para);
    }
    return t;
  }
}

class ErroIa implements Exception {
  final String mensagem;

  const ErroIa(this.mensagem);

  @override
  String toString() => mensagem;
}

/// Tipos de vistoria que o servidor entende. Outro valor vira "entrada".
const tiposVistoriaIa = ['entrada', 'saida', 'constatacao', 'revistoria'];

/// "Saída" → "saida", "Constatação" → "constatacao", "re-vistoria" → "revistoria".
String normalizarTipoVistoriaIa(String tipo) {
  const acentos = {'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'é': 'e', 'ê': 'e', 'í': 'i', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ú': 'u', 'ç': 'c'};
  final t = tipo.toLowerCase().split('').map((c) => acentos[c] ?? c).join().replaceAll(RegExp(r'[\s_-]+'), '');
  return tiposVistoriaIa.contains(t) ? t : 'entrada';
}

/// Corpo JSON que a Edge Function `descrever-item` espera.
/// O `modo` vai sempre explícito (o servidor, sem ele, corrige quando há texto).
Map<String, Object> montarRequisicaoIa({
  ModoIa modo = ModoIa.descrever,
  String tipoVistoria = 'entrada',
  String ambiente = '',
  String item = '',
  int quantidade = 1,
  String material = '',
  String pintura = '',
  String cor = '',
  String estado = '',
  String textoAtual = '',
  Map<String, Object?>? ficha,
  String fichaId = '',
  List<String> camposEsperados = const [],
  List<String> fotosBase64 = const [],
  List<String> legendas = const [],
}) {
  final fotos = fotosBase64.take(IaRemota.maxFotos).toList();
  final corpo = <String, Object>{
    'modo': modo.name,
    'tipoVistoria': normalizarTipoVistoriaIa(tipoVistoria),
    'quantidade': quantidade < 1 ? 1 : quantidade,
    'fotos': fotos,
  };
  // Campos vazios não vão: o servidor trata ausência como "não informado".
  void opcional(String chave, String valor) {
    if (valor.trim().isNotEmpty) corpo[chave] = valor.trim();
  }

  opcional('ambiente', ambiente);
  opcional('item', item);
  opcional('material', material);
  opcional('pintura', pintura);
  opcional('cor', cor);
  opcional('estado', estado);
  opcional('textoAtual', textoAtual);
  opcional('fichaId', fichaId);
  opcional('agendaId', IaRemota.agendaAtual);
  opcional('garantia', IaRemota.garantiaAtual);
  final f = ficha == null ? null : limparFicha(ficha);
  if (f != null && f.isNotEmpty) corpo['ficha'] = f;
  final campos = <String>[];
  for (final c in camposEsperados) {
    var r = c.trim();
    if (r.length > 80) r = r.substring(0, 80).trim(); // limite do servidor por rótulo
    if (r.isNotEmpty && !campos.contains(r)) campos.add(r);
  }
  if (campos.isNotEmpty) corpo['camposEsperados'] = campos.take(40).toList();
  final leg = [for (var i = 0; i < fotos.length; i++) i < legendas.length ? legendas[i].trim() : ''];
  if (leg.any((l) => l.isNotEmpty)) corpo['legendas'] = leg;
  return corpo;
}

/// Tira da ficha valores vazios (null, '', listas/mapas vazios) e converte o
/// que não é JSON (enums, datas…) em texto.
Map<String, Object> limparFicha(Map<String, Object?> ficha) {
  Object? limpar(Object? v) {
    if (v == null) return null;
    if (v is String) return v.trim().isEmpty ? null : v.trim();
    if (v is num || v is bool) return v;
    if (v is Map) {
      final m = <String, Object>{};
      v.forEach((k, x) {
        final l = limpar(x);
        if (l != null) m['$k'] = l;
      });
      return m.isEmpty ? null : m;
    }
    if (v is Iterable) {
      final l = v.map(limpar).whereType<Object>().toList();
      return l.isEmpty ? null : l;
    }
    if (v is Enum) return v.name;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  return (limpar(ficha) as Map<String, Object>?) ?? <String, Object>{};
}

/// Lê a resposta 200 do servidor. Lança [ErroIa] se vier fora do formato.
/// Campos novos (alteracoes, tipo, defeitos, contagem) são opcionais: servidor antigo continua valendo.
RespostaIa lerRespostaIa(String corpo) {
  final Object? j;
  try {
    j = jsonDecode(corpo);
  } on FormatException {
    throw const ErroIa('Resposta inválida do servidor da IA.');
  }
  if (j is! Map) throw const ErroIa('Resposta inválida do servidor da IA.');
  final texto = j['texto'];
  if (texto is! String || texto.trim().isEmpty) {
    throw const ErroIa('A Nova não devolveu o texto. Tente de novo.');
  }
  String str(Object? v) => v is String ? v.trim() : '';
  List<String> lista(Object? v) =>
      v is List ? v.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toList() : const [];
  List<Map> objetos(Object? v) => v is List ? v.whereType<Map>().toList() : const [];

  final alteracoes = [
    for (final a in objetos(j['alteracoes']))
      if ((str(a['de']).isNotEmpty || str(a['para']).isNotEmpty) && str(a['de']) != str(a['para']))
        Alteracao(
          de: str(a['de']),
          para: str(a['para']),
          motivo: str(a['motivo']),
          tipo: str(a['tipo']) == 'fato' ? 'fato' : 'escrita',
        ),
  ];
  final defeitos = [
    for (final d in objetos(j['defeitos']))
      if (str(d['descricao']).isNotEmpty) DefeitoIa(descricao: str(d['descricao']), reparo: str(d['reparo'])),
  ];
  int? inteiro(Object? v) => v is num ? v.round() : (v is String ? int.tryParse(v.trim()) : null);
  final contagem = <ContagemIa>[];
  for (final c in objetos(j['contagem'])) {
    final q = inteiro(c['quantidade']);
    if (str(c['componente']).isEmpty || q == null || q < 0) continue;
    final certeza = str(c['certeza']);
    contagem.add(ContagemIa(
      componente: str(c['componente']),
      quantidade: q,
      material: str(c['material']),
      estado: str(c['estado']),
      certeza: const ['alta', 'media', 'baixa'].contains(certeza) ? certeza : 'media',
      observacao: str(c['observacao']),
      tipo: str(c['tipo']),
      marca: str(c['marca']),
      lampada: str(c['lampada']),
      lampadasPorPeca: (inteiro(c['lampadas_por_peca']) ?? 0).clamp(0, 99).toInt(),
      queimadas: (inteiro(c['queimadas']) ?? 0).clamp(0, 999).toInt(),
    ));
  }
  return RespostaIa(
    texto: texto.trim(),
    alteracoes: alteracoes,
    citados: lista(j['citados']),
    avisos: lista(j['avisos']),
    defeitos: defeitos,
    contagem: contagem,
    padraoProprio: j['padraoProprio'] == true,
  );
}

/// Classificações de uma pendência da saída (mesmos nomes do app).
const classificacoesIa = ['dano', 'desgaste', 'alteracao', 'manutencao', 'faxina'];

/// Rótulo em português para a classificação.
String rotuloClassificacaoIa(String c) => switch (c) {
      'dano' => 'Dano (cobrar do locatário)',
      'desgaste' => 'Desgaste natural (não cobra)',
      'alteracao' => 'Alteração do locatário (locador decide)',
      'manutencao' => 'A cargo do locador · estrutura',
      'faxina' => 'Faxina (cobrar do locatário)',
      _ => c,
    };

/// Uma divergência da saída em relação à entrada, já classificada.
class PendenciaIa {
  final String descricao; // ex.: "furo novo na parede da esquerda"
  final String reparo; // ex.: "Fazer pintura" ('' no desgaste)
  final String classificacao; // dano | desgaste | alteracao | manutencao | faxina
  final String certeza; // alta | media | baixa
  final String artigo; // ex.: "Lei 8.245/91, art. 23, III e V"
  final String regra; // regra Renova aplicada
  final int fotoSaida; // índice da foto da saída que mostra; -1 se nenhuma

  const PendenciaIa({
    required this.descricao,
    this.reparo = '',
    this.classificacao = 'dano',
    this.certeza = 'media',
    this.artigo = '',
    this.regra = '',
    this.fotoSaida = -1,
  });

  String get rotuloClassificacao => rotuloClassificacaoIa(classificacao);

  /// Dano e faxina são cobrados do locatário.
  bool get cobraLocatario => classificacao == 'dano' || classificacao == 'faxina';

  /// Alteração do locatário: o locador decide ("Verificar").
  bool get verificar => classificacao == 'alteracao';
}

class RespostaComparacao {
  final String texto; // sugestão do texto da saída; '' se nada mudou
  final List<PendenciaIa> pendencias;
  final List<String> avisos;

  /// Modelo que respondeu (ex.: claude-haiku-5-5), '' se o servidor não disse.
  final String modelo;

  /// Veio do cache do servidor (nada foi pago).
  final bool reaproveitado;

  const RespostaComparacao({this.texto = '', this.pendencias = const [], this.avisos = const [], this.modelo = '', this.reaproveitado = false});

  bool get semDivergencias => texto.isEmpty && pendencias.every((p) => p.classificacao == 'desgaste');
}

/// "Igual"/"sem alteração" → 'igual'; "Alterado"/"com alteração" → 'alterado'; outro → ''.
String normalizarSituacaoIa(String s) {
  final t = s.trim().toLowerCase().replaceAll('ç', 'c').replaceAll('ã', 'a').replaceAll(RegExp(r'[\s_-]+'), '');
  if (t == 'igual' || t == 'semalteracao') return 'igual';
  if (t == 'alterado' || t == 'alterada' || t == 'comalteracao') return 'alterado';
  return '';
}

/// Corpo JSON do modo `comparar` da função `descrever-item`.
Map<String, Object> montarRequisicaoComparacao({
  required String ambiente,
  required String item,
  String textoEntrada = '',
  String textoSaida = '',
  String situacao = '',
  List<String> fotosEntradaBase64 = const [],
  List<String> fotosSaidaBase64 = const [],
  List<String> legendasEntrada = const [],
  List<String> legendasSaida = const [],
  String chave = '',
}) {
  final fe = fotosEntradaBase64.take(IaRemota.maxFotosComparar).toList();
  final fs = fotosSaidaBase64.take(IaRemota.maxFotosComparar).toList();
  final corpo = <String, Object>{
    'modo': 'comparar',
    'ambiente': ambiente.trim(),
    'item': item.trim(),
    'fotosEntrada': fe,
    'fotosSaida': fs,
  };
  if (textoEntrada.trim().isNotEmpty) corpo['textoEntrada'] = textoEntrada.trim();
  if (textoSaida.trim().isNotEmpty) corpo['textoSaida'] = textoSaida.trim();
  final sit = normalizarSituacaoIa(situacao);
  if (sit.isNotEmpty) corpo['situacao'] = sit;
  // Cache no servidor (só hex de SHA-256; servidor antigo ignora o campo).
  if (RegExp(r'^[0-9a-f]{32,64}$').hasMatch(chave)) corpo['chave'] = chave;
  List<String> alinhar(List<String> leg, int n) => [for (var i = 0; i < n; i++) i < leg.length ? leg[i].trim() : ''];
  final le = alinhar(legendasEntrada, fe.length);
  final ls = alinhar(legendasSaida, fs.length);
  if (le.any((l) => l.isNotEmpty)) corpo['legendasEntrada'] = le;
  if (ls.any((l) => l.isNotEmpty)) corpo['legendasSaida'] = ls;
  return corpo;
}

/// Lê a resposta 200 do modo comparar. Tolerante: campos ausentes viram vazios;
/// classificação desconhecida vira 'dano', certeza desconhecida vira 'media'.
RespostaComparacao lerRespostaComparacao(String corpo) {
  final Object? j;
  try {
    j = jsonDecode(corpo);
  } on FormatException {
    throw const ErroIa('Resposta inválida do servidor da IA.');
  }
  if (j is! Map || (j['texto'] is! String && j['pendencias'] is! List)) {
    throw const ErroIa('Resposta inválida do servidor da IA.');
  }
  String str(Object? v) => v is String ? v.trim() : '';
  final pendencias = <PendenciaIa>[];
  for (final p in (j['pendencias'] is List ? j['pendencias'] as List : const []).whereType<Map>()) {
    if (str(p['descricao']).isEmpty) continue;
    final c = str(p['classificacao']).toLowerCase();
    final certeza = str(p['certeza']);
    final f = p['fotoSaida'];
    pendencias.add(PendenciaIa(
      descricao: str(p['descricao']),
      reparo: str(p['reparo']),
      classificacao: classificacoesIa.contains(c) ? c : 'dano',
      certeza: const ['alta', 'media', 'baixa'].contains(certeza) ? certeza : 'media',
      artigo: str(p['artigo']),
      regra: str(p['regra']),
      fotoSaida: f is num && f >= 0 ? f.round() : -1,
    ));
  }
  final avisos = j['avisos'] is List
      ? (j['avisos'] as List).whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
      : const <String>[];
  return RespostaComparacao(
    texto: str(j['texto']),
    pendencias: pendencias,
    avisos: avisos,
    modelo: str(j['modelo']),
    reaproveitado: j['reaproveitado'] == true,
  );
}

/// Mensagem para o vistoriador quando o servidor responde com erro HTTP.
/// Usa a mensagem do servidor (`{"erro": "..."}`) quando houver, sempre com o código.
String mensagemErroIa(int status, String corpo) {
  String? doServidor;
  try {
    final j = jsonDecode(corpo);
    if (j is Map) {
      // Edge Function devolve "erro"; o gateway do Supabase às vezes devolve "msg"/"message".
      for (final k in const ['erro', 'msg', 'message']) {
        final v = j[k];
        if (v is String && v.trim().isNotEmpty) {
          doServidor = v.trim();
          break;
        }
      }
    }
  } catch (_) {}
  if (doServidor != null) return '$doServidor (erro $status)';
  return switch (status) {
    400 => 'O servidor da IA recusou o pedido (erro 400).',
    401 || 403 => 'Acesso negado ao servidor da IA (erro $status). Confira a configuração do app.',
    404 => 'Servidor da IA não encontrado (erro 404). Confira o endereço configurado no app.',
    408 || 504 => 'Tempo esgotado no servidor da IA (erro $status). Tente de novo.',
    429 || 503 => 'Servidor da IA ocupado (erro $status). Aguarde alguns segundos e tente de novo.',
    _ when status >= 500 => 'Servidor da IA com problema (erro $status). Tente de novo.',
    _ => 'Resposta inesperada do servidor da IA (erro $status).',
  };
}


/// Resposta do "Lens": o que a Nova acha que o item é.
class ItemIdentificado {
  final String nome;

  /// Id da ficha do app (eletrodomestico, moveis…); 'generica' se nenhuma serviu.
  final String familia;
  final String marca;
  final String modelo;

  /// teto, parede, piso, janela, porta, bancada ou outro.
  final String onde;

  /// alta, media ou baixa. Com 'baixa' o app só sugere; o vistoriador decide.
  final String confianca;
  final String observacao;

  const ItemIdentificado({
    required this.nome,
    this.familia = 'generica',
    this.marca = '',
    this.modelo = '',
    this.onde = 'outro',
    this.confianca = 'baixa',
    this.observacao = '',
  });
}

ItemIdentificado lerItemIdentificado(String corpo) {
  final Object? j;
  try {
    j = jsonDecode(corpo);
  } on FormatException {
    throw const ErroIa('Resposta inválida do servidor da IA.');
  }
  if (j is! Map) throw const ErroIa('Resposta inválida do servidor da IA.');
  String str(Object? v) => v is String ? v.trim() : '';
  final nome = str(j['nome']);
  if (nome.isEmpty) throw const ErroIa('A Nova não reconheceu o item. Digite o nome.');
  return ItemIdentificado(
    nome: nome,
    familia: str(j['familia']).isEmpty ? 'generica' : str(j['familia']),
    marca: str(j['marca']),
    modelo: str(j['modelo']),
    onde: str(j['onde']).isEmpty ? 'outro' : str(j['onde']),
    confianca: str(j['confianca']).isEmpty ? 'baixa' : str(j['confianca']),
    observacao: str(j['observacao']),
  );
}

/// Puro: resposta da separar-fala. Índice fora da lista ou texto vazio não entra.
({Map<int, String> porItem, String sobra, List<String> novos}) lerSeparado(String corpo, List<String> itens) {
  Object? j;
  try {
    j = jsonDecode(corpo);
  } catch (_) {}
  if (j is! Map || j['itens'] is! List) throw const ErroIa('Resposta da Nova fora do formato.');
  final porItem = <int, String>{};
  for (final x in (j['itens'] as List).whereType<Map>()) {
    final n = x['item'], t = '${x['texto'] ?? ''}'.trim();
    if (n is int && n >= 0 && n < itens.length && t.isNotEmpty) porItem[n] = t;
  }
  // Item que o ambiente não tem: nome igual a um que já existe soma nele.
  final novos = <String>[];
  for (final x in (j['novos'] as List? ?? const []).whereType<Map>()) {
    final nome = '${x['nome'] ?? ''}'.trim(), t = '${x['texto'] ?? ''}'.trim();
    if (nome.isEmpty || t.isEmpty) continue;
    var k = itens.indexWhere((i) => i.toLowerCase() == nome.toLowerCase());
    if (k < 0) {
      k = itens.length + novos.length;
      novos.add(nome);
    }
    porItem[k] = porItem[k] == null ? t : '${porItem[k]} $t';
  }
  return (porItem: porItem, sobra: '${j['sobra'] ?? ''}'.trim(), novos: novos);
}
