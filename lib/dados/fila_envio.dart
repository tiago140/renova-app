import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show immutable;
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

/// Fila persistente de envio para a nuvem (tabela `fila_envio` no banco do
/// celular). Cada foto, miniatura e o "retrato" (snapshot) de cada vistoria é
/// um item. O item só vira 'confirmado' depois que o servidor confirma o
/// tamanho do arquivo; se o app fechar ou a internet cair, recomeça de onde
/// parou (vídeos grandes continuam do último pedaço aceito).

class TipoFila {
  static const foto = 'foto';
  static const miniatura = 'miniatura';
  static const dados = 'dados';
}

class EstadoFila {
  static const aguardando = 'aguardando';
  static const enviando = 'enviando';
  static const confirmado = 'confirmado';
  static const erro = 'erro';
}

/// Acima disso o arquivo sobe pelo envio resumível (TUS), em pedaços.
const limiteEnvioSimples = 2 * 1024 * 1024;

/// Tamanho de cada pedaço do envio resumível (o Supabase exige 6 MB).
const tamanhoPedacoTus = 6 * 1024 * 1024;

/// Quem está enviando "segura" o item por este tempo (renovado a cada pedaço);
/// se o app morrer no meio, outro processo retoma depois disso.
const reservaEnvio = Duration(minutes: 3);

/// Espera máxima entre tentativas.
const esperaMaxima = Duration(minutes: 30);

/// Puro (testável): espera antes da próxima tentativa, depois de [falhas]
/// falhas seguidas: 10 s (conexão que caiu no meio volta logo, 05/12/2026),
/// depois 30 s, 1 min, 2 min, 4 min… até 30 min. Nunca desiste.
Duration esperaBackoff(int falhas) {
  if (falhas <= 0) return Duration.zero;
  if (falhas == 1) return const Duration(seconds: 10);
  final segundos = 30 * pow(2, min(falhas - 2, 12)).toInt();
  return Duration(seconds: min(segundos, esperaMaxima.inSeconds));
}

/// Puro (testável): sem sinal, quanto o envio INTEIRO espera antes de tentar de novo: 10, 15, 20 e 30 s, nunca mais
/// que isso (22/12/2026: usava [esperaBackoff] e chegava a 30 min parado com a internet já de volta). Barato: com
/// quedas seguidas sobe um arquivo por vez, então cada tentativa sem sinal é um pedido só.
Duration esperaRede(int falhas) => falhas <= 0 ? Duration.zero : Duration(seconds: const [10, 15, 20, 30][min(falhas, 4) - 1]);

/// Puro (testável): quantas fotos/vídeos sobem ao mesmo tempo. Wi-Fi (rede
/// sem limite) 10; dados móveis ou rede desconhecida 8. Os dados da vistoria
/// sobem sempre um por vez, em ordem.
///
/// Adaptação: [falhasRede] = quedas de rede seguidas (zera no primeiro envio
/// que dá certo). 2 ou 3 quedas: metade (mínimo 2); 4 ou mais: um por vez.
/// Volta ao normal sozinho quando os envios voltam a dar certo.
int enviosSimultaneos({bool? wifi, int falhasRede = 0}) {
  final base = wifi == true ? 10 : 8; // 18/12/2026: a foto média tem ~380 KB; antes 6 e 4
  if (falhasRede >= 4) return 1;
  if (falhasRede >= 2) return max(2, base ~/ 2);
  return base;
}

/// Vistoria concluída com fotos ainda pendentes há mais que isto: as fotos sobem mesmo com "só Wi-Fi" (18/12/2026).
const esperaMaximaSoWifi = Duration(minutes: 15);

/// Puro (testável): as fotos podem subir agora? Sem "só Wi-Fi", com Wi-Fi, com envio forçado pelo escritório, ou com uma
/// vistoria concluída que já espera há [esperaMaximaSoWifi] ou mais ([concluidaParadaHa]; nulo = nenhuma parada).
bool fotosPodemSubir({
  required bool soWifi,
  required bool? wifi,
  bool forcando = false,
  Duration? concluidaParadaHa,
}) =>
    !soWifi || wifi == true || forcando || (concluidaParadaHa != null && concluidaParadaHa >= esperaMaximaSoWifi);

