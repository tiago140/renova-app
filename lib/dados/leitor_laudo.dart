import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'sessao.dart';

/// Leitor de laudos (função `ler-laudo` no Supabase): lê o PDF de QUALQUER
/// laudo de vistoria (Renova, Guess, outras empresas) e devolve tudo
/// estruturado — cabeçalho, ambientes e itens com o texto fiel, medidores,
/// chaves e considerações. Usado na saída para puxar a entrada feita por outra
/// empresa.
///
/// - [LeitorLaudo.ler]: manda o PDF e devolve o [LaudoLido]. Com o vistoriador
///   logado, o servidor grava a leitura (`app_laudos_lidos`, só o JSON, nunca o
///   PDF); sem login, só devolve a leitura ([LaudoLido.salvo] = false).
/// - [LeitorLaudo.buscar]: laudos já lidos (os seus; gestor vê todos).
/// - [LeitorLaudo.abrir]: um laudo já lido, pelo id.
class LeitorLaudo {
  LeitorLaudo._();

  static String get _urlFuncao => '${Sessao.url}/functions/v1/ler-laudo';
  static String get _urlRest => '${Sessao.url}/rest/v1';

  /// O servidor dá até 115 s para a IA; aqui, 120 s no total.
  static const timeout = Duration(seconds: 120);
  static const _timeoutBusca = Duration(seconds: 20);

  /// PDF maior que isto não é enviado (o servidor aceita ~15 MB).
  static const maxBytesPdf = 15 * 1024 * 1024;

  /// Cliente HTTP (troca nos testes).
  @visibleForTesting
  static http.Client Function() criarCliente = http.Client.new;

  /// Token do usuário logado ou, sem login, a chave anon (aí não grava).
  static Future<({String token, bool logado})> _credencial() async {
    final t = Sessao.iniciada ? await Sessao.tokenValido() : null;
    return t == null ? (token: Sessao.chaveAnon, logado: false) : (token: t, logado: true);
  }

  static Map<String, String> _cabecalhos(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'apikey': Sessao.chaveAnon,
      };

  /// Lê o laudo em [pdf] (bytes do arquivo). Lança [ErroLeitor] com mensagem em português.
  static Future<LaudoLido> ler({required List<int> pdf, required String nomeArquivo}) async {
    final corpo = montarPedidoLeitura(pdf: pdf, nomeArquivo: nomeArquivo);
    final cred = await _credencial();
    final resp = await _enviar(
      (c) => c.post(Uri.parse(_urlFuncao), headers: _cabecalhos(cred.token), body: jsonEncode(corpo)),
      timeout,
    );
    if (resp.statusCode != 200) throw ErroLeitor(mensagemErroLeitor(resp.statusCode, _texto(resp)));
    return lerRespostaLeitura(_texto(resp));
  }

  /// Busca laudos já lidos por endereço, código do imóvel, nome do arquivo ou
  /// locatário (vazio = os mais recentes). Precisa de login.
  static Future<List<LaudoResumo>> buscar(String busca) async {
    final cred = await _credencial();
    if (!cred.logado) throw const ErroLeitor('Entre com seu usuário para ver as vistorias já lidas.');
    final resp = await _enviar(
      (c) => c.post(
        Uri.parse('$_urlRest/rpc/app_buscar_laudos'),
        headers: _cabecalhos(cred.token),
        body: jsonEncode({'busca': busca.trim()}),
      ),
      _timeoutBusca,
    );
    if (resp.statusCode != 200) throw ErroLeitor(mensagemErroLeitor(resp.statusCode, _texto(resp)));
    final j = _decodificar(_texto(resp));
    if (j is! List) throw const ErroLeitor('Resposta inválida do servidor.');
    return [for (final r in j.whereType<Map>()) LaudoResumo.fromJson(r)];
  }

  /// Abre um laudo já lido pelo [id]. Precisa de login.
  static Future<LaudoLido> abrir(String id) async {
    final cred = await _credencial();
    if (!cred.logado) throw const ErroLeitor('Entre com seu usuário para abrir vistorias já lidas.');
    final uri = Uri.parse('$_urlRest/app_laudos_lidos').replace(queryParameters: {
      'id': 'eq.${id.trim()}',
      'select': 'id,dados',
    });
    final resp = await _enviar((c) => c.get(uri, headers: _cabecalhos(cred.token)), _timeoutBusca);
    if (resp.statusCode != 200) throw ErroLeitor(mensagemErroLeitor(resp.statusCode, _texto(resp)));
    final j = _decodificar(_texto(resp));
    if (j is! List || j.isEmpty || j.first is! Map) throw const ErroLeitor('Vistoria não encontrada.');
    final linha = j.first as Map;
    final dados = linha['dados'];
    if (dados is! Map) throw const ErroLeitor('Vistoria salva sem dados.');
    return LaudoLido.fromJson(dados, id: '${linha['id'] ?? id}', salvo: true);
  }

