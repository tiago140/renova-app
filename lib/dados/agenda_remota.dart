import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../dominio/divisao.dart';
import 'entrada_saida.dart';
import 'sessao.dart';

/// Tipo da vistoria agendada no painel (portal_agenda.tipo).
enum TipoAgenda {
  entrada('Entrada', Color(0xFF137A45)),
  saida('Saída', Color(0xFFB42318)),
  revistoria('Revistoria', Color(0xFFF26B1D)),
  constatacao('Constatação', Color(0xFF255EC9));

  final String rotulo;
  final Color cor;

  const TipoAgenda(this.rotulo, this.cor);

  /// Aceita "ENTRADA", "Saída", "saida", "CONSTATAÇÃO"… Desconhecido → entrada.
  static TipoAgenda ler(Object? valor) {
    final t = _semAcento('${valor ?? ''}'.trim().toLowerCase());
    if (t.startsWith('said')) return TipoAgenda.saida;
    if (t.startsWith('revist')) return TipoAgenda.revistoria;
    if (t.startsWith('constat')) return TipoAgenda.constatacao;
    return TipoAgenda.entrada;
  }

  /// Valor como vem do painel (ENTRADA, SAIDA, REVISTORIA, CONSTATACAO).
  String get codigo => name.toUpperCase();
}

/// De quem é a vistoria inicial: feita pela Renova (a saída já abre montada) ou PDF de outra empresa.
enum SeloEntrada { renova, terceiros }

/// Uma vistoria da agenda do painel, como o app mostra.
class AgendaItem {
  final String id;
  final DateTime dia; // só a data (meia-noite local)
  final String inicio; // texto original do painel (ex.: "2026-10-19T09:00")
  final TipoAgenda tipo;
  final String imobiliaria;
  final String endereco;
  final String bairro;
  final String cidade;
  final String obs;
  final double? m2;
  final bool mobiliado;

  /// Tipo do imóvel do cadastro do painel ("Casa", "Apartamento"…); vazio = não informado.
  final String tipoImovel;
  final String vistoriador;
  final double? lat;
  final double? lng;

  /// Saída/revistoria: vistoria de origem já no servidor (indicada pelo painel ou
  /// achada pelo endereço). Null = nenhuma.
  final OrigemIndicada? origem;

  /// Código da vistoria no painel Renova ("RV-2026-00042"); vazio = painel antigo, sem código.
  final String codigo;

  /// Vistoria em equipe (definida no painel); null = um vistoriador só.
  final EquipeAgenda? equipe;

  /// Aceite do vistoriador (dados/aceite_agenda.dart): 'pendente' = ainda precisa aceitar ou
  /// recusar; 'aceita' = já está na agenda dele. Atribuições antigas vêm como aceitas.
  final String aceite;

  /// Garantia da locação vinda do painel (fianca, titulo, credaluga, garantidora, caucao, fiador, sem).
  final String garantia;

  /// Do próprio vistoriador (ou da equipe dele). false = vem da agenda geral do gestor: só consulta.
  final bool minha;

  /// Já concluída no sistema, mesmo sem registro neste celular (o cartão mostra "Já feita").
  final bool feita;

  /// Vistoria inicial (entrada, ou saída na revistoria) anexada ao agendamento: há PDF, de quem é e se o servidor já leu
  /// e a saída abre montada (aí o PDF só baixa quando for aberto).
  final bool temPdfEntrada;
  final SeloEntrada? seloEntrada;
  final bool entradaMontar;

  const AgendaItem({
    required this.id,
    required this.dia,
    this.inicio = '',
    this.tipo = TipoAgenda.entrada,
    this.imobiliaria = '',
    this.endereco = '',
    this.bairro = '',
    this.cidade = '',
    this.obs = '',
    this.m2,
    this.mobiliado = false,
    this.tipoImovel = '',
    this.vistoriador = '',
    this.lat,
    this.lng,
    this.origem,
    this.codigo = '',
    this.equipe,
    this.aceite = 'aceita',
    this.garantia = '',
    this.minha = true,
    this.feita = false,
    this.temPdfEntrada = false,
    this.seloEntrada,
    this.entradaMontar = false,
  });

  /// Ainda não aceita: aparece em "Novas vistorias para aceitar" e não pode ser iniciada.
  bool get pendenteAceite => aceite == 'pendente';