/// Os dados da vistoria (retrato) que mudaram esperam este tempo antes de
/// subir, para juntar várias mudanças seguidas (o vistoriador está
/// fotografando) num envio só. Nunca passa disso: depois da espera sobe.
const esperaJuntarDados = Duration(seconds: 4);

/// Puro (testável): espera antes de subir os dados de uma vistoria que mudou.
/// Sobe já quando a vistoria foi finalizada/concluída ou quando o vistoriador
/// pediu "Sincronizar" ([imediato]).
Duration esperaDosDados({required bool finalizada, bool imediato = false}) =>
    (finalizada || imediato) ? Duration.zero : esperaJuntarDados;

/// Puro (testável): de quanto em quanto tempo o app olha a fila. Com pendência
/// 5 s; sem pendência 10 s (uma mudança nos dados é vista em até 10 s e sobe
/// [esperaJuntarDados] depois: nunca fica mais de ~15 s parada com internet).
///
/// Com o app minimizado ([noFundo]) nada muda na tela: 30 s com pendência e 2 min sem (bateria, 22/12/2026). O envio que
/// já está em curso não para, e voltar ao app confere na hora.
Duration intervaloVarredura({required bool pendencia, bool noFundo = false}) => noFundo
    ? (pendencia ? const Duration(seconds: 30) : const Duration(minutes: 2))
    : (pendencia ? const Duration(seconds: 5) : const Duration(seconds: 10));

/// Puro (testável): de quanto em quanto tempo a varredura COMPLETA (fotos
/// novas, vistorias) roda: 30 s com pendência, 1 min sem.
Duration intervaloEnfileirar({required bool pendencia}) =>
    pendencia ? const Duration(seconds: 30) : const Duration(minutes: 1);

/// Puro (testável): depois de enviar, perguntar o tamanho ao Storage antes de
/// confirmar? Não no envio simples de primeira: o servidor confere sozinho ao
/// gravar a linha da foto (gatilho rv_app_fotos_conferir: arquivo ausente,
/// tamanho ou MD5 diferente → recusa e o app reenvia do zero). Sim no envio
/// resumível (TUS, eTag sem MD5) e nas repetições depois de falha.
bool precisaConferirTamanho({required bool simples, required int tentativas}) => !simples || tentativas > 0;

String _iso(DateTime d) => d.toUtc().toIso8601String();

/// Um item da fila.
class ItemFila {
  final String id;
  final String tipo;
  final String refId;
  final String vistoriaId;
  final String estado;
  final int tentativas;
  final DateTime? proximoEm;
  final String? erro;
  final String? urlUpload;
  final int offset;
  final String? hash;
  final DateTime atualizadoEm;

  const ItemFila({
    required this.id,
    required this.tipo,
    required this.refId,
    required this.vistoriaId,
    required this.estado,
    this.tentativas = 0,
    this.proximoEm,
    this.erro,
    this.urlUpload,
    this.offset = 0,
    this.hash,
    required this.atualizadoEm,
  });

  factory ItemFila.deMapa(Map<String, Object?> l) => ItemFila(
        id: l['id'] as String,
        tipo: l['tipo'] as String,
        refId: l['ref_id'] as String,
        vistoriaId: l['vistoria_id'] as String,
        estado: l['estado'] as String,
        tentativas: (l['tentativas'] as int?) ?? 0,
        proximoEm: l['proximo_em'] == null ? null : DateTime.parse(l['proximo_em'] as String),
        erro: l['erro'] as String?,
        urlUpload: l['url_upload'] as String?,
        offset: (l['offset'] as int?) ?? 0,
        hash: l['hash'] as String?,
        atualizadoEm: DateTime.parse(l['atualizado_em'] as String),
      );
}

/// Puro: id do item na fila (um por tipo e referência).
String idFila(String tipo, String refId) => '$tipo:$refId';

class FilaEnvio {
  final DatabaseExecutor db;

  FilaEnvio(this.db);