  static Future<http.Response> _enviar(Future<http.Response> Function(http.Client) pedido, Duration limite) async {
    final c = criarCliente();
    try {
      return await pedido(c).timeout(limite);
    } on TimeoutException {
      throw const ErroLeitor('Tempo esgotado: a leitura da vistoria demorou demais. Tente de novo.');
    } on SocketException {
      throw const ErroLeitor('Sem internet. A leitura da vistoria precisa de conexão.');
    } on HandshakeException {
      throw const ErroLeitor('Conexão segura com o servidor falhou. Confira a data e a hora do aparelho e a internet.');
    } on http.ClientException {
      throw const ErroLeitor('Não foi possível falar com o servidor. Confira a internet.');
    } finally {
      c.close();
    }
  }

  static String _texto(http.Response r) => utf8.decode(r.bodyBytes, allowMalformed: true);
}

Object? _decodificar(String corpo) {
  try {
    return jsonDecode(corpo);
  } on FormatException {
    throw const ErroLeitor('Resposta inválida do servidor.');
  }
}

/// Corpo do pedido à função `ler-laudo`. Lança [ErroLeitor] se não for PDF ou for grande demais.
Map<String, Object> montarPedidoLeitura({required List<int> pdf, required String nomeArquivo}) {
  if (pdf.isEmpty) throw const ErroLeitor('Arquivo vazio.');
  if (pdf.length > LeitorLaudo.maxBytesPdf) {
    throw const ErroLeitor('PDF grande demais (máximo 15 MB).');
  }
  final ehPdf = pdf.length >= 4 && pdf[0] == 0x25 && pdf[1] == 0x50 && pdf[2] == 0x44 && pdf[3] == 0x46; // %PDF
  if (!ehPdf) throw const ErroLeitor('O arquivo escolhido não é um PDF.');
  return {'pdfBase64': base64Encode(pdf), 'nomeArquivo': nomeArquivo.trim()};
}

/// Lê a resposta 200 da função (`{id, salvo, laudo, modelo}`).
LaudoLido lerRespostaLeitura(String corpo) {
  final j = _decodificar(corpo);
  if (j is! Map || j['laudo'] is! Map) throw const ErroLeitor('Resposta inválida do servidor.');
  final id = j['id'] is String ? j['id'] as String : null;
  return LaudoLido.fromJson(j['laudo'] as Map, id: id, salvo: j['salvo'] == true && id != null);
}

String _str(Object? v) => v is String ? v.trim() : (v is num ? '$v' : '');
List<Map> _objetos(Object? v) => v is List ? v.whereType<Map>().toList() : const [];
int? _inteiro(Object? v) => v is num ? v.round() : (v is String ? int.tryParse(v.trim()) : null);

/// Um item de um ambiente do laudo, com o texto como estava no laudo.
class ItemLido {
  final String numero; // ex.: "1.1" ('' se o laudo não numera)
  final String nome; // ex.: "Paredes"
  final String texto; // fiel ao laudo
  final bool subitem;
  final String pai; // número (ou nome) do item pai, se subitem

  const ItemLido({this.numero = '', this.nome = '', this.texto = '', this.subitem = false, this.pai = ''});

  factory ItemLido.fromJson(Map j) {
    final sub = j['subitem'] == true || j['subitem'] == 'true';
    return ItemLido(
      numero: _str(j['numero']),
      nome: _str(j['nome']),
      texto: _str(j['texto']),
      subitem: sub,
      pai: sub ? _str(j['pai']) : '',
    );
  }

  Map<String, Object> toJson() => {'numero': numero, 'nome': nome, 'texto': texto, 'subitem': subitem, 'pai': pai};
}

class AmbienteLido {
  final String numero;
  final String nome;
  final List<ItemLido> itens;

  const AmbienteLido({this.numero = '', this.nome = '', this.itens = const []});

  factory AmbienteLido.fromJson(Map j) => AmbienteLido(
        numero: _str(j['numero']),
        nome: _str(j['nome']),
        itens: [for (final i in _objetos(j['itens'])) ItemLido.fromJson(i)],
      );