  /// "09:00" (ou o texto do painel, se não for um horário, ex.: "Manhã").
  String get horario => horarioDe(inicio);

  /// Data e hora para ordenar/contar o tempo; hora 00:00 se o painel não deu horário.
  DateTime get dataHora {
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(horario);
    if (m == null) return dia;
    return DateTime(dia.year, dia.month, dia.day, int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  /// "Vila Vakula · Sorocaba" (vazio se não houver).
  String get local => [bairro, cidade].where((s) => s.isNotEmpty).join(' · ');

  /// Endereço para o mapa/navegação.
  String get enderecoCompleto => [endereco, bairro, cidade].where((s) => s.isNotEmpty).join(', ');

  bool get temCoordenadas => lat != null && lng != null;

  /// Aviso em destaque quando o imóvel pede mais tempo (grande e/ou com móveis); null se não precisa.
  String? get avisoPorte => avisoTamanho(m2, mobiliado);

  /// Resumo sempre que houver informação: "80 m² · sem móveis", "Com móveis"…
  String? get resumoPorte => resumoTamanho(m2, mobiliado);

  bool get imovelGrande => (m2 ?? 0) >= AgendaRemota.m2Grande;

  factory AgendaItem.fromJson(Map<String, dynamic> j) => AgendaItem(
    id: _txt(j['id']),
    dia: _lerDia(j['dia'])!,
    inicio: _txt(j['inicio']),
    tipo: TipoAgenda.ler(j['tipo']),
    imobiliaria: _txt(j['imobiliaria'] ?? j['empresa']),
    endereco: _txt(j['endereco'] ?? j['imovel']),
    bairro: _txt(j['bairro']),
    cidade: _txt(j['cidade']),
    obs: _txt(j['obs']),
    m2: _num(j['m2']),
    tipoImovel: _txt(j['tipo_imovel']),
    mobiliado: j['mobiliado'] == true || j['mobiliado'] == 'true',
    vistoriador: _txt(j['vistoriador'] ?? j['vist_nome']),
    lat: _num(j['lat'] ?? j['geo_lat']),
    lng: _num(j['lng'] ?? j['geo_lng']),
    origem: OrigemIndicada.deJson(j['origem']),
    codigo: _txt(j['codigo'] ?? j['codigo_rv']),
    equipe: EquipeAgenda.deJson(j['equipe']),
    aceite: _txt(j['aceite']).toLowerCase() == 'pendente' ? 'pendente' : 'aceita',
    garantia: _txt(j['garantia']).toLowerCase(),
    minha: j['minha'] != false,
    feita: j['feita'] == true,
    temPdfEntrada: j['entrada'] is Map && j['entrada']['pdf'] == true,
    seloEntrada: j['entrada'] is Map ? SeloEntrada.values.asNameMap()[_txt(j['entrada']['selo'])] : null,
    entradaMontar: j['entrada'] is Map && j['entrada']['montar'] == true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'dia': _isoDia(dia),
    'inicio': inicio,
    'tipo': tipo.codigo,
    'imobiliaria': imobiliaria,
    'endereco': endereco,
    'bairro': bairro,
    'cidade': cidade,
    'obs': obs,
    'm2': m2,
    if (tipoImovel.isNotEmpty) 'tipo_imovel': tipoImovel,
    'mobiliado': mobiliado,
    'vistoriador': vistoriador,
    'lat': lat,
    'lng': lng,
    if (origem != null) 'origem': origem!.toJson(),
    if (codigo.isNotEmpty) 'codigo': codigo,
    if (equipe != null) 'equipe': equipe!.toJson(),
    if (aceite != 'aceita') 'aceite': aceite,
    if (garantia.isNotEmpty) 'garantia': garantia,
    if (!minha) 'minha': false,
    if (feita) 'feita': true,
    if (temPdfEntrada || seloEntrada != null)
      'entrada': {'pdf': temPdfEntrada, 'selo': seloEntrada?.name, 'montar': entradaMontar},
  };
}

/// Resultado de [AgendaRemota.buscar]: itens + de onde vieram.
class ResultadoAgenda {
  final List<AgendaItem> itens;

  /// true = servidor fora de alcance; mostrando a cópia salva no aparelho.
  final bool doCache;

  /// Quando a lista foi baixada do servidor (null = nunca).
  final DateTime? atualizadoEm;

  /// Mensagem para mostrar num aviso discreto (ex.: "Sem internet — agenda salva às 08:12").
  final String? aviso;

  const ResultadoAgenda({required this.itens, this.doCache = false, this.atualizadoEm, this.aviso});
}

class ErroAgenda implements Exception {
  final String mensagem;

  /// true = precisa entrar de novo (sessão inválida).
  final bool precisaLogin;

  const ErroAgenda(this.mensagem, {this.precisaLogin = false});

  @override
  String toString() => mensagem;
}

/// Busca a agenda do vistoriador logado na Edge Function `agenda-app` e
/// guarda uma cópia em JSON para ver sem internet.
/// PDF da entrada que a imobiliária anexou na rescisão: a leitura pronta e/ou o link para abrir no celular.
class EntradaPdf {
  final Map? laudo;
  final String? url;
  final String? laudoLidoId;
  const EntradaPdf({this.laudo, this.url, this.laudoLidoId});
}

class AgendaRemota {
  AgendaRemota._();

  static const m2Grande = 200;
  static const _timeout = Duration(seconds: 20);
  static const _arquivo = 'agenda_remota.json';

  static String get _url => '${Sessao.url}/functions/v1/agenda-app';

  /// O servidor disse que o usuário é gestor: o app oferece "Ver agenda geral" (Tiago, 03/11/2026).
  static bool ehGestor = false;

  /// Laudo da Renova em PDF: acha no servidor a vistoria original pelos links do laudo ou pelo código
  /// REVIST (Tiago 05/11/2026). Devolve null se não achar, sem internet ou sem login.
  /// PDF de outra empresa (ex.: Guess): com [codigoImovel] + [empresa] lidos pela Nova, acha a vistoria que a
  /// integração com o parceiro já trouxe para o servidor (com as fotos originais). [tipo]: 'entrada' ou 'saida'.
  static Future<OrigemIndicada?> origemDoLaudo(
      {required List<String> tokens,
      required String codigo,
      String codigoImovel = '',
      String empresa = '',
      String tipo = 'entrada',
      http.Client? cliente}) async {
    final token = await Sessao.tokenValido();
    if (token == null) return null;
    final c = cliente ?? http.Client();
    try {
      final resp = await c
          .post(Uri.parse(_url),
              headers: {'Authorization': 'Bearer $token', 'apikey': Sessao.chaveAnon, 'Content-Type': 'application/json'},
              body: jsonEncode({
                'modo': 'origem_laudo',
                'tokens': tokens,
                'codigo': codigo,
                if (codigoImovel.trim().isNotEmpty) 'codigo_imovel': codigoImovel.trim(),
                if (empresa.trim().isNotEmpty) 'empresa': empresa.trim(),
                'tipo': tipo,
              }))
          .timeout(_timeout);
      if (resp.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      if (j is! Map || j['id'] is! String || (j['id'] as String).isEmpty) return null;
      return OrigemIndicada.deJson(j.cast<String, Object?>());
    } catch (_) {
      return null;
    } finally {
      if (cliente == null) c.close();
    }
  }

  /// Entrada em PDF anexada na rescisão (Tiago 06/11/2026): a leitura da Nova feita no servidor ([EntradaPdf.laudo])
  /// e o link do PDF ([EntradaPdf.url], vale 24 h). null = não tem (ou sem internet).
  static Future<EntradaPdf?> entradaPdf(String agendaId, {http.Client? cliente}) async {
    final token = await Sessao.tokenValido();
    if (token == null || agendaId.trim().isEmpty) return null;
    final c = cliente ?? http.Client();
    try {
      final resp = await c
          .post(Uri.parse(_url),
              headers: {'Authorization': 'Bearer $token', 'apikey': Sessao.chaveAnon, 'Content-Type': 'application/json'},
              body: jsonEncode({'modo': 'entrada_pdf', 'agenda_id': agendaId}))
          .timeout(_timeout);
      if (resp.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      if (j is! Map || j['tem'] != true) return null;
      final laudo = j['laudo'];
      final url = j['url'];
      return EntradaPdf(laudo: laudo is Map ? laudo : null, url: url is String && url.isNotEmpty ? url : null,
          laudoLidoId: j['laudo_lido_id'] as String?);
    } catch (_) {
      return null;
    } finally {
      if (cliente == null) c.close();
    }
  }

  /// Fotos da entrada vindas do ZIP da Guess (Tiago 26/11/2026): índice ambiente → item → fotos, cada foto com o link
  /// (24 h) para baixar. null = não tem (ou sem internet).
  static Future<Map<String, Object?>?> entradaFotos(String agendaId, {http.Client? cliente}) async {
    final token = await Sessao.tokenValido();
    if (token == null || agendaId.trim().isEmpty) return null;
    final c = cliente ?? http.Client();
    try {
      final resp = await c
          .post(Uri.parse(_url),
              headers: {'Authorization': 'Bearer $token', 'apikey': Sessao.chaveAnon, 'Content-Type': 'application/json'},
              body: jsonEncode({'modo': 'entrada_fotos', 'agenda_id': agendaId}))
          .timeout(_timeout);
      if (resp.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      if (j is! Map || j['tem'] != true) return null;
      return j.cast<String, Object?>();
    } catch (_) {
      return null;
    } finally {
      if (cliente == null) c.close();
    }
  }

  /// Agenda geral (todas as vistorias do período, só para consulta): só gestor, sem cache.
  static Future<List<AgendaItem>> buscarGeral({http.Client? cliente}) async {
    final acesso = await Sessao.tokenOuMotivo();
    final token = acesso.token;
    if (token == null) throw ErroAgenda(mensagemSemToken(acesso.motivo ?? MotivoSemToken.semSessao));
    final c = cliente ?? http.Client();
    try {
      final resp = await c
          .get(Uri.parse('$_url?geral=1'), headers: {'Authorization': 'Bearer $token', 'apikey': Sessao.chaveAnon})
          .timeout(_timeout);
      final corpo = utf8.decode(resp.bodyBytes);
      if (resp.statusCode != 200) {
        throw ErroAgenda(_erroDoServidor(corpo) ?? 'Não foi possível ler a agenda geral (erro ${resp.statusCode}).');
      }
      return lerAgenda(corpo);
    } on TimeoutException {
      throw const ErroAgenda('O servidor demorou para responder.');
    } on SocketException {
      throw const ErroAgenda('Sem internet.');
    } on http.ClientException {
      throw const ErroAgenda('Sem conexão com o servidor.');
    } on FormatException {
      throw const ErroAgenda('Resposta inesperada do servidor da agenda.');
    } finally {
      if (cliente == null) c.close();
    }
  }

  /// Baixa a agenda. Sem internet (ou servidor fora), devolve o cache com `doCache: true`.
  /// Lança [ErroAgenda] se não estiver logado, se a sessão expirou ou se não houver cache.
  static Future<ResultadoAgenda> buscar({http.Client? cliente}) async {
    final email = Sessao.email;
    if (!Sessao.logado || email == null) {
      throw const ErroAgenda('Entre com seu e-mail para ver a sua agenda.', precisaLogin: true);
    }

    final acesso = await Sessao.tokenOuMotivo();
    final token = acesso.token;
    if (token == null) {
      final motivo = acesso.motivo ?? MotivoSemToken.semSessao;
      // Rede: a agenda salva continua valendo e a tela diz que está tentando de novo.
      // Só a recusa do servidor (ou nenhuma sessão) leva à tela de entrar de novo.
      if (precisaEntrarDeNovo(motivo) || motivo == MotivoSemToken.semSessao) {
        throw ErroAgenda(mensagemSemToken(motivo), precisaLogin: true);
      }
      return _doCacheOuErro(email, mensagemSemToken(motivo));
    }

    final http.Response resp;
    final c = cliente ?? http.Client();
    try {
      resp = await c
          .get(Uri.parse(_url), headers: {'Authorization': 'Bearer $token', 'apikey': Sessao.chaveAnon})
          .timeout(_timeout);
    } on TimeoutException {
      return _doCacheOuErro(email, 'O servidor demorou para responder.');
    } on SocketException {
      return _doCacheOuErro(email, 'Sem internet.');
    } on http.ClientException {
      return _doCacheOuErro(email, 'Sem conexão com o servidor.');
    } finally {
      if (cliente == null) c.close();
    }

    final corpo = utf8.decode(resp.bodyBytes);
    if (resp.statusCode == 200) ehGestor = resp.headers['x-agenda-gestor'] == '1';
    if (resp.statusCode == 401) {
      throw ErroAgenda(_erroDoServidor(corpo) ?? 'Sessão expirada. Entre de novo com seu e-mail.', precisaLogin: true);
    }
    if (resp.statusCode != 200) {
      return _doCacheOuErro(email, _erroDoServidor(corpo) ?? 'Servidor da agenda fora do ar (erro ${resp.statusCode}).');
    }

    final List<AgendaItem> itens;
    try {
      itens = lerAgenda(corpo);
    } on FormatException {
      return _doCacheOuErro(email, 'Resposta inesperada do servidor da agenda.');
    }
    final agora = DateTime.now();
    await _salvarCache(email, itens, agora);
    return ResultadoAgenda(itens: itens, atualizadoEm: agora);
  }

  /// Agenda salva no aparelho (para abrir a tela na hora, antes de baixar). Null se não houver
  /// cache deste usuário.
  static Future<ResultadoAgenda?> lerCache() async {
    final email = Sessao.email;
    if (email == null) return null;
    return _lerCache(email);
  }

  /// Apaga a cópia local (chamar ao sair da conta).
  static Future<void> limparCache() async {
    try {
      final f = await _arquivoCache();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<ResultadoAgenda> _doCacheOuErro(String email, String motivo) async {
    final cache = await _lerCache(email);
    if (cache == null) throw ErroAgenda('$motivo Conecte-se para baixar a agenda pela primeira vez.');
    final quando = cache.atualizadoEm;
    final desde = quando == null ? '' : ' · agenda salva em ${_dataHoraCurta(quando)}';
    return ResultadoAgenda(itens: cache.itens, doCache: true, atualizadoEm: quando, aviso: desde.isEmpty ? motivo : '${motivo.replaceFirst(RegExp(r'\.$'), '')}$desde');
  }

  static Future<File> _arquivoCache() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$_arquivo');
  }

  static Future<void> _salvarCache(String email, List<AgendaItem> itens, DateTime quando) async {
    try {
      final f = await _arquivoCache();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(montarCache(email, itens, quando)), flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('AgendaRemota: não salvou o cache: $e');
    }
  }

  static Future<ResultadoAgenda?> _lerCache(String email) async {
    try {
      final f = await _arquivoCache();
      if (!await f.exists()) return null;
      return lerArquivoCache(await f.readAsString(), email: email);
    } catch (_) {
      return null;
    }
  }

  static String? _erroDoServidor(String corpo) {
    try {
      final j = jsonDecode(corpo);
      if (j is Map && j['erro'] is String && (j['erro'] as String).isNotEmpty) return j['erro'] as String;
    } catch (_) {}
    return null;
  }
}

// ---------------------------------------------------------------------------
// Funções puras (testadas em test/agenda_remota_test.dart).

/// Lê a resposta da função (lista) ou o arquivo de cache ({"itens": [...]}).
/// Itens sem id ou com data inválida são ignorados. Ordena por dia e horário.
/// Lança [FormatException] se o JSON não for lista nem objeto com "itens".
List<AgendaItem> lerAgenda(String json) {
  final dados = jsonDecode(json);
  final List<dynamic> lista;
  if (dados is List) {
    lista = dados;
  } else if (dados is Map && dados['itens'] is List) {
    lista = dados['itens'] as List;
  } else {
    throw const FormatException('Agenda: esperado uma lista de vistorias.');
  }
  final itens = <AgendaItem>[];
  for (final e in lista) {
    if (e is! Map) continue;
    final j = e.cast<String, dynamic>();
    if (_txt(j['id']).isEmpty || _lerDia(j['dia']) == null) continue;
    itens.add(AgendaItem.fromJson(j));
  }
  itens.sort((a, b) {
    final c = a.dataHora.compareTo(b.dataHora);
    return c != 0 ? c : a.id.compareTo(b.id);
  });
  return itens;
}

/// Conteúdo do arquivo de cache.
Map<String, dynamic> montarCache(String email, List<AgendaItem> itens, DateTime quando) => {
  'versao': 1,
  'email': normalizarEmail(email),
  'salvoEm': quando.toIso8601String(),
  'itens': [for (final i in itens) i.toJson()],
};

/// Lê o arquivo de cache; null se for de outro usuário ou estiver corrompido.
ResultadoAgenda? lerArquivoCache(String conteudo, {required String email}) {
  try {
    final j = jsonDecode(conteudo);
    if (j is! Map || normalizarEmail('${j['email'] ?? ''}') != normalizarEmail(email)) return null;
    return ResultadoAgenda(
      itens: lerAgenda(conteudo),
      doCache: true,
      atualizadoEm: DateTime.tryParse('${j['salvoEm'] ?? ''}'),
    );
  } catch (_) {
    return null;
  }
}

/// "2026-10-19T09:00" → "09:00"; "9h30" → "09:30"; "Manhã" → "Manhã"; "" → "".
String horarioDe(String inicio) {
  final t = inicio.trim();
  final m = RegExp(r'(?:^|T|\s)(\d{1,2})\s*[:hH]\s*(\d{2})').firstMatch(t);
  if (m != null) return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
  final soHora = RegExp(r'^(\d{1,2})\s*[hH]$').firstMatch(t);
  if (soHora != null) return '${soHora.group(1)!.padLeft(2, '0')}:00';
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(t)) return '';
  return t;
}

/// "438" / "72,5" / "2.000" m² (sem casas quando inteiro).
String formatarM2(double m2) {
  final inteiro = m2 == m2.roundToDouble();
  if (!inteiro) return '${m2.toStringAsFixed(1).replaceAll('.', ',')} m²';
  final s = m2.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$b m²';
}

/// Aviso de tamanho/móveis: m² ≥ 200 → "grande"; mobiliado → "com móveis".
/// Null quando não há nada a avisar.
String? avisoTamanho(double? m2, bool mobiliado) {
  final grande = m2 != null && m2 >= AgendaRemota.m2Grande;
  if (grande && mobiliado) return 'Imóvel grande: ${formatarM2(m2)} · mobiliado — reserve mais tempo';
  if (grande) return 'Imóvel grande: ${formatarM2(m2)} — reserve mais tempo';
  if (mobiliado) {
    final tam = (m2 != null && m2 > 0) ? ' (${formatarM2(m2)})' : '';
    return 'Imóvel com móveis$tam — reserve mais tempo para conferir a mobília';
  }
  return null;
}

/// Resumo neutro para a linha de detalhes: "80 m² · sem móveis", "Com móveis", null se nada se sabe.
String? resumoTamanho(double? m2, bool mobiliado) {
  final temM2 = m2 != null && m2 > 0;
  if (temM2) return '${formatarM2(m2)} · ${mobiliado ? 'com móveis' : 'sem móveis'}';
  return mobiliado ? 'Com móveis' : null;
}

/// Agrupa por dia mantendo a ordem (para cabeçalhos "Hoje", "Amanhã"…).
Map<DateTime, List<AgendaItem>> agruparPorDia(List<AgendaItem> itens) {
  final grupos = <DateTime, List<AgendaItem>>{};
  for (final i in itens) {
    (grupos[i.dia] ??= []).add(i);
  }
  return grupos;
}

const _semana = ['seg.', 'ter.', 'qua.', 'qui.', 'sex.', 'sáb.', 'dom.'];

/// "Hoje", "Amanhã", "Ontem" ou "qua., 28/10".
String rotuloDia(DateTime dia, {DateTime? hoje}) {
  final h = hoje ?? DateTime.now();
  final d0 = DateTime(h.year, h.month, h.day);
  final d = DateTime(dia.year, dia.month, dia.day);
  final diff = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(d0.year, d0.month, d0.day)).inDays;
  if (diff == 0) return 'Hoje';
  if (diff == 1) return 'Amanhã';
  if (diff == -1) return 'Ontem';
  return '${_semana[d.weekday - 1]}, ${_dois(d.day)}/${_dois(d.month)}';
}

String _dois(int n) => n.toString().padLeft(2, '0');

String _dataHoraCurta(DateTime d) => '${_dois(d.day)}/${_dois(d.month)} às ${_dois(d.hour)}:${_dois(d.minute)}';

String _isoDia(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_dois(d.month)}-${_dois(d.day)}';

String _txt(Object? v) => v == null ? '' : '$v'.trim();

double? _num(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String && v.trim().isNotEmpty) return double.tryParse(v.trim().replaceAll(',', '.'));
  return null;
}

DateTime? _lerDia(Object? v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(_txt(v));
  if (m == null) return null;
  final ano = int.parse(m.group(1)!), mes = int.parse(m.group(2)!), dia = int.parse(m.group(3)!);
  if (mes < 1 || mes > 12 || dia < 1 || dia > 31) return null;
  return DateTime(ano, mes, dia);
}

String _semAcento(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  return b.toString();
}
