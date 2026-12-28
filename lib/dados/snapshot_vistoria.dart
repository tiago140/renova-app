import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../dominio/termo.dart';
import 'banco.dart';

/// Versão do formato do snapshot (sobe quando o formato mudar de um jeito que
/// um app antigo não consiga ler).
const versaoSnapshot = 1;

/// Vistoria em equipe: subpasta deste membro no Storage, por vistoria
/// (preenchido por EquipeVistoria; vazio = vistoria de um vistoriador só).
final pastasEquipe = <String, String>{};

/// Puro (testável): onde a foto (ou vídeo) fica no Storage: `{vistoria}/{foto}.jpg|.mp4`;
/// na vistoria em equipe, `{vistoria}/{membro}/{foto}.jpg|.mp4`.
String caminhoNoServidor(String vistoriaId, String fotoId, {bool video = false}) {
  final membro = pastasEquipe[vistoriaId];
  return '$vistoriaId/${membro == null ? '' : '$membro/'}$fotoId.${video ? 'mp4' : 'jpg'}';
}

/// Puro (testável): miniatura no Storage, ao lado da foto: `{vistoria}/{foto}.mini.jpg`.
String miniaturaNoServidor(String caminhoServidor) => '${p.withoutExtension(caminhoServidor)}.mini.jpg';

/// Tabelas desta parte (fotos e vistorias que vieram de outro celular). Ficam
/// fora da sincronização de ida: o que foi baixado nunca é reenviado.
Future<void> prepararTabelasRemotas(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS foto_remota (
      foto_id TEXT PRIMARY KEY,
      vistoria_id TEXT NOT NULL,
      storage_path TEXT NOT NULL
    )''');
  await db.execute('CREATE INDEX IF NOT EXISTS foto_remota_vistoria ON foto_remota(vistoria_id)');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS vistoria_remota (
      vistoria_id TEXT PRIMARY KEY,
      baixada_em TEXT NOT NULL
    )''');
}

/// Puro (testável): só as colunas que existem na tabela deste celular (um
/// snapshot de um app mais novo pode trazer colunas que este ainda não tem).
Map<String, Object?> filtrarColunas(Map<String, Object?> linha, Set<String> colunas) => {
      for (final e in linha.entries)
        if (colunas.contains(e.key)) e.key: e.value,
    };

/// Puro (testável): impressão digital do snapshot (muda quando qualquer campo muda).
String hashSnapshot(Map<String, Object?> snapshot) =>
    sha256.convert(utf8.encode(jsonEncode(snapshot))).toString();

/// Lê a vistoria inteira, com todas as colunas, como está no banco: vistoria,
/// ambientes, itens, medidores e fotos (o caminho local vira `storage_path`).
/// Serve para guardar no servidor e montar de novo em outro celular.
Future<Map<String, Object?>> exportarVistoria(Banco banco, String vistoriaId) async {
  final db = banco.db;
  final v = await db.query('vistoria', where: 'id = ?', whereArgs: [vistoriaId]);
  if (v.isEmpty) throw StateError('Vistoria $vistoriaId não existe neste celular.');
  final ambientes = await db.query('ambiente', where: 'vistoria_id = ?', whereArgs: [vistoriaId], orderBy: 'ordem, id');
  final itens = await db.rawQuery(
      'SELECT item.* FROM item JOIN ambiente ON ambiente.id = item.ambiente_id '
      'WHERE ambiente.vistoria_id = ? ORDER BY item.ambiente_id, item.ordem, item.id',
      [vistoriaId]);
  final medidores = await db.query('medidor', where: 'vistoria_id = ?', whereArgs: [vistoriaId], orderBy: 'tipo');
  final fotos = await db.query('foto', where: 'vistoria_id = ?', whereArgs: [vistoriaId], orderBy: 'capturada_em, id');
  // Só quando existe: vistoria sem termo mantém o mesmo hash (não reenvia à toa).
  final termo = Termo.deTexto(v.first['termo'] as String?);
  // Saída livre (entrada de terceiros): o painel trata como registro, sem comparar com a entrada. Só entra quando é
  // verdade: as demais vistorias mantêm o mesmo snapshot e o mesmo hash.
  final vistoriaMapa = vistoriaParaSnapshot(v.first);
  if (await banco.saidaLivre(vistoriaId)) vistoriaMapa['livre'] = true;
  return {
    'versao': versaoSnapshot,
    'vistoria': vistoriaMapa,
    'ambientes': [for (final l in ambientes) Map<String, Object?>.of(l)],
    'itens': [for (final l in itens) itemParaSnapshot(l)],
    'termo': ?termo?.paraMapa(),
    'medidores': [for (final l in medidores) medidorParaSnapshot(l)],
    'fotos': [for (final l in fotos) _fotoParaSnapshot(l)],
  };
}

/// Puro (testável): a linha da vistoria no snapshot. Sem código RV
/// (`codigo_rv` nulo) e sem "onde estão as chaves" (`local_chaves` vazio), a
/// chave fica de fora: vistorias antigas mantêm o mesmo hash (não reenviam à toa).
Map<String, Object?> vistoriaParaSnapshot(Map<String, Object?> l) => Map<String, Object?>.of(l)
  ..removeWhere((k, v) =>
      k == 'livre' || // `livre: true` entra abaixo, só quando é saída livre
      k == 'termo' || // vai na raiz do snapshot, como no iPhone
      (k == 'codigo_rv' && v == null) ||
      (k == 'local_chaves' && (v == null || v == '')) ||
      (k == 'garantia' && (v == null || v == '')));