  Map<String, Object> toJson() => {'numero': numero, 'nome': nome, 'itens': [for (final i in itens) i.toJson()]};
}

/// Medidor (energia, água, gás). [leitura] só com números; o número de série vai em [numero].
class MedidorLido {
  final String tipo; // energia | agua | gas
  final bool? ligado; // null = o laudo não diz
  final String numero; // série / identificação
  final String leitura;
  final bool naoPossui;

  const MedidorLido({required this.tipo, this.ligado, this.numero = '', this.leitura = '', this.naoPossui = false});

  /// Tolerante: `ligado` aceita bool, "sim"/"nao", "LIGADO"/"DESLIGADO". Leitura com
  /// letras (ex.: "Y17S023422") é número de série: vai para [numero] se ele estiver vazio.
  static MedidorLido? fromJson(Map j) {
    final t = _str(j['tipo']).toLowerCase().replaceAll('á', 'a');
    final tipo = switch (t) {
      'energia' || 'luz' => 'energia',
      'agua' => 'agua',
      'gas' || 'gás' => 'gas',
      _ => '',
    };
    if (tipo.isEmpty) return null;
    final l = j['ligado'];
    final ls = l is String ? l.trim().toLowerCase() : '';
    final bool? ligado = l is bool
        ? l
        : (ls == 'sim' || ls == 'ligado' || ls == 'true')
            ? true
            : (ls == 'nao' || ls == 'não' || ls == 'desligado' || ls == 'false')
                ? false
                : null;
    var numero = _str(j['numero']);
    var leitura = _str(j['leitura']);
    if (RegExp(r'[A-Za-z]').hasMatch(leitura)) {
      if (numero.isEmpty && RegExp(r'\d').hasMatch(leitura) && !RegExp(r'ileg|n[aã]o|inform', caseSensitive: false).hasMatch(leitura)) {
        numero = leitura;
      }
      leitura = '';
    }
    return MedidorLido(
      tipo: tipo,
      ligado: ligado,
      numero: numero,
      leitura: leitura.replaceAll(RegExp(r'[^\d.,]'), ''),
      naoPossui: j['naoPossui'] == true,
    );
  }

  String get rotulo => switch (tipo) { 'energia' => 'Energia', 'agua' => 'Água', 'gas' => 'Gás', _ => tipo };

  Map<String, Object?> toJson() =>
      {'tipo': tipo, 'ligado': ligado, 'numero': numero, 'leitura': leitura, 'naoPossui': naoPossui};
}

class ChavesLidas {
  final int? quantidade; // null = o laudo não informa
  final String descricao;

  const ChavesLidas({this.quantidade, this.descricao = ''});

  factory ChavesLidas.fromJson(Object? v) {
    if (v is! Map) return const ChavesLidas();
    final q = _inteiro(v['quantidade']);
    return ChavesLidas(quantidade: q == null || q < 0 ? null : q, descricao: _str(v['descricao']));
  }

  Map<String, Object?> toJson() => {'quantidade': quantidade, 'descricao': descricao};
}

/// Laudo lido pela IA. Todos os campos são tolerantes: o que faltar vem vazio.
class LaudoLido {
  final String? id; // id em app_laudos_lidos (null se não foi gravado)
  final bool salvo;
  final String tipo; // entrada | saida | constatacao | revistoria | contestacao | outro
  final String data;
  final String empresa;
  final String codigoImovel;
  final String endereco;
  final String tipoImovel;
  final String locatario;
  final String vistoriador;
  final List<AmbienteLido> ambientes;
  final List<MedidorLido> medidores;
  final ChavesLidas chaves;
  final String consideracoes;
  final List<String> avisos;
  final String confianca; // alta | media | baixa

  const LaudoLido({
    this.id,
    this.salvo = false,
    this.tipo = 'outro',
    this.data = '',
    this.empresa = '',
    this.codigoImovel = '',
    this.endereco = '',
    this.tipoImovel = '',
    this.locatario = '',
    this.vistoriador = '',
    this.ambientes = const [],
    this.medidores = const [],
    this.chaves = const ChavesLidas(),
    this.consideracoes = '',
    this.avisos = const [],
    this.confianca = 'media',
  });