  /// Cria a tabela (pode chamar sempre; não apaga nada).
  static Future<void> preparar(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS fila_envio (
        id TEXT PRIMARY KEY,
        tipo TEXT NOT NULL,
        ref_id TEXT NOT NULL,
        vistoria_id TEXT NOT NULL,
        estado TEXT NOT NULL DEFAULT 'aguardando',
        tentativas INTEGER NOT NULL DEFAULT 0,
        proximo_em TEXT,
        erro TEXT,
        url_upload TEXT,
        "offset" INTEGER NOT NULL DEFAULT 0,
        hash TEXT,
        atualizado_em TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX IF NOT EXISTS fila_envio_estado ON fila_envio(estado, proximo_em)');
    await db.execute('CREATE INDEX IF NOT EXISTS fila_envio_vistoria ON fila_envio(vistoria_id)');
  }

  Future<ItemFila?> item(String id) async {
    final l = await db.query('fila_envio', where: 'id = ?', whereArgs: [id]);
    return l.isEmpty ? null : ItemFila.deMapa(l.first);
  }

  /// Põe na fila se ainda não está (idempotente). Devolve true se entrou agora.
  Future<bool> garantir(String tipo, String refId, String vistoriaId, {DateTime? agora}) async {
    final n = await db.rawInsert(
      'INSERT OR IGNORE INTO fila_envio (id, tipo, ref_id, vistoria_id, estado, atualizado_em) VALUES (?, ?, ?, ?, ?, ?)',
      [idFila(tipo, refId), tipo, refId, vistoriaId, EstadoFila.aguardando, _iso(agora ?? DateTime.now())],
    );
    return n > 0;
  }

  /// Volta o item para a fila (ex.: a vistoria mudou depois do último envio).
  /// [espera] > 0: só fica pronto depois desse tempo (juntar mudanças seguidas).
  Future<void> reabrir(String id, {DateTime? agora, Duration espera = Duration.zero}) {
    final t = agora ?? DateTime.now();
    return db.rawUpdate(
      'UPDATE fila_envio SET estado = ?, tentativas = 0, proximo_em = ?, erro = NULL, atualizado_em = ? WHERE id = ?',
      [EstadoFila.aguardando, espera > Duration.zero ? _iso(t.add(espera)) : null, _iso(t), id],
    );
  }

  /// Tira a espera de juntar mudanças de um item que está aguardando (sem
  /// falha anterior): sobe já. Não mexe em quem está em espera por falha.
  Future<void> adiantar(String id) => db.rawUpdate(
        'UPDATE fila_envio SET proximo_em = NULL WHERE id = ? AND estado = ? AND tentativas = 0 AND erro IS NULL',
        [id, EstadoFila.aguardando],
      );

  /// Dados de vistoria ainda não confirmados (para o resumo da gerência).
  Future<int> dadosPendentes() async {
    final l = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM fila_envio WHERE tipo = ? AND estado != ?', [TipoFila.dados, EstadoFila.confirmado]);
    return (l.first['n'] as int?) ?? 0;
  }

  /// Itens que já podem ser tentados: aguardando/erro com a hora vencida, ou
  /// "enviando" largado por um processo que morreu (reserva vencida).
  /// Ordem: dados (pequenos), fotos, miniaturas; mais antigos primeiro.
  Future<List<ItemFila>> devidos(DateTime agora, {Set<String>? tipos, int limite = 50}) async {
    final a = _iso(agora);
    final filtroTipo = tipos == null || tipos.isEmpty ? '' : 'AND tipo IN (${List.filled(tipos.length, '?').join(', ')})';
    final l = await db.rawQuery('''
      SELECT * FROM fila_envio
      WHERE ((estado IN (?, ?) AND (proximo_em IS NULL OR proximo_em <= ?))
             OR (estado = ? AND atualizado_em <= ?))
      $filtroTipo
      ORDER BY CASE tipo WHEN 'dados' THEN 0 WHEN 'foto' THEN 1 ELSE 2 END, atualizado_em
      LIMIT ?''', [
      EstadoFila.aguardando,
      EstadoFila.erro,
      a,
      EstadoFila.enviando,
      _iso(agora.subtract(reservaEnvio)),
      ...?tipos,
      limite,
    ]);
    return l.map(ItemFila.deMapa).toList();
  }

  /// Quanto falta para o próximo item ficar pronto (nulo = nada pendente).
  Future<Duration?> proximaEspera(DateTime agora, {Set<String>? tipos}) async {
    final filtroTipo = tipos == null || tipos.isEmpty ? '' : 'AND tipo IN (${List.filled(tipos.length, '?').join(', ')})';
    final l = await db.rawQuery(
        'SELECT MIN(COALESCE(proximo_em, \'\')) AS p FROM fila_envio WHERE estado != ? $filtroTipo',
        [EstadoFila.confirmado, ...?tipos]);
    final p = l.first['p'] as String?;
    if (p == null) return null;
    if (p.isEmpty) return Duration.zero;
    final d = DateTime.parse(p).difference(agora);
    return d.isNegative ? Duration.zero : d;
  }

  /// Segura o item para este processo. Falso se outro já está enviando.
  Future<bool> reservar(String id, DateTime agora) async {
    final n = await db.rawUpdate(
      'UPDATE fila_envio SET estado = ?, atualizado_em = ? WHERE id = ? AND (estado != ? OR atualizado_em <= ?) AND estado != ?',
      [EstadoFila.enviando, _iso(agora), id, EstadoFila.enviando, _iso(agora.subtract(reservaEnvio)), EstadoFila.confirmado],
    );
    return n > 0;
  }

  /// Guarda até onde o envio resumível chegou (e renova a reserva).
  Future<void> salvarProgresso(String id, String? urlUpload, int offset, DateTime agora) => db.rawUpdate(
        'UPDATE fila_envio SET url_upload = ?, "offset" = ?, atualizado_em = ? WHERE id = ?',
        [urlUpload, offset, _iso(agora), id],
      );

  Future<void> confirmar(String id, DateTime agora, {String? hash}) => db.rawUpdate(
        'UPDATE fila_envio SET estado = ?, erro = NULL, proximo_em = NULL, tentativas = 0, url_upload = NULL, '
        '"offset" = 0, hash = COALESCE(?, hash), atualizado_em = ? WHERE id = ?',
        [EstadoFila.confirmado, hash, _iso(agora), id],
      );

  /// Falhou: agenda nova tentativa com espera crescente. [permanente] = não
  /// adianta repetir logo (arquivo sumiu, servidor recusou): fica 'erro' com a
  /// mensagem, tenta de novo só de vez em quando e não trava o resto.
  /// [contar] = falso quando não foi culpa do item (sem login): não aumenta a espera.
  Future<void> falhar(String id, DateTime agora, String mensagem, {bool permanente = false, bool contar = true}) async {
    final atual = await item(id);
    if (atual == null) return;
    final falhas = contar ? atual.tentativas + 1 : atual.tentativas;
    final espera = permanente ? esperaMaxima : (contar ? esperaBackoff(falhas) : const Duration(minutes: 1));
    await db.rawUpdate(
      'UPDATE fila_envio SET estado = ?, tentativas = ?, proximo_em = ?, erro = ?, atualizado_em = ? WHERE id = ?',
      [permanente ? EstadoFila.erro : EstadoFila.aguardando, falhas, _iso(agora.add(espera)), mensagem, _iso(agora), id],
    );
  }

  /// Fotos e vídeos ainda não confirmados (para o aviso "Enviando N fotos…").
  Future<int> arquivosPendentes() async {
    final l = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM fila_envio WHERE tipo = ? AND estado != ?', [TipoFila.foto, EstadoFila.confirmado]);
    return (l.first['n'] as int?) ?? 0;
  }

  Future<void> remover(String id) => db.delete('fila_envio', where: 'id = ?', whereArgs: [id]);

  /// "Tentar agora": tudo que não foi confirmado fica pronto já.
  Future<void> tentarTodosAgora() => db.rawUpdate(
        'UPDATE fila_envio SET proximo_em = NULL, estado = CASE WHEN estado = ? THEN ? ELSE estado END WHERE estado != ?',
        [EstadoFila.erro, EstadoFila.aguardando, EstadoFila.confirmado],
      );
}

// ---------------------------------------------------------------------------
// Conversa com o servidor (Storage e tabelas), só com package:http: funciona
// igual com o app aberto e na tarefa de segundo plano.
// ---------------------------------------------------------------------------

/// O que o servidor devolveu sobre a linha da vistoria (conferência do envio).
@immutable
class ConferenciaVistoria {
  final String id;
  final String? snapshotHash;
  final int totalFotos;

