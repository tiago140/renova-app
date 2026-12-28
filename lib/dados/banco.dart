import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../dominio/catalogo.dart';
import '../dominio/galeria_camera.dart';
import '../dominio/informativo.dart';
import '../dominio/modelos.dart';
import '../dominio/termo.dart';
import '../dominio/modelos_painel.dart';
import '../dominio/nome_digitado.dart';
import '../dominio/repetidas.dart';
import '../dominio/revisao.dart';
import 'cofre_fotos.dart';
import 'entrada_saida.dart';
import 'estrutura_entrada.dart';

/// Banco local do app (SQLite). Tudo fica no celular até o envio; cada foto
/// entra como "pendente" e só sai desse estado quando o servidor confirmar o hash.
class Banco implements RegistroFotos {
  final Database db;
  final _uuid = const Uuid();

  Banco._(this.db);

  /// [caminho] só nos testes (banco em memória); no app fica a pasta padrão.
  static Future<Banco> abrir({String? caminho}) async {
    caminho ??= p.join(await getDatabasesPath(), 'renova_vistoria.db');
    final db = await openDatabase(
      caminho,
      version: 18,
      onCreate: (db, _) async {
        await _criarV1(db);
        await _migrarV2(db);
        await _migrarV3(db);
        await _migrarV4(db);
        await _migrarV5(db);
        await _migrarV6(db);
        await _migrarV7(db);
        await _migrarV8(db);
        await _migrarV9(db);
        await _migrarV10(db);
        await _migrarV11(db);
        await _migrarV12(db);
        await _migrarV13(db);
        await _migrarV14(db);
        await _migrarV15(db);
        await _migrarV16(db);
        await _migrarV17(db);
        await _migrarV18(db);
      },
      onUpgrade: (db, de, _) async {
        if (de < 2) await _migrarV2(db);
        if (de < 3) await _migrarV3(db);
        if (de < 4) await _migrarV4(db);
        if (de < 5) await _migrarV5(db);
        if (de < 6) await _migrarV6(db);
        if (de < 7) await _migrarV7(db);
        if (de < 8) await _migrarV8(db);
        if (de < 9) await _migrarV9(db);
        if (de < 10) await _migrarV10(db);
        if (de < 11) await _migrarV11(db);
        if (de < 12) await _migrarV12(db);
        if (de < 13) await _migrarV13(db);
        if (de < 14) await _migrarV14(db);
        if (de < 15) await _migrarV15(db);
        if (de < 16) await _migrarV16(db);
        if (de < 17) await _migrarV17(db);
        if (de < 18) await _migrarV18(db);
      },
    );
    return Banco._(db);
  }

  static Future<void> _criarV1(Database db) async {
    await db.execute('''
      CREATE TABLE vistoria (
        id TEXT PRIMARY KEY,
        endereco TEXT,
        tipo TEXT,
        inicio TEXT NOT NULL,
        fim TEXT
      )''');
    await db.execute('''
      CREATE TABLE foto (
        id TEXT PRIMARY KEY,
        vistoria_id TEXT NOT NULL,
        ambiente TEXT NOT NULL,
        item TEXT NOT NULL,
        caminho TEXT NOT NULL,
        sha256 TEXT NOT NULL,
        bytes INTEGER NOT NULL,
        capturada_em TEXT NOT NULL,
        lente TEXT NOT NULL,
        enviada_em TEXT
      )''');
    await db.execute('CREATE INDEX foto_pendente ON foto(vistoria_id, enviada_em)');
  }

  /// v2: estrutura do app atual (ambientes, itens, medidores) e foto ligada ao item.
  static Future<void> _migrarV2(Database db) async {
    // A tabela da v1 exigia "inicio"; na agenda a vistoria existe antes de começar.
    await db.execute('''
      CREATE TABLE vistoria_v2 (
        id TEXT PRIMARY KEY,
        endereco TEXT,
        tipo TEXT,
        agendada_para TEXT,
        solicitante TEXT,
        vistoriador TEXT,
        latitude REAL,
        longitude REAL,
        raio_m INTEGER NOT NULL DEFAULT 300,
        excecao_local INTEGER NOT NULL DEFAULT 0,
        inicio TEXT,
        fim TEXT,
        status TEXT NOT NULL DEFAULT 'agendada'
      )''');
    // A vistoria fixa da versão 0.1 vira uma vistoria normal da agenda.
    await db.execute('''
      INSERT INTO vistoria_v2 (id, endereco, tipo, agendada_para, inicio, fim, status)
      SELECT id, endereco, tipo, inicio, inicio, fim, 'emAndamento' FROM vistoria''');
    await db.execute('DROP TABLE vistoria');
    await db.execute('ALTER TABLE vistoria_v2 RENAME TO vistoria');
    for (final col in ["item_id TEXT NOT NULL DEFAULT 'legado'", "origem TEXT NOT NULL DEFAULT 'app'", 'origem_id TEXT', 'marcacao TEXT']) {
      await db.execute('ALTER TABLE foto ADD COLUMN $col');
    }
    await db.execute('CREATE INDEX foto_item ON foto(item_id)');
    await db.execute('''
      CREATE TABLE ambiente (
        id TEXT PRIMARY KEY,
        vistoria_id TEXT NOT NULL,
        nome TEXT NOT NULL,
        complemento TEXT NOT NULL DEFAULT '',
        observacao TEXT NOT NULL DEFAULT '',
        ordem INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE item (
        id TEXT PRIMARY KEY,
        ambiente_id TEXT NOT NULL,
        nome TEXT NOT NULL,
        quantidade INTEGER NOT NULL DEFAULT 1,
        material TEXT NOT NULL DEFAULT '',
        pintura TEXT NOT NULL DEFAULT '',
        cor TEXT NOT NULL DEFAULT '',
        estado TEXT NOT NULL DEFAULT '',
        descricao TEXT NOT NULL DEFAULT '',
        ordem INTEGER NOT NULL,
        subitem INTEGER NOT NULL DEFAULT 0,
        cantos INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE medidor (
        vistoria_id TEXT NOT NULL,
        tipo TEXT NOT NULL,
        ligado INTEGER,
        numero TEXT NOT NULL DEFAULT '',
        leitura TEXT NOT NULL DEFAULT '',
        PRIMARY KEY (vistoria_id, tipo)
      )''');
  }

  /// v3: subitem pendurado no item principal; vídeo; fotos repetidas; foto editada.
  static Future<void> _migrarV3(Database db) async {
    await db.execute('ALTER TABLE item ADD COLUMN pai_id TEXT');
    for (final col in [
      "midia TEXT NOT NULL DEFAULT 'foto'",
      'duracao_ms INTEGER',
      'assinatura INTEGER',
      'nitidez REAL',
      'grupo_id TEXT',
      'oculta INTEGER NOT NULL DEFAULT 0',
    ]) {
      await db.execute('ALTER TABLE foto ADD COLUMN $col');
    }
  }

  /// v4: descritivo do imóvel (tipo, metragem, faxinado) para o cabeçalho do laudo.
  static Future<void> _migrarV4(Database db) async {
    for (final col in ["tipo_imovel TEXT NOT NULL DEFAULT ''", 'metragem REAL', 'faxinado INTEGER']) {
      await db.execute('ALTER TABLE vistoria ADD COLUMN $col');
    }
  }

  /// v5: chaves, medidor que não existe, conclusão fora do local, agenda do painel e ficha do item.
  static Future<void> _migrarV5(Database db) async {
    for (final col in [
      'com_chaves INTEGER',
      'qtd_chaves INTEGER NOT NULL DEFAULT 0',
      "desc_chaves TEXT NOT NULL DEFAULT ''",
      "motivo_sem_chaves TEXT NOT NULL DEFAULT ''",
      'distancia_conclusao REAL',
      'agenda_id TEXT',
      "observacoes TEXT NOT NULL DEFAULT ''",
    ]) {
      await db.execute('ALTER TABLE vistoria ADD COLUMN $col');
    }
    await db.execute('ALTER TABLE medidor ADD COLUMN nao_possui INTEGER NOT NULL DEFAULT 0');
    await db.execute("ALTER TABLE item ADD COLUMN ficha TEXT NOT NULL DEFAULT ''");
  }

  /// v6: vistoria de saída montada a partir da entrada (texto da entrada,
  /// situação, classificação e reparo por item; faxina por ambiente).
  static Future<void> _migrarV6(Database db) async {
    for (final col in ['entrada_id TEXT', "entrada_resumo TEXT NOT NULL DEFAULT ''"]) {
      await db.execute('ALTER TABLE vistoria ADD COLUMN $col');
    }
    for (final col in ['faxina INTEGER', "faxina_texto TEXT NOT NULL DEFAULT ''"]) {
      await db.execute('ALTER TABLE ambiente ADD COLUMN $col');
    }
    for (final col in [
      'entrada_item_id TEXT',
      "entrada_texto TEXT NOT NULL DEFAULT ''",
      "situacao TEXT NOT NULL DEFAULT ''",
      "classificacao TEXT NOT NULL DEFAULT ''",
      "reparo TEXT NOT NULL DEFAULT ''",
    ]) {
      await db.execute('ALTER TABLE item ADD COLUMN $col');
    }
  }