/// Puro (testável): item no snapshot. `extra` (item a mais na saída) só vai quando é 1: os outros itens saem como
/// antes (vistorias antigas mantêm o mesmo hash).
Map<String, Object?> itemParaSnapshot(Map<String, Object?> l) =>
    Map<String, Object?>.of(l)..removeWhere((k, v) => k == 'extra' && (v == null || v == 0));

/// Puro (testável): medidor no snapshot. `sem_acesso` (1) e
/// `motivo_sem_acesso` só vão quando o vistoriador marcou "Sem acesso": o
/// medidor normal sai como antes (vistorias antigas mantêm o mesmo hash).
Map<String, Object?> medidorParaSnapshot(Map<String, Object?> l) => Map<String, Object?>.of(l)
  ..removeWhere((k, v) =>
      (k == 'sem_acesso' && (v == null || v == 0)) || (k == 'motivo_sem_acesso' && (v == null || v == '')));

/// Caminho do celular não serve em outro aparelho; "enviada_em" muda a cada
/// foto confirmada e faria o snapshot ser reenviado à toa.
Map<String, Object?> _fotoParaSnapshot(Map<String, Object?> l) {
  final m = Map<String, Object?>.of(l)
    ..remove('caminho')
    ..remove('enviada_em');
  m['storage_path'] = caminhoNoServidor(l['vistoria_id'] as String, l['id'] as String, video: l['midia'] == 'video');
  return m;
}

/// Grava no banco deste celular uma vistoria baixada do servidor (substitui se
/// já tinha sido baixada antes). As fotos ficam registradas com o caminho onde
/// serão guardadas quando forem abertas ([pastaFotos] = pasta interna do app,
/// a mesma do cofre) e com o endereço no servidor em `foto_remota`.
/// Devolve o id da vistoria.
Future<String> importarVistoria(Banco banco, Map<String, Object?> snapshot, {required String pastaFotos}) async {
  final versao = (snapshot['versao'] as num?)?.toInt() ?? 0;
  if (versao < 1 || versao > versaoSnapshot) {
    throw const FormatException('Esta vistoria foi salva por uma versão mais nova do app. Atualize o app.');
  }
  final vistoria = Map<String, Object?>.of((snapshot['vistoria'] as Map).cast<String, Object?>());
  final id = vistoria['id'] as String;
  List<Map<String, Object?>> lista(String chave) =>
      [for (final l in (snapshot[chave] as List? ?? const [])) (l as Map).cast<String, Object?>()];

  final db = banco.db;
  await prepararTabelasRemotas(db);
  Future<Set<String>> colunas(String tabela) async =>
      {for (final c in await db.rawQuery('PRAGMA table_info($tabela)')) c['name'] as String};
  final cols = {for (final t in const ['vistoria', 'ambiente', 'item', 'medidor', 'foto']) t: await colunas(t)};
  final agora = DateTime.now().toUtc().toIso8601String();

  await db.transaction((txn) async {
    // Baixada de novo: tira a versão antiga inteira (itens apagados lá somem aqui).
    final antiga = await txn.query('vistoria_remota', where: 'vistoria_id = ?', whereArgs: [id]);
    if (antiga.isNotEmpty) {
      await txn.rawDelete('DELETE FROM item WHERE ambiente_id IN (SELECT id FROM ambiente WHERE vistoria_id = ?)', [id]);
      for (final t in const ['ambiente', 'medidor', 'foto', 'foto_remota']) {
        await txn.delete(t, where: 'vistoria_id = ?', whereArgs: [id]);
      }
    }
    // A agenda é de quem fez a vistoria; aqui ela é só consulta.
    vistoria['agenda_id'] = null;
    await txn.insert('vistoria', filtrarColunas(vistoria, cols['vistoria']!), conflictAlgorithm: ConflictAlgorithm.replace);
    for (final a in lista('ambientes')) {
      await txn.insert('ambiente', filtrarColunas(a, cols['ambiente']!), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final i in lista('itens')) {
      await txn.insert('item', filtrarColunas(i, cols['item']!), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final m in lista('medidores')) {
      await txn.insert('medidor', filtrarColunas(m, cols['medidor']!), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final f in lista('fotos')) {
      final fotoId = f['id'] as String;
      final video = f['midia'] == 'video';
      final servidor = (f['storage_path'] as String?) ?? caminhoNoServidor(id, fotoId, video: video);
      final linha = Map<String, Object?>.of(f)
        ..['caminho'] = p.join(pastaFotos, 'vistorias', id, 'fotos', '$fotoId.${video ? 'mp4' : 'jpg'}')
        // Já está no servidor: nunca entra na fila de envio deste celular.
        ..['enviada_em'] = agora;
      await txn.insert('foto', filtrarColunas(linha, cols['foto']!), conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('foto_remota', {'foto_id': fotoId, 'vistoria_id': id, 'storage_path': servidor},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await txn.insert('vistoria_remota', {'vistoria_id': id, 'baixada_em': agora},
        conflictAlgorithm: ConflictAlgorithm.replace);
  });
  return id;
}