  /// `atualizado_em` da linha no servidor (ver [servidorNaoGravou]).
  final DateTime? atualizadoEm;

  const ConferenciaVistoria(
      {required this.id, required this.snapshotHash, required this.totalFotos, this.atualizadoEm});
}

/// Puro (testável): o que está no servidor bate com o que este celular mandou?
/// Confere o id, o retrato (hash) e a contagem de fotos. [conferencia] nulo =
/// o servidor não tem a vistoria (sumiu): nunca pode contar como enviada.
bool vistoriaConfere(ConferenciaVistoria? conferencia,
        {required String id, required String hash, required int totalFotos}) =>
    conferencia != null &&
    conferencia.id == id &&
    conferencia.snapshotHash == hash &&
    conferencia.totalFotos == totalFotos;

/// Puro: o servidor respondeu "gravado" mas manteve a linha antiga (o `atualizado_em` não é o que saiu daqui). É a
/// trava do escritório (vistoria assumida ou liberada): repetir logo só gasta bateria e dados.
bool servidorNaoGravou(ConferenciaVistoria? c, DateTime enviado) {
  final la = c?.atualizadoEm;
  return la != null && la.difference(enviado).abs() > const Duration(minutes: 1);
}

const avisoVistoriaTravada = 'O escritório travou esta vistoria no sistema. O que mudou depois está guardado no '
    'celular: fale com o escritório.';

/// Falha de envio já traduzida para o vistoriador.
class ErroEnvio implements Exception {
  final String mensagem;