  /// v7: índices para as listas abrirem rápido mesmo com muitas vistorias guardadas.
  static Future<void> _migrarV7(Database db) async {
    for (final sql in [
      'CREATE INDEX IF NOT EXISTS ambiente_vistoria ON ambiente(vistoria_id, ordem)',
      'CREATE INDEX IF NOT EXISTS item_ambiente ON item(ambiente_id, ordem)',
      'CREATE INDEX IF NOT EXISTS item_pai ON item(pai_id)',
      'CREATE INDEX IF NOT EXISTS item_entrada ON item(entrada_item_id)',
      'CREATE INDEX IF NOT EXISTS foto_vistoria ON foto(vistoria_id, oculta)',
      'CREATE INDEX IF NOT EXISTS vistoria_agenda ON vistoria(agenda_id)',
    ]) {
      await db.execute(sql);
    }
  }

  /// v8: vistoria de origem indicada pelo painel (saída ← entrada, revistoria ← saída).
  static Future<void> _migrarV8(Database db) async {
    await db.execute('ALTER TABLE vistoria ADD COLUMN origem_remota TEXT');
  }

  /// v9: resultado do copiloto por item (JSON, ver registro_copiloto.dart),
  /// enviado ao painel para não repetir a comparação entrada × saída.
  static Future<void> _migrarV9(Database db) async {
    await db.execute('ALTER TABLE item ADD COLUMN copiloto TEXT');
  }