  factory LaudoLido.fromJson(Map j, {String? id, bool salvo = false}) {
    const tipos = ['entrada', 'saida', 'constatacao', 'revistoria', 'contestacao', 'outro'];
    final tipo = _str(j['tipo']).toLowerCase();
    final confianca = _str(j['confianca']);
    String campo(String camel, String snake) => _str(j[camel] ?? j[snake]);
    return LaudoLido(
      id: id,
      salvo: salvo,
      tipo: tipos.contains(tipo) ? tipo : 'outro',
      data: campo('data', 'data_laudo'),
      empresa: _str(j['empresa']),
      codigoImovel: campo('codigoImovel', 'codigo_imovel'),
      endereco: _str(j['endereco']),
      tipoImovel: campo('tipoImovel', 'tipo_imovel'),
      locatario: _str(j['locatario']),
      vistoriador: _str(j['vistoriador']),
      ambientes: [for (final a in _objetos(j['ambientes'])) AmbienteLido.fromJson(a)],
      medidores: [for (final m in _objetos(j['medidores'])) ?MedidorLido.fromJson(m)],
      chaves: ChavesLidas.fromJson(j['chaves']),
      consideracoes: _str(j['consideracoes']),
      avisos: j['avisos'] is List
          ? (j['avisos'] as List).whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
          : const [],
      confianca: const ['alta', 'media', 'baixa'].contains(confianca) ? confianca : 'media',
    );
  }

  /// Total de itens em todos os ambientes.
  int get totalItens => ambientes.fold(0, (s, a) => s + a.itens.length);

  MedidorLido? medidor(String tipo) {
    for (final m in medidores) {
      if (m.tipo == tipo) return m;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'tipo': tipo,
        'data': data,
        'empresa': empresa,
        'codigoImovel': codigoImovel,
        'endereco': endereco,
        'tipoImovel': tipoImovel,
        'locatario': locatario,
        'vistoriador': vistoriador,
        'ambientes': [for (final a in ambientes) a.toJson()],
        'medidores': [for (final m in medidores) m.toJson()],
        'chaves': chaves.toJson(),
        'consideracoes': consideracoes,
        'avisos': avisos,
        'confianca': confianca,
      };
}

/// Linha da busca de laudos já lidos.
class LaudoResumo {
  final String id;
  final String nomeArquivo;
  final String tipo;
  final String endereco;
  final String codigoImovel;
  final String dataLaudo;
  final String confianca;
  final DateTime? criadoEm;
  final bool meu; // lido por este usuário

  const LaudoResumo({
    required this.id,
    this.nomeArquivo = '',
    this.tipo = '',
    this.endereco = '',
    this.codigoImovel = '',
    this.dataLaudo = '',
    this.confianca = '',
    this.criadoEm,
    this.meu = true,
  });

  factory LaudoResumo.fromJson(Map j) => LaudoResumo(
        id: _str(j['id']),
        nomeArquivo: _str(j['nome_arquivo'] ?? j['nomeArquivo']),
        tipo: _str(j['tipo']),
        endereco: _str(j['endereco']),
        codigoImovel: _str(j['codigo_imovel'] ?? j['codigoImovel']),
        dataLaudo: _str(j['data_laudo'] ?? j['dataLaudo']),
        confianca: _str(j['confianca']),
        criadoEm: DateTime.tryParse(_str(j['criado_em'] ?? j['criadoEm'])),
        meu: j['meu'] != false,
      );
}

class ErroLeitor implements Exception {
  final String mensagem;

  const ErroLeitor(this.mensagem);

  @override
  String toString() => mensagem;
}

/// Mensagem em português para erro HTTP da função ou do banco. Só a mensagem
/// da nossa função (`{"erro": "..."}`, em português) é mostrada; as do
/// gateway/PostgREST (em inglês) viram um texto por código.
String mensagemErroLeitor(int status, String corpo) {
  try {
    final j = jsonDecode(corpo);
    if (j is Map && j['erro'] is String && (j['erro'] as String).trim().isNotEmpty) {
      return '${(j['erro'] as String).trim()} (erro $status)';
    }
  } catch (_) {}
  return switch (status) {
    400 => 'O servidor recusou o pedido (erro 400).',
    401 || 403 => 'Acesso negado (erro $status). Entre de novo com seu usuário.',
    404 => 'Serviço de leitura de vistorias não encontrado (erro 404).',
    413 => 'PDF grande demais (erro 413).',
    408 || 504 => 'Tempo esgotado na leitura da vistoria (erro $status). Tente de novo.',
    429 || 503 => 'Servidor ocupado (erro $status). Aguarde alguns segundos e tente de novo.',
    _ when status >= 500 => 'Servidor com problema (erro $status). Tente de novo.',
    _ => 'Resposta inesperada do servidor (erro $status).',
  };
}