  /// Não adianta repetir logo (ex.: arquivo sumiu, servidor recusou).
  final bool permanente;

  /// Falta login (não é culpa do item).
  final bool semLogin;

  const ErroEnvio(this.mensagem, {this.permanente = false, this.semLogin = false});

  @override
  String toString() => mensagem;
}

/// Puro (testável): traduz a resposta de erro do servidor. Erros de rede e do
/// servidor (5xx, 429, 408) são passageiros; 413 e recusas são permanentes.
ErroEnvio erroDeResposta(int status, String corpo, {String oQue = 'o arquivo'}) {
  var codigo = status;
  var detalhe = '';
  try {
    final j = jsonDecode(corpo);
    if (j is Map) {
      codigo = int.tryParse('${j['statusCode'] ?? ''}') ?? status;
      detalhe = '${j['message'] ?? j['error'] ?? ''}';
    }
  } catch (_) {
    detalhe = corpo.length > 160 ? corpo.substring(0, 160) : corpo;
  }
  final d = detalhe.toLowerCase();
  if (codigo == 413 || status == 413 || d.contains('too large') || d.contains('exceeded the maximum')) {
    return ErroEnvio('$oQue é maior que o limite do servidor. Avise o escritório (limite de arquivo no Storage).',
        permanente: true);
  }
  if (status == 401 || codigo == 401 || d.contains('jwt expired')) {
    return const ErroEnvio('Login vencido; renovando e tentando de novo.');
  }
  if (status == 408 || status == 429 || status >= 500 || codigo == 429 || codigo >= 500) {
    return const ErroEnvio('O servidor está ocupado; tentando de novo sozinho.');
  }
  if (codigo == 403 || status == 403 || d.contains('row-level security') || d.contains('unauthorized')) {
    return const ErroEnvio('O servidor recusou o envio (permissão). Avise o escritório.', permanente: true);
  }
  if (d.contains('bucket not found') || d.contains('could not find the') || d.contains('does not exist')) {
    return const ErroEnvio('O servidor ainda não está preparado para receber as fotos. Avise o escritório.',
        permanente: true);
  }
  return ErroEnvio('O servidor recusou $oQue ($codigo${detalhe.isEmpty ? '' : ': $detalhe'}).', permanente: true);
}

/// Puro (testável): falha de rede (sem internet, conexão caiu, demorou).
bool erroDeRede(Object e) =>
    e is SocketException ||
    e is TimeoutException ||
    e is http.ClientException ||
    e is HttpException ||
    e is HandshakeException;

class ServidorNuvem {
  final http.Client cliente;
  final String url;
  final String chaveAnon;