  /// v10: painel Renova — código RV da vistoria (vem da agenda), última
  /// situação da revisão (cópia para ver sem internet) e pedidos de refazer.
  static Future<void> _migrarV10(Database db) async {
    await db.execute('ALTER TABLE vistoria ADD COLUMN codigo_rv TEXT');
    await db.execute('''
      CREATE TABLE revisao_remota (
        vistoria_id TEXT PRIMARY KEY,
        dados TEXT NOT NULL,
        atualizado_em TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE refazer (
        id TEXT PRIMARY KEY,
        vistoria_id TEXT NOT NULL,
        dados TEXT NOT NULL,
        estado TEXT NOT NULL DEFAULT 'pendente',
        atualizado_em TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX refazer_vistoria ON refazer(vistoria_id, estado)');
  }

  /// v11: número de versão de cada vistoria, somado pelo próprio SQLite a cada
  /// mudança na vistoria, ambientes, itens, medidores ou fotos. O envio só
  /// recalcula o retrato (e o hash) das vistorias cujo número mudou.
  static Future<void> _migrarV11(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS vistoria_versao (
        vistoria_id TEXT PRIMARY KEY,
        versao INTEGER NOT NULL DEFAULT 0
      )''');
    // Sem UPSERT (o SQLite dos Android mais antigos não tem) e sem OR IGNORE
    // (o "INSERT OR ABORT" de quem disparou o gatilho passaria por cima dele).
    String somar(String origem) => '''
      INSERT INTO vistoria_versao (vistoria_id, versao) SELECT o.vistoria_id, 0 FROM ($origem) o
        WHERE o.vistoria_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM vistoria_versao x WHERE x.vistoria_id = o.vistoria_id);
      UPDATE vistoria_versao SET versao = versao + 1 WHERE vistoria_id IN (SELECT vistoria_id FROM ($origem));''';
    const fontes = {
      'vistoria': 'SELECT {L}.id AS vistoria_id, 0 AS versao',
      'ambiente': 'SELECT {L}.vistoria_id AS vistoria_id, 0 AS versao',
      'medidor': 'SELECT {L}.vistoria_id AS vistoria_id, 0 AS versao',
      'foto': 'SELECT {L}.vistoria_id AS vistoria_id, 0 AS versao',
      'item': 'SELECT a.vistoria_id AS vistoria_id, 0 AS versao FROM ambiente a WHERE a.id = {L}.ambiente_id',
    };
    final existentes = {
      for (final t in await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'")) t['name'],
    };
    for (final MapEntry(key: tabela, value: fonte) in fontes.entries) {
      if (!existentes.contains(tabela) || (tabela == 'item' && !existentes.contains('ambiente'))) continue;
      for (final (evento, linha) in [('INSERT', 'NEW'), ('UPDATE', 'NEW'), ('DELETE', 'OLD')]) {
        await db.execute('''
          CREATE TRIGGER IF NOT EXISTS versao_${tabela}_${evento.toLowerCase()}
          AFTER $evento ON $tabela BEGIN ${somar(fonte.replaceAll('{L}', linha))}
          END''');
      }
    }
  }

  /// v12: medidor "sem acesso" (caixa trancada, visor ilegível…) e o motivo.
  /// O nº e a leitura passaram a ser obrigatórios; o "sem acesso" dispensa os
  /// dois, mas pede o motivo. Banco sem a tabela (só nos testes) fica como está.
  static Future<void> _migrarV12(Database db) async {
    final tabelas = {
      for (final t in await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'")) t['name'],
    };
    if (!tabelas.contains('medidor')) return;
    final colunas = {for (final c in await db.rawQuery('PRAGMA table_info(medidor)')) c['name']};
    if (!colunas.contains('sem_acesso')) {
      await db.execute('ALTER TABLE medidor ADD COLUMN sem_acesso INTEGER NOT NULL DEFAULT 0');
    }
    if (!colunas.contains('motivo_sem_acesso')) {
      await db.execute("ALTER TABLE medidor ADD COLUMN motivo_sem_acesso TEXT NOT NULL DEFAULT ''");
    }
  }

  /// v13: onde estão as chaves (imobiliária, no imóvel, com o proprietário…).
  /// Vazio = não informado (vistorias antigas; fica fora do snapshot). Banco
  /// sem a tabela (só nos testes) fica como está.
  static Future<void> _migrarV13(Database db) async {
    final tabelas = {
      for (final t in await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'")) t['name'],
    };
    if (!tabelas.contains('vistoria')) return;
    final colunas = {for (final c in await db.rawQuery('PRAGMA table_info(vistoria)')) c['name']};
    if (!colunas.contains('local_chaves')) {
      await db.execute("ALTER TABLE vistoria ADD COLUMN local_chaves TEXT NOT NULL DEFAULT ''");
    }
  }

  /// v14: garantia da locação (da agenda ou escolhida no app).
  static Future<void> _migrarV14(Database db) async {
    final colunas = {for (final c in await db.rawQuery('PRAGMA table_info(vistoria)')) c['name']};
    if (colunas.isNotEmpty && !colunas.contains('garantia')) {
      await db.execute("ALTER TABLE vistoria ADD COLUMN garantia TEXT NOT NULL DEFAULT ''");
    }
  }

  /// v15: ambiente novo da saída (estrutura da entrada travada, 16/12/2026): só descreve alteração, sem reparo.
  static Future<void> _migrarV15(Database db) async {
    final colunas = {for (final c in await db.rawQuery('PRAGMA table_info(ambiente)')) c['name']};
    if (colunas.isNotEmpty && !colunas.contains('extra')) {
      await db.execute('ALTER TABLE ambiente ADD COLUMN extra INTEGER NOT NULL DEFAULT 0');
    }
  }

  /// Ficha da galeria de cada foto importada (tamanho, datas, nome e pasta no catálogo do Android), para a
  /// varredura conferir que o id ainda aponta para a mesma foto antes de apagar. Só aditiva.
  static Future<void> _migrarV16(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS galeria_ficha (
        foto_id TEXT PRIMARY KEY,
        origem_id TEXT NOT NULL,
        bytes INTEGER,
        criada_ms INTEGER,
        tomada_ms INTEGER,
        nome TEXT,
        caminho_relativo TEXT,
        caminho_completo TEXT,
        pasta TEXT
      )''');
  }

  /// v18: saída livre (entrada de terceiros, sem entrada nossa): o vistoriador faz do zero, sem marcar item. Só aditiva.
  static Future<void> _migrarV18(Database db) async {
    final vistoria = {for (final c in await db.rawQuery('PRAGMA table_info(vistoria)')) c['name']};
    if (vistoria.isNotEmpty && !vistoria.contains('livre')) {
      await db.execute('ALTER TABLE vistoria ADD COLUMN livre INTEGER NOT NULL DEFAULT 0');
    }
  }

  /// v17: item a mais na saída (não veio da entrada) e o termo de comparecimento assinado na tela. Só aditiva.
  static Future<void> _migrarV17(Database db) async {
    final item = {for (final c in await db.rawQuery('PRAGMA table_info(item)')) c['name']};
    if (item.isNotEmpty && !item.contains('extra')) {
      await db.execute('ALTER TABLE item ADD COLUMN extra INTEGER NOT NULL DEFAULT 0');
    }
    final vistoria = {for (final c in await db.rawQuery('PRAGMA table_info(vistoria)')) c['name']};
    if (vistoria.isNotEmpty && !vistoria.contains('termo')) {
      await db.execute('ALTER TABLE vistoria ADD COLUMN termo TEXT');
    }
  }

  /// Termo de comparecimento da vistoria (nulo = não foi feito).
  Future<Termo?> termo(String vistoriaId) async {
    final l = await db.query('vistoria', columns: ['termo'], where: 'id = ?', whereArgs: [vistoriaId]);
    return l.isEmpty ? null : Termo.deTexto(l.first['termo'] as String?);
  }

  Future<void> salvarTermo(String vistoriaId, Termo t) =>
      db.update('vistoria', {'termo': jsonEncode(t.paraMapa())}, where: 'id = ?', whereArgs: [vistoriaId]);

  /// O ambiente e o item de um registro (Observação ou Termo), criando o que faltar.
  Future<(Ambiente, Item, bool ambienteNovo)> abrirRegistro(String vistoriaId, TipoRegistro t) async {
    Ambiente? a;
    for (final x in await ambientes(vistoriaId)) {
      for (final i in await itens(x.id)) {
        if (registroDoItem(x.nome, i.nome, i.situacao) == t) return (x, i, false);
      }
      if (x.nome.trim().toLowerCase() == t.ambiente.toLowerCase()) a = x;
    }
    final novo = a == null;
    a ??= await adicionarAmbiente(vistoriaId: vistoriaId, tipo: t.ambiente, itens: const []);
    return (a, await adicionarItem(a.id, t.item), novo);
  }

  /// Registro aberto e deixado em branco (sem texto e sem foto) não sai na vistoria: some ao finalizar.
  Future<void> limparRegistrosVazios(String vistoriaId) async {
    for (final a in await ambientes(vistoriaId)) {
      final l = await itens(a.id);
      final vazios = [
        for (final i in l)
          if (registroDoItem(a.nome, i.nome, i.situacao) != null &&
              i.descricao.trim().isEmpty &&
              (await fotosDoItem(i.id, comOcultas: true)).isEmpty)
            i.id,
      ];
      if (vazios.isEmpty) continue;
      await _excluirItens(vazios, ambienteId: vazios.length == l.length ? a.id : null);
    }
  }

  /// Garantia da locação (agenda ou escolha do vistoriador).
  Future<void> salvarGarantia(String id, String garantia) =>
      db.update('vistoria', {'garantia': garantia.trim()}, where: 'id = ?', whereArgs: [id]);

  // ---------- Vistorias ----------

  Future<Vistoria?> vistoriaDaAgenda(String agendaId) async {
    final l = await db.query('vistoria', where: 'agenda_id = ?', whereArgs: [agendaId], limit: 1);
    return l.isEmpty ? null : _vistoria(l.first);
  }

  Future<List<Vistoria>> vistorias() async {
    final linhas = await db.query('vistoria', orderBy: 'agendada_para');
    return linhas.map(_vistoria).toList();
  }

  Future<Vistoria> vistoria(String id) async =>
      _vistoria((await db.query('vistoria', where: 'id = ?', whereArgs: [id])).first);

  Future<Vistoria> criarVistoria({
    required String endereco,
    required TipoVistoria tipo,
    required DateTime agendadaPara,
    String solicitante = '',
    String vistoriador = '',
    double? latitude,
    double? longitude,
    int raioMetros = 300,
    String? agendaId,
    String observacoes = '',
    String tipoImovel = '',
    double? metragem,
    String? origemRemota,
    String? codigoRv,
    String garantia = '',
    // Vistoria em equipe: o id vem do servidor (o mesmo nos celulares da equipe).
    String? id,
    // Saída de entrada de terceiros: livre, como se fosse do zero (Tiago, 27/12/2026).
    bool livre = false,
  }) async {
    id ??= _uuid.v4();
    await db.insert('vistoria', {
      'id': id,
      'endereco': endereco,
      'tipo': tipo.name,
      'agendada_para': agendadaPara.toUtc().toIso8601String(),
      'solicitante': solicitante,
      'vistoriador': vistoriador,
      'latitude': latitude,
      'longitude': longitude,
      'raio_m': raioMetros,
      'status': StatusVistoria.agendada.name,
      'agenda_id': agendaId,
      'observacoes': observacoes,
      'tipo_imovel': tipoImovel,
      'metragem': metragem,
      'origem_remota': origemRemota,
      'codigo_rv': (codigoRv?.isEmpty ?? true) ? null : codigoRv,
      'garantia': garantia.trim(),
      'livre': livre && tipo == TipoVistoria.saida && origemRemota == null ? 1 : 0,
    });
    return vistoria(id);
  }

  /// Origem indicada pelo painel (a agenda pode trazê-la depois que a vistoria já existe).
  Future<void> salvarOrigemRemota(String id, String? origem) =>
      db.update('vistoria', {'origem_remota': origem}, where: 'id = ?', whereArgs: [id]);

  /// Código RV do painel (a agenda pode trazê-lo depois que a vistoria já existe).
  Future<void> salvarCodigoRv(String id, String? codigo) => db.update(
      'vistoria', {'codigo_rv': (codigo?.isEmpty ?? true) ? null : codigo}, where: 'id = ?', whereArgs: [id]);

  /// O sistema mudou o agendamento (endereço, data, tipo, imobiliária…) e a vistoria
  /// ainda não começou: o celular passa a seguir o sistema (dados/sobreposicao_agenda.dart).
  /// Só mexe em vistoria ainda "agendada" e sem início.
  Future<int> atualizarDaAgenda(
    String id, {
    required String endereco,
    required TipoVistoria tipo,
    required DateTime agendadaPara,
    required String solicitante,
    required String observacoes,
    double? metragem,
    double? latitude,
    double? longitude,
  }) =>
      db.update(
        'vistoria',
        {
          'endereco': endereco,
          'tipo': tipo.name,
          'agendada_para': agendadaPara.toUtc().toIso8601String(),
          'solicitante': solicitante,
          'observacoes': observacoes,
          'metragem': ?metragem,
          if (latitude != null && longitude != null) ...{'latitude': latitude, 'longitude': longitude},
        },
        where: 'id = ? AND inicio IS NULL AND status = ?',
        whereArgs: [id, StatusVistoria.agendada.name],
      );

  /// Abre (ou retoma) a vistoria: grava a hora de início só na primeira vez.
  Future<Vistoria> iniciar(String id) async {
    final v = await vistoria(id);
    if (v.inicio != null) return v;
    await db.update('vistoria',
        {'inicio': DateTime.now().toUtc().toIso8601String(), 'status': StatusVistoria.emAndamento.name},
        where: 'id = ?', whereArgs: [id]);
    return vistoria(id);
  }

  Future<void> salvarDescritivo(String id, {required String tipoImovel, double? metragem, bool? faxinado}) =>
      db.update(
        'vistoria',
        {'tipo_imovel': tipoImovel, 'metragem': metragem, 'faxinado': faxinado == null ? null : (faxinado ? 1 : 0)},
        where: 'id = ?',
        whereArgs: [id],
      );

  /// Chaves num lugar só: com chaves (quantidade, descrição e [local] = onde
  /// estão) ou sem chaves ([motivo]). O motivo só vale sem chaves e o local só
  /// com chaves (trocou: o outro some do laudo).
  Future<void> salvarChaves(String id,
          {required bool comChaves, int quantidade = 0, String descricao = '', String motivo = '', String local = ''}) =>
      db.update(
        'vistoria',
        {
          'com_chaves': comChaves ? 1 : 0,
          'qtd_chaves': comChaves ? quantidade : 0,
          'desc_chaves': descricao.trim(),
          'motivo_sem_chaves': comChaves ? '' : motivo.trim(),
          'local_chaves': comChaves ? local.trim() : '',
        },
        where: 'id = ?',
        whereArgs: [id],
      );

  /// [distancia] = metros do imóvel quando concluída fora do endereço (fica registrado).
  Future<Vistoria> concluir(String id, {double? distancia}) async {
    await db.update('vistoria',
        {
          'fim': DateTime.now().toUtc().toIso8601String(),
          'status': StatusVistoria.finalizadaAguardandoEnvio.name,
          'distancia_conclusao': distancia,
        },
        where: 'id = ?', whereArgs: [id]);
    return vistoria(id);
  }

  Vistoria _vistoria(Map<String, Object?> l) {
    DateTime? data(String c) => l[c] == null ? null : DateTime.parse(l[c] as String).toLocal();
    return Vistoria(
      id: l['id'] as String,
      endereco: (l['endereco'] as String?) ?? '',
      tipo: TipoVistoria.values.asNameMap()[l['tipo']] ?? TipoVistoria.entrada,
      agendadaPara: data('agendada_para') ?? data('inicio') ?? DateTime.now(),
      solicitante: (l['solicitante'] as String?) ?? '',
      vistoriador: (l['vistoriador'] as String?) ?? '',
      latitude: l['latitude'] as double?,
      longitude: l['longitude'] as double?,
      raioMetros: (l['raio_m'] as int?) ?? 300,
      excecaoLocal: (l['excecao_local'] as int?) == 1,
      inicio: data('inicio'),
      fim: data('fim'),
      status: StatusVistoria.values.asNameMap()[l['status']] ?? StatusVistoria.agendada,
      tipoImovel: (l['tipo_imovel'] as String?) ?? '',
      metragem: (l['metragem'] as num?)?.toDouble(),
      faxinado: l['faxinado'] == null ? null : (l['faxinado'] as int) == 1,
      comChaves: l['com_chaves'] == null ? null : (l['com_chaves'] as int) == 1,
      quantidadeChaves: (l['qtd_chaves'] as int?) ?? 0,
      descricaoChaves: (l['desc_chaves'] as String?) ?? '',
      motivoSemChaves: (l['motivo_sem_chaves'] as String?) ?? '',
      localChaves: (l['local_chaves'] as String?) ?? '',
      distanciaConclusao: (l['distancia_conclusao'] as num?)?.toDouble(),
      agendaId: l['agenda_id'] as String?,
      observacoes: (l['observacoes'] as String?) ?? '',
      origemRemota: l['origem_remota'] as String?,
      codigoRv: l['codigo_rv'] as String?,
      garantia: (l['garantia'] as String?) ?? '',
    );
  }

  // ---------- Revisão no painel (situação e refazer) ----------

  /// Guarda a última situação de cada vistoria (para o início sem internet).
  Future<void> salvarSituacoes(Iterable<SituacaoRevisao> lista) async {
    final agora = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      for (final s in lista) {
        await txn.insert('revisao_remota', {'vistoria_id': s.vistoriaId, 'dados': jsonEncode(s.paraJson()), 'atualizado_em': agora},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<Map<String, SituacaoRevisao>> situacoes() async {
    final r = <String, SituacaoRevisao>{};
    for (final l in await db.query('revisao_remota')) {
      try {
        final s = SituacaoRevisao.deJson((jsonDecode(l['dados'] as String) as Map).cast<String, Object?>());
        r[s.vistoriaId] = s;
      } catch (_) {}
    }
    return r;
  }

  /// Pedidos de refazer da vistoria guardados no celular (sem os já feitos, salvo [comFeitos]).
  Future<List<PedidoRefazer>> pedidosRefazer(String vistoriaId, {bool comFeitos = false}) async {
    final l = await db.query('refazer',
        where: comFeitos ? 'vistoria_id = ?' : "vistoria_id = ? AND estado != 'feito'",
        whereArgs: [vistoriaId],
        orderBy: 'rowid');
    return l.map(_pedido).toList();
  }

  /// Pedidos ainda não confirmados no painel, por vistoria (para o início).
  Future<Map<String, List<PedidoRefazer>>> pedidosPorVistoria() async {
    final r = <String, List<PedidoRefazer>>{};
    for (final l in await db.query('refazer', where: "estado != 'feito'", orderBy: 'rowid')) {
      r.putIfAbsent(l['vistoria_id'] as String, () => []).add(_pedido(l));
    }
    return r;
  }

  /// Pedidos já com o ajuste salvo que ainda não foram confirmados no painel (todas as vistorias).
  Future<List<PedidoRefazer>> pedidosAguardandoPainel() async =>
      (await db.query('refazer', where: "estado = 'enviado'", orderBy: 'rowid')).map(_pedido).toList();

  /// Atualiza a lista com o que veio do painel (ver [mesclarPedidos]).
  Future<List<PedidoRefazer>> salvarPedidosRefazer(String vistoriaId, List<PedidoRefazer> remotos) async {
    // rv_app_refazer manda só os ids: os nomes vêm da própria vistoria do celular.
    final ambs = {for (final a in await ambientes(vistoriaId)) a.id: a.titulo};
    final nomesItens = {
      for (final l in await itensDaVistoria(vistoriaId).then((m) => m.values.expand((x) => x))) l.id: l.nome,
    };
    remotos = [
      for (final r in remotos)
        PedidoRefazer(
          id: r.id,
          vistoriaId: r.vistoriaId,
          ambienteId: r.ambienteId,
          ambiente: r.ambiente.isNotEmpty ? r.ambiente : (ambs[r.ambienteId] ?? ''),
          itemId: r.itemId,
          item: r.item.isNotEmpty ? r.item : (nomesItens[r.itemId] ?? ''),
          motivo: r.motivo,
          em: r.em,
          estado: r.estado,
        ),
    ];
    final locais = await pedidosRefazer(vistoriaId, comFeitos: true);
    final ativos = mesclarPedidos(locais.where((p) => p.estado != EstadoPedido.feito).toList(), remotos);
    final agora = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.delete('refazer', where: "vistoria_id = ? AND estado != 'feito'", whereArgs: [vistoriaId]);
      for (final p in ativos) {
        await txn.insert(
            'refazer',
            {
              'id': p.id,
              'vistoria_id': vistoriaId,
              'dados': jsonEncode(p.paraJson()),
              'estado': p.estado.name,
              'atualizado_em': agora,
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return pedidosRefazer(vistoriaId);
  }

  /// Reabre para ajuste só os itens pedidos (pendente → aberto).
  Future<void> reabrirParaAjuste(String vistoriaId) => _mudarPedidos(vistoriaId, EstadoPedido.pendente, EstadoPedido.aberto);

  /// Pedidos reabertos: enquanto houver algum, a vistoria está "em ajuste".
  Future<List<PedidoRefazer>> pedidosEmAjuste(String vistoriaId) async =>
      (await pedidosRefazer(vistoriaId)).where((p) => p.estado == EstadoPedido.aberto).toList();

  /// "Enviar ajustes": aberto → enviado (a vistoria volta a ficar fechada).
  Future<void> marcarAjustesEnviados(String vistoriaId) =>
      _mudarPedidos(vistoriaId, EstadoPedido.aberto, EstadoPedido.enviado);

  Future<void> marcarPedidoFeito(String id) => db.update(
      'refazer', {'estado': EstadoPedido.feito.name, 'atualizado_em': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ?', whereArgs: [id]);

  Future<void> _mudarPedidos(String vistoriaId, EstadoPedido de, EstadoPedido para) => db.update(
      'refazer', {'estado': para.name, 'atualizado_em': DateTime.now().toUtc().toIso8601String()},
      where: 'vistoria_id = ? AND estado = ?', whereArgs: [vistoriaId, de.name]);

  PedidoRefazer _pedido(Map<String, Object?> l) =>
      PedidoRefazer.deJson({...(jsonDecode(l['dados'] as String) as Map).cast<String, Object?>(), 'estado': l['estado']});

  // ---------- Estrutura da entrada (Tiago, 16/12/2026) ----------

  /// Saída livre: entrada de terceiros (PDF de outra empresa), sem entrada nossa. Nunca vale se a saída
  /// já tem a estrutura da entrada, nem para revistoria. Revistoria e saída nossa seguem a regra de sempre.
  Future<bool> saidaLivre(String vistoriaId) async {
    final v = await db.query('vistoria', columns: ['tipo', 'livre'], where: 'id = ?', whereArgs: [vistoriaId]);
    if (v.isEmpty || v.first['tipo'] != TipoVistoria.saida.name || ((v.first['livre'] as int?) ?? 0) != 1) return false;
    return !await estruturaTravada(vistoriaId);
  }

  /// A saída tem a estrutura da entrada (entrada do sistema ou arquivo): item e ambiente da entrada não mudam.
  Future<bool> estruturaTravada(String vistoriaId) async {
    final v = await db.query('vistoria', columns: ['tipo', 'entrada_id'], where: 'id = ?', whereArgs: [vistoriaId]);
    if (v.isEmpty || v.first['tipo'] != TipoVistoria.saida.name) return false;
    final entradaId = v.first['entrada_id'] as String?;
    if (entradaId != null && entradaId.isNotEmpty) return true;
    final n = Sqflite.firstIntValue(await db.rawQuery(
            "SELECT COUNT(*) FROM item JOIN ambiente ON ambiente.id = item.ambiente_id "
            "WHERE ambiente.vistoria_id = ? AND item.entrada_item_id LIKE 'zip-%'",
            [vistoriaId])) ??
        0;
    return n > 0;
  }

  /// Item que veio da entrada (não renomeia, não apaga).
  Future<bool> itemDaEntrada(String itemId) async {
    final l = await db.rawQuery(
        'SELECT item.entrada_item_id AS e, ambiente.vistoria_id AS v FROM item JOIN ambiente ON ambiente.id = item.ambiente_id WHERE item.id = ?',
        [itemId]);
    if (l.isEmpty || l.first['e'] == null) return false;
    return estruturaTravada(l.first['v'] as String);
  }

  /// Ambiente que veio da entrada (não renomeia, não apaga, não duplica). Item e subitem a mais pode, desde 24/12/2026.
  Future<bool> ambienteDaEntrada(String ambienteId) async {
    final l = await db.query('ambiente', columns: ['vistoria_id', 'extra'], where: 'id = ?', whereArgs: [ambienteId]);
    if (l.isEmpty || ((l.first['extra'] as int?) ?? 0) == 1) return false;
    final tem = Sqflite.firstIntValue(await db
            .rawQuery('SELECT COUNT(*) FROM item WHERE ambiente_id = ? AND entrada_item_id IS NOT NULL', [ambienteId])) ??
        0;
    return tem > 0 && await estruturaTravada(l.first['vistoria_id'] as String);
  }

  /// Ambiente novo da saída: só descreve alteração e não leva reparo.
  Future<bool> ambienteSemReparo(String ambienteId) async {
    final l = await db.query('ambiente', columns: ['extra'], where: 'id = ?', whereArgs: [ambienteId]);
    return l.isNotEmpty && ((l.first['extra'] as int?) ?? 0) == 1;
  }

  /// Marca um ambiente da saída como novo (sem correspondência na entrada).
  Future<void> marcarAmbienteNovo(String ambienteId) =>
      db.update('ambiente', {'extra': 1}, where: 'id = ?', whereArgs: [ambienteId]);

  // ---------- Ambientes e itens ----------

  Future<List<Ambiente>> ambientes(String vistoriaId) async {
    final linhas = await db.query('ambiente', where: 'vistoria_id = ?', whereArgs: [vistoriaId], orderBy: 'ordem');
    return linhas
        .map((l) => Ambiente(
              id: l['id'] as String,
              vistoriaId: vistoriaId,
              nome: l['nome'] as String,
              complemento: l['complemento'] as String,
              observacao: l['observacao'] as String,
              ordem: l['ordem'] as int,
              faxina: l['faxina'] == null ? null : (l['faxina'] as int) == 1,
              faxinaTexto: (l['faxina_texto'] as String?) ?? '',
              extra: ((l['extra'] as int?) ?? 0) == 1,
            ))
        .toList();
  }

  Future<Ambiente> adicionarAmbiente({
    required String vistoriaId,
    required String tipo,
    required List<ItemModelo> itens,
    String complemento = '',
    String observacao = '',
  }) async {
    final existentes = await ambientes(vistoriaId);
    final travada = await estruturaTravada(vistoriaId);
    final ambiente = Ambiente(
      id: _uuid.v4(),
      vistoriaId: vistoriaId,
      extra: travada,
      nome: nomeComNumeracao(nomeSemCaixaAlta(tipo), existentes.map((a) => a.nome)),
      complemento: nomeSemCaixaAlta(complemento),
      observacao: observacao,
      ordem: existentes.isEmpty ? 0 : existentes.last.ordem + 1,
    );
    await db.transaction((txn) async {
      await txn.insert('ambiente', {
        'id': ambiente.id,
        'vistoria_id': vistoriaId,
        'nome': ambiente.nome,
        'complemento': complemento,
        'observacao': observacao,
        'ordem': ambiente.ordem,
        'extra': travada ? 1 : 0,
      });
      var ordem = 0;
      for (final i in itens) {
        await txn.insert('item', {
          'id': _uuid.v4(),
          'ambiente_id': ambiente.id,
          'nome': i.nome,
          'ordem': ordem++,
          'subitem': i.subitem ? 1 : 0,
          'cantos': i.cantos ? 1 : 0,
        });
      }
    });
    return ambiente;
  }

  /// Exclui o ambiente com os itens e as fotos. Os registros saem todos de uma
  /// vez (transação): se o app cair no meio, nada fica pela metade. Os arquivos
  /// são apagados depois; um que sobrar é só lixo, sem registro apontando para ele.
  Future<void> excluirAmbiente(String ambienteId, {CofreFotos? cofre}) async {
    if (await ambienteDaEntrada(ambienteId)) throw EstruturaTravada('Este ambiente vem da entrada e não pode ser apagado.');
    final ids = [for (final i in await itens(ambienteId)) i.id];
    await _excluirItens(ids, cofre: cofre, ambienteId: ambienteId);
  }

  /// Copia um ambiente parecido ("Dormitório" → "Dormitório 2") logo abaixo do
  /// original, com os mesmos itens e subitens. [comTextos] = leva descrição,
  /// campos e ficha para ajustar; sem ele os itens nascem em branco. Fotos nunca vão.
  /// [nome] = outro nome para a cópia (ex.: duplicar o "Dormitório" como "Suíte" ou
  /// "Escritório"); sem ele continua "Dormitório 2".
  Future<Ambiente> duplicarAmbiente(String ambienteId, {bool comTextos = false, String? nome}) async {
    if (await ambienteDaEntrada(ambienteId)) throw EstruturaTravada('Este ambiente vem da entrada e não pode ser duplicado.');
    final l = await db.query('ambiente', where: 'id = ?', whereArgs: [ambienteId]);
    final original = l.first;
    final vistoriaId = original['vistoria_id'] as String;
    final existentes = await ambientes(vistoriaId);
    final escolhido = nomeSemCaixaAlta((nome ?? '').trim());
    final base = escolhido.isNotEmpty ? escolhido : (original['nome'] as String).replaceFirst(RegExp(r' \d+$'), '');
    final ordem = (original['ordem'] as int) + 1;
    final itensOriginais = await itens(ambienteId);
    final novo = Ambiente(
      id: _uuid.v4(),
      vistoriaId: vistoriaId,
      nome: nomeComNumeracao(base, existentes.map((a) => a.nome)),
      ordem: ordem,
    );
    await db.transaction((txn) async {
      // Abre espaço logo depois do original.
      await txn.rawUpdate('UPDATE ambiente SET ordem = ordem + 1 WHERE vistoria_id = ? AND ordem >= ?', [vistoriaId, ordem]);
      await txn.insert('ambiente', {
        'id': novo.id,
        'vistoria_id': vistoriaId,
        'nome': novo.nome,
        'complemento': '',
        'observacao': '',
        'ordem': ordem,
      });
      final novos = <String, String>{};
      for (final i in itensOriginais) {
        final id = _uuid.v4();
        novos[i.id] = id;
        await txn.insert('item', {
          'id': id,
          'ambiente_id': novo.id,
          'nome': i.nome,
          'quantidade': i.quantidade,
          'ordem': i.ordem,
          'subitem': i.subitem ? 1 : 0,
          'cantos': i.cantos ? 1 : 0,
          'pai_id': i.paiId == null ? null : novos[i.paiId],
          if (comTextos) ...{
            'material': i.material,
            'pintura': i.pintura,
            'cor': i.cor,
            'estado': i.estado,
            'descricao': i.descricao,
            'ficha': i.ficha,
          },
        });
      }
    });
    return novo;
  }

  /// Nova ordem dos ambientes (a Sugestão de reparos continua sempre por último).
  Future<void> reordenarAmbientes(List<String> ids) => db.transaction((txn) async {
        for (var n = 0; n < ids.length; n++) {
          await txn.update('ambiente', {'ordem': n}, where: 'id = ?', whereArgs: [ids[n]]);
        }
      });

  /// Nova ordem para um grupo de itens irmãos (subitens do mesmo principal): reaproveita
  /// as posições que eles já ocupam, então nada fora do grupo muda de lugar.
  Future<void> reordenarItens(List<String> ids) => db.transaction((txn) async {
        if (ids.length < 2) return;
        final linhas = await txn.query('item',
            columns: ['id', 'ordem'], where: 'id IN (${List.filled(ids.length, '?').join(',')})', whereArgs: ids);
        final posicoes = [for (final l in linhas) (l['ordem'] as num).toInt()]..sort();
        for (var n = 0; n < ids.length && n < posicoes.length; n++) {
          await txn.update('item', {'ordem': posicoes[n]}, where: 'id = ?', whereArgs: [ids[n]]);
        }
      });

  /// Itens na ordem do ambiente, cada subitem logo abaixo do seu item principal.
  Future<List<Item>> itens(String ambienteId) async {
    final linhas = await db.query('item', where: 'ambiente_id = ?', whereArgs: [ambienteId], orderBy: 'ordem');
    return _ordenar(linhas.map(_item).toList());
  }

  /// Todos os itens da vistoria numa consulta só (ambiente → itens já ordenados).
  Future<Map<String, List<Item>>> itensDaVistoria(String vistoriaId) async {
    final linhas = await db.rawQuery(
        'SELECT item.* FROM item JOIN ambiente ON ambiente.id = item.ambiente_id '
        'WHERE ambiente.vistoria_id = ? ORDER BY item.ordem',
        [vistoriaId]);
    final porAmbiente = <String, List<Item>>{};
    for (final i in linhas.map(_item)) {
      porAmbiente.putIfAbsent(i.ambienteId, () => []).add(i);
    }
    return porAmbiente.map((k, v) => MapEntry(k, _ordenar(v)));
  }

  List<Item> _ordenar(List<Item> todos) {
    final ids = {for (final i in todos) i.id};
    final filhos = <String, List<Item>>{};
    for (final i in todos) {
      if (i.paiId != null && ids.contains(i.paiId)) filhos.putIfAbsent(i.paiId!, () => []).add(i);
    }
    return [
      for (final i in todos)
        if (i.paiId == null || !ids.contains(i.paiId)) ...[i, ...?filhos[i.id]],
    ];
  }

  /// Subitem: [paiId] = item principal a que ele pertence (Paredes → Planejados).
  Future<Item> adicionarItem(String ambienteId, String nome, {String? paiId}) async {
    // Digitado todo em maiúsculas vira só a primeira maiúscula (mantém TV, LED, MDF…).
    nome = nomeSemCaixaAlta(nome);
    // Em ambiente que veio da entrada (Tiago, 24/12/2026; antes era proibido): entra marcado como item a mais.
    final extra = await ambienteDaEntrada(ambienteId);
    final ultimo = Sqflite.firstIntValue(
            await db.rawQuery('SELECT MAX(ordem) FROM item WHERE ambiente_id = ?', [ambienteId])) ??
        -1;
    final item = Item(
        id: _uuid.v4(), ambienteId: ambienteId, nome: nome, ordem: ultimo + 1, subitem: paiId != null, paiId: paiId);
    await db.insert('item', {
      'id': item.id,
      'ambiente_id': ambienteId,
      'nome': nome,
      'ordem': item.ordem,
      'subitem': paiId != null ? 1 : 0,
      'pai_id': paiId,
      if (extra) 'extra': 1,
    });
    return item;
  }

  Future<void> salvarCopiloto(String itemId, Map<String, Object?> registro) =>
      db.update('item', {'copiloto': jsonEncode(registro)}, where: 'id = ?', whereArgs: [itemId]);

  Future<Map<String, Object?>?> copiloto(String itemId) async {
    final l = await db.query('item', columns: ['copiloto'], where: 'id = ?', whereArgs: [itemId]);
    final t = l.isEmpty ? null : l.first['copiloto'] as String?;
    return t == null ? null : (jsonDecode(t) as Map).cast<String, Object?>();
  }

  /// Descrição atual de um item (nulo = não é item de ambiente, ex.: medidor ou chaves).
  Future<String?> descricaoDoItem(String id) async =>
      (await db.query('item', columns: ['descricao'], where: 'id = ?', whereArgs: [id])).firstOrNull?['descricao']
          as String?;

  /// Grava só a descrição do item (ditado sem a tela do item aberta).
  Future<void> gravarDescricao(String id, String texto) =>
      db.update('item', {'descricao': texto}, where: 'id = ?', whereArgs: [id]);

  Future<void> salvarItem(Item i) async {
    // Item da entrada mantém o nome; item de ambiente novo não leva reparo nem classificação.
    final travado = await itemDaEntrada(i.id);
    final semReparo = await ambienteSemReparo(i.ambienteId);
    final nomeFinal = travado
        ? ((await db.query('item', columns: ['nome'], where: 'id = ?', whereArgs: [i.id])).firstOrNull?['nome'] as String? ?? i.nome)
        : i.nome;
    await db.update(
        'item',
        {
          'nome': nomeFinal,
          'quantidade': i.quantidade,
          'material': i.material,
          'pintura': i.pintura,
          'cor': i.cor,
          'estado': i.estado,
          'descricao': i.descricao,
          'ficha': i.ficha,
          'situacao': i.situacao,
          'classificacao': semReparo ? '' : i.classificacao,
          'reparo': semReparo ? '' : i.reparo,
        },
        where: 'id = ?',
        whereArgs: [i.id],
      );
  }

  /// Exclui o item, os subitens dele e as fotos (arquivo + registro).
  /// [entradaEmBranco]: o item da entrada não tem texto nem foto (a tela do item confere); aí pode sair.
  Future<void> excluirItem(String itemId, {CofreFotos? cofre, bool entradaEmBranco = false}) async {
    if (!entradaEmBranco && await itemDaEntrada(itemId)) throw EstruturaTravada();
    await _excluirItens([itemId], cofre: cofre);
  }

  /// Apaga do celular uma vistoria que não aconteceu (visita frustrada). Só se não tiver
  /// nenhuma foto: assim nada de trabalho se perde. Lança [StateError] se tiver.
  Future<void> excluirVistoriaVazia(String vistoriaId) async {
    final fotos = await db.query('foto', columns: ['id'], where: 'vistoria_id = ?', whereArgs: [vistoriaId], limit: 1);
    if (fotos.isNotEmpty) throw StateError('A vistoria tem fotos: não apago.');
    final tabelas = {
      for (final t in await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'")) '${t['name']}',
    };
    await db.transaction((txn) async {
      final ambientes = await txn.query('ambiente', columns: ['id'], where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
      for (final a in ambientes) {
        await txn.delete('item', where: 'ambiente_id = ?', whereArgs: [a['id']]);
      }
      for (final t in ['ambiente', 'medidor', 'refazer', 'revisao_remota', 'vistoria_versao']) {
        if (tabelas.contains(t)) await txn.delete(t, where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
      }
      await txn.delete('vistoria', where: 'id = ?', whereArgs: [vistoriaId]);
    });
  }

  Future<void> _excluirItens(List<String> raizes, {CofreFotos? cofre, String? ambienteId}) async {
    // Junta os itens com todos os subitens (qualquer profundidade).
    final ids = <String>[];
    final fila = [...raizes];
    while (fila.isNotEmpty) {
      final id = fila.removeLast();
      if (ids.contains(id)) continue;
      ids.add(id);
      for (final f in await db.query('item', columns: ['id'], where: 'pai_id = ?', whereArgs: [id])) {
        fila.add(f['id'] as String);
      }
    }
    final fotos = [for (final id in ids) ...await fotosDoItem(id, comOcultas: true)];
    await db.transaction((txn) async {
      for (final f in fotos) {
        await txn.delete('foto', where: 'id = ?', whereArgs: [f.id]);
      }
      for (final id in ids) {
        await txn.delete('item', where: 'id = ?', whereArgs: [id]);
      }
      if (ambienteId != null) await txn.delete('ambiente', where: 'id = ?', whereArgs: [ambienteId]);
    });
    if (cofre != null) {
      for (final f in fotos) {
        await cofre.apagarArquivos(f);
      }
    }
  }

  Item _item(Map<String, Object?> l) => Item(
        id: l['id'] as String,
        ambienteId: l['ambiente_id'] as String,
        nome: l['nome'] as String,
        quantidade: l['quantidade'] as int,
        material: l['material'] as String,
        pintura: l['pintura'] as String,
        cor: l['cor'] as String,
        estado: l['estado'] as String,
        descricao: l['descricao'] as String,
        ficha: (l['ficha'] as String?) ?? '',
        ordem: l['ordem'] as int,
        subitem: (l['subitem'] as int) == 1,
        cantos: (l['cantos'] as int) == 1,
        paiId: l['pai_id'] as String?,
        entradaItemId: l['entrada_item_id'] as String?,
        entradaTexto: (l['entrada_texto'] as String?) ?? '',
        situacao: (l['situacao'] as String?) ?? '',
        classificacao: (l['classificacao'] as String?) ?? '',
        reparo: (l['reparo'] as String?) ?? '',
      );

  // ---------- Saída ----------

  Future<void> salvarFaxina(String ambienteId, bool? faxina, String texto) => db.update(
        'ambiente',
        {'faxina': faxina == null ? null : (faxina ? 1 : 0), 'faxina_texto': texto},
        where: 'id = ?',
        whereArgs: [ambienteId],
      );

  Future<ResumoEntrada?> resumoEntrada(String saidaId) async {
    final l = await db.query('vistoria', columns: ['entrada_resumo'], where: 'id = ?', whereArgs: [saidaId]);
    final t = l.isEmpty ? '' : (l.first['entrada_resumo'] as String? ?? '');
    return t.isEmpty ? null : ResumoEntrada.deJson(t);
  }

  /// Monta a saída com os ambientes, itens e subitens da entrada (mesma ordem e
  /// numeração), cada item com o texto da entrada para comparar. Fotos da
  /// entrada continuam na entrada (buscadas por [Item.entradaItemId]).
  Future<void> montarSaidaDaEntrada(String saidaId, String entradaId) async {
    final entrada = await vistoria(entradaId);
    final medidoresEntrada = await medidores(entradaId);
    final resumo = ResumoEntrada(
      origem: 'app',
      data: entrada.inicio ?? entrada.agendadaPara,
      vistoriador: entrada.vistoriador,
      quantidadeChaves: entrada.comChaves == true ? entrada.quantidadeChaves : null,
      descricaoChaves: entrada.comChaves == false ? 'Sem chaves: ${entrada.motivoSemChaves}' : entrada.descricaoChaves,
      medidores: [
        for (final m in medidoresEntrada)
          MedidorEntrada(
              tipo: m.tipo,
              ligado: m.ligado,
              numero: m.numero,
              leitura: m.leitura,
              naoPossui: m.naoPossui,
              semAcesso: m.semAcesso),
      ],
    );
    // Lê tudo antes: dentro da transação só se usa o txn.
    final ambs = await ambientes(entradaId);
    final itensPorAmb = {for (final a in ambs) a.id: await itens(a.id)};
    await db.transaction((txn) async {
      await txn.update('vistoria', {'entrada_id': entradaId, 'entrada_resumo': resumo.paraJson()},
          where: 'id = ?', whereArgs: [saidaId]);
      for (final a in ambs) {
        final novoAmb = _uuid.v4();
        await txn.insert('ambiente', {
          'id': novoAmb,
          'vistoria_id': saidaId,
          'nome': a.nome,
          'complemento': a.complemento,
          'observacao': '',
          'ordem': a.ordem,
        });
        final novos = <String, String>{};
        for (final i in itensPorAmb[a.id]!) {
          final novo = _uuid.v4();
          novos[i.id] = novo;
          await txn.insert('item', {
            'id': novo,
            'ambiente_id': novoAmb,
            'nome': i.nome,
            'quantidade': i.quantidade,
            'ordem': i.ordem,
            'subitem': i.subitem ? 1 : 0,
            'cantos': 0,
            'pai_id': i.paiId == null ? null : novos[i.paiId],
            'entrada_item_id': i.id,
            'entrada_texto': i.descricao,
            // Componentes da entrada seguem junto (a saída compara as quantidades).
            'ficha': i.ficha,
          });
        }
      }
    });
  }

  /// Replica uma entrada anterior numa entrada nova (Tiago, 26/11/2026): mesmos ambientes, itens e textos, SEM as
  /// fotos (o vistoriador fotografa tudo de novo e confere cada texto).
  Future<void> montarEntradaDaEntrada(String novaId, String anteriorId) async {
    final ambs = await ambientes(anteriorId);
    final itensPorAmb = {for (final a in ambs) a.id: await itens(a.id)};
    await db.transaction((txn) async {
      for (final a in ambs) {
        final novoAmb = _uuid.v4();
        await txn.insert('ambiente', {
          'id': novoAmb,
          'vistoria_id': novaId,
          'nome': a.nome,
          'complemento': a.complemento,
          'observacao': '',
          'ordem': a.ordem,
        });
        final novos = <String, String>{};
        for (final i in itensPorAmb[a.id]!) {
          final novo = _uuid.v4();
          novos[i.id] = novo;
          await txn.insert('item', {
            'id': novo,
            'ambiente_id': novoAmb,
            'nome': i.nome,
            'quantidade': i.quantidade,
            'ordem': i.ordem,
            'subitem': i.subitem ? 1 : 0,
            'cantos': i.cantos ? 1 : 0,
            'pai_id': i.paiId == null ? null : novos[i.paiId],
            'material': i.material,
            'pintura': i.pintura,
            'cor': i.cor,
            'estado': i.estado,
            'descricao': i.descricao,
            'ficha': i.ficha,
          });
        }
      }
    });
  }

  /// Monta a saída a partir de um laudo lido (PDF do Guess ou de outra empresa).
  Future<void> montarSaidaDeEstrutura(String saidaId, List<AmbienteEntrada> ambientesEntrada, ResumoEntrada resumo) async {
    await db.transaction((txn) async {
      await txn.update('vistoria', {'entrada_resumo': resumo.paraJson()}, where: 'id = ?', whereArgs: [saidaId]);
      var ordemAmb = 0;
      for (final a in ambientesEntrada) {
        final novoAmb = _uuid.v4();
        await txn.insert('ambiente', {
          'id': novoAmb,
          'vistoria_id': saidaId,
          'nome': a.nome,
          'complemento': '',
          'observacao': '',
          'ordem': ordemAmb++,
        });
        final porNumero = <String, String>{};
        var ordem = 0;
        for (final i in a.itens) {
          final novo = _uuid.v4();
          if (i.numero.isNotEmpty) porNumero[i.numero] = novo;
          final pai = i.paiNumero.isEmpty ? null : porNumero[i.paiNumero];
          await txn.insert('item', {
            'id': novo,
            'ambiente_id': novoAmb,
            'nome': i.nome,
            'ordem': ordem++,
            'subitem': pai != null ? 1 : 0,
            'pai_id': pai,
            'entrada_texto': i.texto,
          });
        }
      }
    });
  }

  /// Monta a revistoria a partir da saída: só os itens com apontamento (e as
  /// faxinas), cada um com o texto da saída para conferir se o reparo foi feito.
  Future<void> montarRevistoriaDaSaida(String revistoriaId, String saidaId) async {
    final ambs = await ambientes(saidaId);
    final itensPorAmb = {for (final a in ambs) a.id: await itens(a.id)};
    await db.transaction((txn) async {
      await txn.update('vistoria', {'entrada_id': saidaId, 'entrada_resumo': const ResumoEntrada(origem: 'saida').paraJson()},
          where: 'id = ?', whereArgs: [revistoriaId]);
      var ordemAmb = 0;
      for (final a in ambs) {
        final apontados = [for (final i in itensPorAmb[a.id]!) if (i.alterado && i.temTexto) i];
        if (apontados.isEmpty && a.faxina != true) continue;
        final novoAmb = _uuid.v4();
        await txn.insert('ambiente', {
          'id': novoAmb,
          'vistoria_id': revistoriaId,
          'nome': a.nome,
          'complemento': a.complemento,
          'observacao': '',
          'ordem': ordemAmb++,
        });
        var ordem = 0;
        if (a.faxina == true) {
          await txn.insert('item', {
            'id': _uuid.v4(),
            'ambiente_id': novoAmb,
            'nome': 'Faxina',
            'ordem': ordem++,
            'entrada_texto': a.faxinaTexto.isEmpty ? 'Realizar faxina completa no ambiente e em todos os seus itens.' : a.faxinaTexto,
          });
        }
        for (final i in apontados) {
          await txn.insert('item', {
            'id': _uuid.v4(),
            'ambiente_id': novoAmb,
            'nome': i.nome,
            'ordem': ordem++,
            // A "entrada" da revistoria é o apontamento da saída; as fotos da saída servem para comparar.
            'entrada_item_id': i.id,
            'entrada_texto': i.reparo.isEmpty ? i.descricao : '${i.descricao} (${i.reparo})',
          });
        }
      }
    });
  }

  /// Fotos da entrada para o item da saída.
  Future<List<FotoSalva>> fotosDaEntrada(Item itemSaida) async =>
      itemSaida.entradaItemId == null ? const [] : fotosDoItem(itemSaida.entradaItemId!);

  // ---------- Medidores ----------

  Future<List<Medidor>> medidores(String vistoriaId) async {
    final linhas = await db.query('medidor', where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
    final porTipo = {for (final l in linhas) l['tipo']: l};
    return [
      for (final t in TipoMedidor.values)
        if (porTipo[t.name] case final l?)
          Medidor(
            vistoriaId: vistoriaId,
            tipo: t,
            ligado: l['ligado'] == null ? null : (l['ligado'] as int) == 1,
            numero: l['numero'] as String,
            leitura: l['leitura'] as String,
            naoPossui: ((l['nao_possui'] as int?) ?? 0) == 1,
            semAcesso: ((l['sem_acesso'] as int?) ?? 0) == 1,
            motivoSemAcesso: (l['motivo_sem_acesso'] as String?) ?? '',
          )
        else
          Medidor(vistoriaId: vistoriaId, tipo: t),
    ];
  }

  Future<void> salvarMedidor(Medidor m) => db.insert(
        'medidor',
        {
          'vistoria_id': m.vistoriaId,
          'tipo': m.tipo.name,
          'ligado': m.ligado == null ? null : (m.ligado! ? 1 : 0),
          'numero': m.numero,
          'leitura': m.leitura,
          'nao_possui': m.naoPossui ? 1 : 0,
          'sem_acesso': m.semAcesso ? 1 : 0,
          // Motivo só vale com "sem acesso" (desmarcou: some do laudo).
          'motivo_sem_acesso': m.semAcesso ? m.motivoSemAcesso.trim() : '',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // ---------- Fotos ----------

  @override
  Future<void> inserir(FotoSalva foto) =>
      db.insert('foto', foto.paraMapa(), conflictAlgorithm: ConflictAlgorithm.abort);

  @override
  Future<void> excluir(String id) => db.delete('foto', where: 'id = ?', whereArgs: [id]);

  @override
  Future<List<FotoSalva>> pendentesDeEnvio(String vistoriaId) async {
    final linhas = await db.query('foto',
        where: 'vistoria_id = ? AND enviada_em IS NULL', whereArgs: [vistoriaId], orderBy: 'capturada_em');
    return linhas.map(_foto).toList();
  }

  /// Fotos e vídeos do item (sem os originais de fotos editadas, salvo [comOcultas]).
  Future<List<FotoSalva>> fotosDoItem(String itemId, {bool comOcultas = false}) async {
    final linhas = await db.query('foto',
        where: comOcultas ? 'item_id = ?' : 'item_id = ? AND oculta = 0', whereArgs: [itemId], orderBy: 'capturada_em');
    return linhas.map(_foto).toList();
  }

  /// Esconde a foto (original de uma foto editada): continua guardada como prova.
  Future<void> ocultar(String fotoId) async {
    await db.update('foto', {'oculta': 1, 'grupo_id': null}, where: 'id = ?', whereArgs: [fotoId]);
  }

  /// Junta a foto nova às repetidas do item (mesmo ângulo, mesma posição) e
  /// elege a mais nítida como representante. Devolve quantas fotos o grupo tem
  /// (0 = não é repetida).
  Future<int> agruparRepetida(FotoSalva nova) async {
    if (nova.ehVideo || nova.assinatura == null || ehFotoDeDefeito(nova.marcacao)) return 0;
    final todas = await fotosDoItem(nova.itemId);
    final fotos =
        todas.where((f) => !f.ehVideo && f.assinatura != null && !ehFotoDeDefeito(f.marcacao)).toList();
    AssinaturaFoto ass(FotoSalva f) => AssinaturaFoto(f.id, f.assinatura!, f.nitidez ?? 0, f.capturadaEm, f.grupoId);
    final par = repetidaDe(ass(nova), fotos.map(ass));
    if (par == null) return 0;
    final grupoAntigo = par.grupo;
    final membros = fotos
        .where((f) => f.id == nova.id || f.id == par.id || (grupoAntigo != null && f.grupoId == grupoAntigo))
        .toList();
    // Teto (18/12/2026): as repetidas escondem no máximo metade das fotos do item. Passou disso, a foto nova
    // fica visível, sem grupo: ninguém perde foto por causa do agrupamento.
    final idsDoGrupo = membros.map((m) => m.id).toSet();
    final escondidasFora = todas.where((f) => f.repetidaEscondida && !idsDoGrupo.contains(f.id)).length;
    if (escondidasFora + (membros.length - 1) > maximoEscondidas(todas.length)) return 0;
    final rep = representante(membros.map(ass));
    await db.transaction((txn) async {
      for (final m in membros) {
        await txn.update('foto', {'grupo_id': rep.id}, where: 'id = ?', whereArgs: [m.id]);
      }
    });
    return membros.length;
  }

  /// Desfaz um grupo de repetidas (todas voltam a aparecer separadas).
  Future<void> desagrupar(String grupoId) =>
      db.update('foto', {'grupo_id': null}, where: 'grupo_id = ?', whereArgs: [grupoId]);

  Future<int> videosDoItem(String itemId) async =>
      Sqflite.firstIntValue(await db.rawQuery(
          "SELECT COUNT(*) FROM foto WHERE item_id = ? AND midia = 'video' AND oculta = 0", [itemId])) ??
      0;

  Future<void> marcarFoto(String fotoId, String? marcacao) =>
      db.update('foto', {'marcacao': marcacao}, where: 'id = ?', whereArgs: [fotoId]);

  /// Marcações das fotos de cada item da vistoria (para conferir fotos × texto).
  Future<Map<String, List<String?>>> marcacoesPorItem(String vistoriaId) async {
    final linhas = await db.query('foto',
        columns: ['item_id', 'marcacao'], where: 'vistoria_id = ? AND oculta = 0', whereArgs: [vistoriaId]);
    final mapa = <String, List<String?>>{};
    for (final l in linhas) {
      mapa.putIfAbsent(l['item_id'] as String, () => []).add(l['marcacao'] as String?);
    }
    return mapa;
  }

  /// Quantidade de fotos por item da vistoria (para "Qtde · Fotos · Descrição").
  Future<Map<String, int>> fotosPorItem(String vistoriaId) async {
    final linhas = await db.rawQuery(
        'SELECT item_id, COUNT(*) AS n FROM foto WHERE vistoria_id = ? AND oculta = 0 GROUP BY item_id', [vistoriaId]);
    return {for (final l in linhas) l['item_id'] as String: l['n'] as int};
  }

  Future<int> totalFotos(String vistoriaId) async =>
      Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM foto WHERE vistoria_id = ? AND oculta = 0', [vistoriaId])) ?? 0;

  /// Ids das fotos da galeria já importadas (para não duplicar).
  Future<Set<String>> origensImportadas(String vistoriaId) async {
    final linhas = await db.query('foto',
        columns: ['origem_id'], where: "vistoria_id = ? AND origem = 'galeria' AND origem_id IS NOT NULL", whereArgs: [vistoriaId]);
    return {for (final l in linhas) l['origem_id'] as String};
  }

  /// Ids da galeria já importados em QUALQUER vistoria (uma foto da câmera nunca entra duas vezes).
  Future<Set<String>> todasOrigensImportadas() async {
    final linhas = await db.query('foto',
        columns: ['origem_id'], where: "origem = 'galeria' AND origem_id IS NOT NULL");
    return {for (final l in linhas) l['origem_id'] as String};
  }

  /// Fotos e vídeos que vieram da galeria (inclusive os escondidos), para a varredura que tira da galeria o
  /// que já está guardado no app.
  Future<List<FotoSalva>> fotosImportadasDaGaleria() async {
    final linhas = await db.query('foto',
        where: "origem = 'galeria' AND origem_id IS NOT NULL", orderBy: 'capturada_em DESC');
    return linhas.map(_foto).toList();
  }

  /// Grava a ficha da galeria de uma foto recém-importada.
  Future<void> registrarFichaGaleria(String fotoId, FichaGaleria f) => db.insert(
        'galeria_ficha',
        {
          'foto_id': fotoId,
          'origem_id': f.id,
          'bytes': f.bytes,
          'criada_ms': f.criadaEmMs,
          'tomada_ms': f.tomadaEmMs,
          'nome': f.nome,
          'caminho_relativo': f.caminhoRelativo,
          'caminho_completo': f.caminhoCompleto,
          'pasta': f.pasta,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// Fichas da galeria gravadas na importação, por id da foto. Foto antiga (antes da ficha) não aparece.
  Future<Map<String, FichaGaleria>> fichasGaleriaRegistradas() async {
    final linhas = await db.query('galeria_ficha');
    return {
      for (final l in linhas)
        l['foto_id'] as String: FichaGaleria(
          id: l['origem_id'] as String,
          bytes: l['bytes'] as int?,
          criadaEmMs: l['criada_ms'] as int?,
          tomadaEmMs: l['tomada_ms'] as int?,
          nome: l['nome'] as String?,
          caminhoRelativo: l['caminho_relativo'] as String?,
          caminhoCompleto: l['caminho_completo'] as String?,
          pasta: l['pasta'] as String?,
        ),
    };
  }

  FotoSalva _foto(Map<String, Object?> l) => FotoSalva(
        id: l['id'] as String,
        vistoriaId: l['vistoria_id'] as String,
        ambiente: l['ambiente'] as String,
        item: l['item'] as String,
        itemId: l['item_id'] as String,
        caminho: l['caminho'] as String,
        sha256: l['sha256'] as String,
        bytes: l['bytes'] as int,
        capturadaEm: DateTime.parse(l['capturada_em'] as String).toLocal(),
        lente: l['lente'] as String,
        origem: l['origem'] as String,
        origemId: l['origem_id'] as String?,
        marcacao: l['marcacao'] as String?,
        midia: l['midia'] as String,
        duracaoMs: l['duracao_ms'] as int?,
        assinatura: l['assinatura'] as int?,
        nitidez: (l['nitidez'] as num?)?.toDouble(),
        grupoId: l['grupo_id'] as String?,
        oculta: (l['oculta'] as int) == 1,
      );
}