  /// Token do login (nulo = sem login ou vencido sem poder renovar).
  final Future<String?> Function() token;

  static const bucket = 'vistorias';
  static const _curto = Duration(seconds: 30);
  static const _longo = Duration(minutes: 3);

  ServidorNuvem({required this.cliente, required this.url, required this.chaveAnon, required this.token});

  Future<Map<String, String>> cabecalhos([Map<String, String> extra = const {}]) async {
    final t = await token();
    if (t == null) throw const ErroEnvio('Entre para enviar', semLogin: true);
    return {'apikey': chaveAnon, 'Authorization': 'Bearer $t', ...extra};
  }

  Uri _objeto(String caminho, {String prefixo = 'object'}) =>
      Uri.parse('$url/storage/v1/$prefixo/$bucket/${caminho.split('/').map(Uri.encodeComponent).join('/')}');

  /// Envio simples (sobrescreve se já existe: repetir é seguro).
  Future<void> enviarSimples(String caminho, List<int> bytes, String tipoConteudo) async {
    final r = await cliente
        .post(_objeto(caminho),
            headers: await cabecalhos({'Content-Type': tipoConteudo, 'x-upsert': 'true', 'cache-control': 'max-age=3600'}),
            body: bytes)
        .timeout(_longo);
    if (r.statusCode < 200 || r.statusCode >= 300) throw erroDeResposta(r.statusCode, r.body);
  }

  /// Tamanho do arquivo guardado no servidor (nulo = não existe).
  Future<int?> tamanhoNoServidor(String caminho) async {
    final r = await cliente.get(_objeto(caminho, prefixo: 'object/info'), headers: await cabecalhos()).timeout(_curto);
    if (r.statusCode == 404 || (r.statusCode == 400 && r.body.contains('404'))) return null;
    if (r.statusCode >= 200 && r.statusCode < 300) {
      final j = jsonDecode(r.body);
      final t = j is Map ? (j['size'] ?? (j['metadata'] is Map ? j['metadata']['size'] : null)) : null;
      if (t is num) return t.toInt();
    }
    // Reserva: o tamanho pelo cabeçalho do próprio arquivo.
    final h = await cliente.head(_objeto(caminho, prefixo: 'object/authenticated'), headers: await cabecalhos()).timeout(_curto);
    if (h.statusCode == 404 || h.statusCode == 400) return null;
    if (h.statusCode < 200 || h.statusCode >= 300) throw erroDeResposta(h.statusCode, h.body);
    return int.tryParse(h.headers['content-length'] ?? '');
  }

  /// Baixa um arquivo do bucket (nulo = não existe).
  Future<List<int>?> baixar(String caminho) async {
    final r = await cliente.get(_objeto(caminho, prefixo: 'object/authenticated'), headers: await cabecalhos()).timeout(_longo);
    if (r.statusCode == 404 || (r.statusCode == 400 && r.body.contains('not_found'))) return null;
    if (r.statusCode == 400 && r.body.contains('"404"')) return null;
    if (r.statusCode < 200 || r.statusCode >= 300) throw erroDeResposta(r.statusCode, r.body, oQue: 'a foto');
    return r.bodyBytes;
  }

  /// Grava (ou atualiza) linhas numa tabela do servidor pela chave `id`.
  Future<void> gravar(String tabela, List<Map<String, Object?>> linhas) async {
    final r = await cliente
        .post(Uri.parse('$url/rest/v1/$tabela?on_conflict=id'),
            headers: await cabecalhos({
              'Content-Type': 'application/json',
              'Prefer': 'resolution=merge-duplicates,return=minimal',
            }),
            body: jsonEncode(linhas))
        .timeout(_curto);
    if (r.statusCode < 200 || r.statusCode >= 300) throw erroDeResposta(r.statusCode, r.body, oQue: 'os dados');
  }

  /// Lê de volta a linha da vistoria no servidor para CONFERIR que ela chegou
  /// mesmo (21/12/2026: vistoria que sumiu em silêncio com as fotos no ar).
  /// Nulo = o servidor não tem essa vistoria. Nunca confie só no "200 OK" do
  /// gravar: a resposta pode vir boa sem a linha ficar lá.
  Future<ConferenciaVistoria?> conferirVistoria(String id) async {
    final r = await cliente
        .get(
            Uri.parse('$url/rest/v1/app_vistorias?id=eq.$id'
                '&select=id,snapshot_hash,total_fotos,atualizado_em'),
            headers: await cabecalhos({'Accept': 'application/json'}))
        .timeout(_curto);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw erroDeResposta(r.statusCode, r.body, oQue: 'a conferência da vistoria');
    }
    final j = jsonDecode(r.body);
    if (j is! List || j.isEmpty) return null;
    final l = (j.first as Map).cast<String, Object?>();
    return ConferenciaVistoria(
      id: '${l['id'] ?? ''}',
      snapshotHash: l['snapshot_hash'] as String?,
      totalFotos: (l['total_fotos'] as num?)?.toInt() ?? 0,
      atualizadoEm: DateTime.tryParse('${l['atualizado_em'] ?? ''}'),
    );
  }

  /// Ids das fotos desta vistoria que o servidor tem e conferiu (tamanho e MD5). Lança erro sem resposta.
  Future<Set<String>> fotosConfirmadas(String vistoriaId) async {
    final ids = <String>{};
    for (var de = 0;; de += 1000) {
      final r = await cliente
          .get(
              Uri.parse('$url/rest/v1/app_fotos?vistoria_id=eq.$vistoriaId&confirmada=is.true'
                  '&select=id&order=id&limit=1000&offset=$de'),
              headers: await cabecalhos({'Accept': 'application/json'}))
          .timeout(_curto);
      if (r.statusCode < 200 || r.statusCode >= 300) {
        throw erroDeResposta(r.statusCode, r.body, oQue: 'a conferência das fotos');
      }
      final l = jsonDecode(r.body) as List;
      ids.addAll([for (final f in l) '${(f as Map)['id']}']);
      if (l.length < 1000) return ids;
    }
  }

  /// Chama uma função do servidor (RPC).
  Future<Object?> rpc(String nome, Map<String, Object?> parametros) async {
    final r = await cliente
        .post(Uri.parse('$url/rest/v1/rpc/$nome'),
            headers: await cabecalhos({'Content-Type': 'application/json'}), body: jsonEncode(parametros))
        .timeout(_curto);
    if (r.statusCode < 200 || r.statusCode >= 300) throw erroDeResposta(r.statusCode, r.body, oQue: 'o pedido');
    return r.body.isEmpty ? null : jsonDecode(r.body);
  }

  ClienteTus tus() => ClienteTus(
        cliente: cliente,
        endpoint: Uri.parse('$url/storage/v1/upload/resumable'),
        cabecalhos: () => cabecalhos({'x-upsert': 'true'}),
      );
}

// ---------------------------------------------------------------------------
// Envio resumível (protocolo TUS do Supabase Storage).
// ---------------------------------------------------------------------------

/// Puro (testável): cabeçalho Upload-Metadata do TUS (chave + valor em base64).
String metadadosTus(Map<String, String> valores) =>
    valores.entries.map((e) => '${e.key} ${base64.encode(utf8.encode(e.value))}').join(',');

/// Puro (testável): próximo pedaço a enviar a partir de [offset] (fim exclusivo).
({int inicio, int fim}) proximoPedaco(int offset, int total, {int tamanho = tamanhoPedacoTus}) =>
    (inicio: offset, fim: min(offset + tamanho, total));

class ClienteTus {
  final http.Client cliente;
  final Uri endpoint;
  final Future<Map<String, String>> Function() cabecalhos;

  static const _versao = {'Tus-Resumable': '1.0.0'};
  static const _tempo = Duration(minutes: 3);

  ClienteTus({required this.cliente, required this.endpoint, required this.cabecalhos});

  /// Cria o envio no servidor e devolve o endereço dele (para continuar depois).
  Future<String> criar({required String bucket, required String objeto, required int tamanho, required String tipoConteudo}) async {
    final r = await cliente
        .post(endpoint,
            headers: {
              ...await cabecalhos(),
              ..._versao,
              'Upload-Length': '$tamanho',
              'Upload-Metadata': metadadosTus({
                'bucketName': bucket,
                'objectName': objeto,
                'contentType': tipoConteudo,
                'cacheControl': '3600',
              }),
            })
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 201 && r.statusCode != 200) throw erroDeResposta(r.statusCode, r.body, oQue: 'o vídeo');
    final local = r.headers['location'];
    if (local == null || local.isEmpty) throw const ErroEnvio('O servidor não abriu o envio do vídeo; tentando de novo.');
    return endpoint.resolve(local).toString();
  }

  /// Até onde o servidor já recebeu. Nulo = esse envio não existe mais (venceu).
  Future<int?> deslocamento(String url) async {
    final r = await cliente.head(Uri.parse(url), headers: {...await cabecalhos(), ..._versao}).timeout(const Duration(seconds: 30));
    if (r.statusCode == 404 || r.statusCode == 410 || r.statusCode == 403) return null;
    if (r.statusCode < 200 || r.statusCode >= 300) throw erroDeResposta(r.statusCode, r.body, oQue: 'o vídeo');
    return int.tryParse(r.headers['upload-offset'] ?? '');
  }

  /// Manda um pedaço a partir de [offset]; devolve o novo deslocamento.
  Future<int> enviarPedaco(String url, int offset, List<int> dados) async {
    final r = await cliente
        .patch(Uri.parse(url),
            headers: {
              ...await cabecalhos(),
              ..._versao,
              'Upload-Offset': '$offset',
              'Content-Type': 'application/offset+octet-stream',
            },
            body: dados)
        .timeout(_tempo);
    if (r.statusCode == 409) {
      // Deslocamento diferente do servidor: quem chamou pergunta de novo (HEAD).
      throw const ErroEnvio('Retomando o vídeo do ponto certo.');
    }
    if (r.statusCode != 204 && r.statusCode != 200) throw erroDeResposta(r.statusCode, r.body, oQue: 'o vídeo');
    return int.tryParse(r.headers['upload-offset'] ?? '') ?? offset + dados.length;
  }

  /// Envia o arquivo inteiro, retomando de [urlSalva] quando houver. [ler]
  /// devolve os bytes de [inicio] a [fim]; [aoAvancar] guarda o progresso
  /// (endereço + deslocamento) a cada pedaço aceito.
  Future<void> enviar({
    required String bucket,
    required String objeto,
    required int tamanho,
    required String tipoConteudo,
    required Future<List<int>> Function(int inicio, int fim) ler,
    required Future<void> Function(String url, int offset) aoAvancar,
    String? urlSalva,
  }) async {
    String? url = urlSalva;
    int? offset;
    if (url != null) offset = await deslocamento(url);
    if (url == null || offset == null) {
      url = await criar(bucket: bucket, objeto: objeto, tamanho: tamanho, tipoConteudo: tipoConteudo);
      offset = 0;
    }
    await aoAvancar(url, offset);
    while (offset! < tamanho) {
      final pedaco = proximoPedaco(offset, tamanho);
      final novo = await enviarPedaco(url, offset, await ler(pedaco.inicio, pedaco.fim));
      if (novo <= offset) throw const ErroEnvio('O servidor não aceitou o pedaço do vídeo; tentando de novo.');
      offset = novo;
      await aoAvancar(url, offset);
    }
  }
}
