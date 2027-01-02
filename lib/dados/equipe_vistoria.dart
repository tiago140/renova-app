import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../dominio/catalogo.dart';
import '../dominio/divisao.dart';
import '../dominio/modelos_painel.dart';
import 'banco.dart';
import 'fila_envio.dart';
import 'sessao.dart';
import 'snapshot_vistoria.dart';

/// Vistoria em equipe neste celular (ver painel/EQUIPE_VISTORIA.md):
/// - tabela local `equipe_local` (estado da equipe, pedidos sem internet, "minha parte concluída");
/// - Pegar / Liberar / Concluir minha parte / Juntar agora (RPCs `rv_equipe_*`);
/// - sincronização da estrutura (ambientes) e do estado, a cada 30 s com a vistoria aberta;
/// - envio da PARTE no lugar de `app_vistorias` (gancho em MotorEnvio._enviarDados).
///
/// O app nunca cria equipe: ela vem da agenda (definida no painel).

/// Equipe de uma vistoria, como está guardada neste celular.
@immutable
class EquipeLocal {
  final String vistoriaId;
  final String meuEmail;
  final EstadoEquipe estado;
  final List<PedidoEquipe> pendentes;
  final bool parteConcluida;

  const EquipeLocal({
    required this.vistoriaId,
    required this.meuEmail,
    required this.estado,
    this.pendentes = const [],
    this.parteConcluida = false,
  });

  bool get souLider => estado.ehLider(meuEmail);

  /// Membro que não é o líder: medidores, chaves e Geral são do líder.
  bool get souAjudante => !souLider;

  String? donoDe(String chave) => donoDeAmbiente(estado, chave, pendentes: pendentes, eu: meuEmail);

  bool podeEditar(String chave) => podeEditarAmbiente(estado, chave, meuEmail, pendentes: pendentes);
}

/// Alias (o nome curto `donoDe` fica para o EquipeLocal).
String? donoDeAmbiente(EstadoEquipe e, String chave, {List<PedidoEquipe> pendentes = const [], String? eu}) =>
    donoDe(e, chave, pendentes: pendentes, eu: eu);

/// Resultado de uma sincronização com o servidor.
class ResultadoEquipe {
  final EquipeLocal? equipe;

  /// Frases para mostrar (ex.: "Cozinha ficou com Bruno; o que você fez foi guardado").
  final List<String> avisos;
  final bool online;

  const ResultadoEquipe(this.equipe, {this.avisos = const [], this.online = true});
}

class EquipeVistoria {
  EquipeVistoria._();

  static Future<void> preparar(DatabaseExecutor db) => db.execute('''
    CREATE TABLE IF NOT EXISTS equipe_local (
      vistoria_id TEXT PRIMARY KEY,
      agenda_id TEXT,
      meu_email TEXT NOT NULL,
      estado TEXT NOT NULL,
      pendentes TEXT NOT NULL DEFAULT '[]',
      parte_concluida INTEGER NOT NULL DEFAULT 0,
      atualizado_em TEXT NOT NULL
    )''');

  /// Carrega as subpastas do Storage das vistorias de equipe (caminhoNoServidor usa).
  static Future<void> carregarPastas(DatabaseExecutor db) async {
    try {
      await preparar(db);
      for (final l in await db.query('equipe_local', columns: ['vistoria_id', 'meu_email'])) {
        pastasEquipe[l['vistoria_id'] as String] = pastaDoMembro(l['meu_email'] as String);
      }
    } catch (e) {
      debugPrint('EquipeVistoria: pastas não carregadas: $e');
    }
  }

  static EquipeLocal _deLinha(Map<String, Object?> l) => EquipeLocal(
        vistoriaId: l['vistoria_id'] as String,
        meuEmail: (l['meu_email'] as String).toLowerCase(),
        estado: EstadoEquipe.deJson((jsonDecode(l['estado'] as String) as Map).cast<String, Object?>()),
        pendentes: [
          for (final p in (jsonDecode((l['pendentes'] as String?) ?? '[]') as List)) PedidoEquipe.deJson(p as Map),
        ],
        parteConcluida: (l['parte_concluida'] as int? ?? 0) == 1,
      );

  /// A equipe desta vistoria (null = vistoria de um vistoriador só).
  static Future<EquipeLocal?> daVistoria(Banco banco, String vistoriaId) async {
    await preparar(banco.db);
    final l = await banco.db.query('equipe_local', where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
    return l.isEmpty ? null : _deLinha(l.first);
  }

  static Future<void> _gravar(Banco banco, EquipeLocal e, {String? agendaId}) async {
    await preparar(banco.db);
    final linha = {
      'vistoria_id': e.vistoriaId,
      'meu_email': e.meuEmail,
      'estado': jsonEncode(e.estado.bruto),
      'pendentes': jsonEncode([for (final p in e.pendentes) p.toJson()]),
      'parte_concluida': e.parteConcluida ? 1 : 0,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    };
    final n = await banco.db.update('equipe_local', linha, where: 'vistoria_id = ?', whereArgs: [e.vistoriaId]);
    if (n == 0) await banco.db.insert('equipe_local', {...linha, 'agenda_id': agendaId});
    pastasEquipe[e.vistoriaId] = pastaDoMembro(e.meuEmail);
  }

  /// "Iniciar" na agenda de uma vistoria de equipe: guarda a equipe (a vistoria
  /// local já foi criada com o id da equipe). Não apaga o estado que já houver.
  static Future<EquipeLocal> registrar(Banco banco, EquipeAgenda equipe, {required String agendaId, required String meuEmail}) async {
    final atual = await daVistoria(banco, equipe.vistoriaId);
    if (atual != null) return atual;
    final nova = EquipeLocal(
      vistoriaId: equipe.vistoriaId,
      meuEmail: meuEmail.toLowerCase(),
      estado: EstadoEquipe.daAgenda(equipe, agendaId: agendaId),
    );
    await _gravar(banco, nova, agendaId: agendaId);
    return nova;
  }

  static SupabaseClient? get _cliente => Sessao.iniciada && Sessao.logado ? Supabase.instance.client : null;

  static const _timeout = Duration(seconds: 15);

  /// Progresso deste celular por ambiente (itens com texto/situação e fotos).
  static Future<Map<String, ProgressoAmbiente>> progressoLocal(Banco banco, String vistoriaId) async {
    final linhas = await banco.db.rawQuery('''
      SELECT a.id AS chave, COUNT(i.id) AS itens,
             SUM(CASE WHEN i.descricao != '' OR i.situacao != '' THEN 1 ELSE 0 END) AS prontos,
             (SELECT COUNT(*) FROM foto f JOIN item i2 ON i2.id = f.item_id
               WHERE i2.ambiente_id = a.id AND f.oculta = 0) AS fotos
        FROM ambiente a LEFT JOIN item i ON i.ambiente_id = a.id
       WHERE a.vistoria_id = ? GROUP BY a.id''', [vistoriaId]);
    return {
      for (final l in linhas)
        l['chave'] as String: ProgressoAmbiente(
          itens: (l['itens'] as int?) ?? 0,
          prontos: (l['prontos'] as int?) ?? 0,
          fotos: (l['fotos'] as int?) ?? 0,
        ),
    };
  }

  /// Pedido de pegar/liberar: vale na hora neste celular (otimista) e sobe
  /// quando houver internet. Devolve o resultado da sincronização.
  static Future<ResultadoEquipe> pedir(Banco banco, ModelosPainel modelos, String vistoriaId, String chave, String acao) async {
    final e = await daVistoria(banco, vistoriaId);
    if (e == null) return const ResultadoEquipe(null);
    final nova = EquipeLocal(
      vistoriaId: e.vistoriaId,
      meuEmail: e.meuEmail,
      estado: e.estado,
      pendentes: acrescentarPedido(e.pendentes, PedidoEquipe(chave, acao, DateTime.now().toUtc())),
      parteConcluida: e.parteConcluida,
    );
    await _gravar(banco, nova);
    return sincronizar(banco, modelos, vistoriaId);
  }

  /// Membro (não líder) terminou os ambientes dele: a parte sobe marcada como concluída. [concluida] falso reabre
  /// (Tiago, 02/01/2027): volta a editar e a parte sobe de novo como aberta.
  static Future<void> concluirMinhaParte(Banco banco, String vistoriaId, {bool concluida = true}) async {
    final e = await daVistoria(banco, vistoriaId);
    if (e == null) return;
    await _gravar(
        banco,
        EquipeLocal(
            vistoriaId: e.vistoriaId, meuEmail: e.meuEmail, estado: e.estado, pendentes: e.pendentes, parteConcluida: concluida));
    // Força o reenvio dos dados (o snapshot pode não ter mudado).
    await FilaEnvio.preparar(banco.db);
    final fila = FilaEnvio(banco.db);
    if (await fila.item(idFila(TipoFila.dados, vistoriaId)) != null) {
      await fila.reabrir(idFila(TipoFila.dados, vistoriaId), agora: DateTime.now());
    }
  }

  /// "Juntar agora" (líder): o servidor monta a vistoria única com as partes que já chegaram.
  static Future<Map<String, Object?>> juntarAgora(String vistoriaId) async {
    final c = _cliente;
    if (c == null) throw const ErroEnvio('Entre e conecte-se à internet para juntar a vistoria.');
    final r = await c.rpc('rv_juntar_vistoria', params: {'p_vistoria': vistoriaId}).timeout(_timeout);
    return (r as Map).cast<String, Object?>();
  }

  /// Fala com o servidor: sobe os pedidos pendentes, publica os ambientes deste
  /// celular, baixa o estado da equipe e cria aqui os ambientes que faltam.
  /// Sem internet devolve o que está guardado (online = false). Nunca lança.
  static Future<ResultadoEquipe> sincronizar(Banco banco, ModelosPainel modelos, String vistoriaId) async {
    var e = await daVistoria(banco, vistoriaId);
    if (e == null) return const ResultadoEquipe(null);
    final c = _cliente;
    if (c == null) return ResultadoEquipe(e, online: false);
    final avisos = <String>[];
    final inicio = DateTime.now().toUtc();
    try {
      // 1) Pedidos feitos sem internet (o servidor decide; o primeiro leva). Todos
      // saem da lista: os aceitos já valem lá, os recusados viram aviso.
      for (final p in e.pendentes) {
        final fn = p.acao == 'liberar' ? 'rv_equipe_liberar' : 'rv_equipe_pegar';
        final r = await c.rpc(fn, params: {'p_vistoria': vistoriaId, 'p_chave': p.chave}).timeout(_timeout);
        if (r is Map && r['ok'] != true) {
          final quem = e.estado.membro('${r['responsavel'] ?? ''}').primeiroNome;
          final nome = await _nomeAmbiente(banco, p.chave);
          avisos.add(p.acao == 'pegar'
              ? '$nome ficou com $quem. O que você fez lá foi guardado e o painel vê as duas versões.'
              : 'Não deu para liberar $nome (está com $quem).');
        }
      }
      // 2) Ambientes deste celular na estrutura combinada (só acrescenta).
      final ambientes = await banco.db.query('ambiente', where: 'vistoria_id = ?', whereArgs: [vistoriaId], orderBy: 'ordem');
      if (ambientes.isNotEmpty) {
        await c.rpc('rv_equipe_publicar_estrutura', params: {
          'p_vistoria': vistoriaId,
          'p_ambientes': estruturaParaPublicar([for (final a in ambientes) Map<String, Object?>.of(a)]),
        }).timeout(_timeout);
      }
      // 3) Estado da equipe.
      final r = await c.rpc('rv_equipe_estado', params: {'p_vistoria': vistoriaId}).timeout(_timeout);
      if (r is! Map) return ResultadoEquipe(e, avisos: avisos);
      final estado = EstadoEquipe.deJson(r.cast<String, Object?>());
      // Pedido feito enquanto sincronizava fica para a próxima vez.
      final fresca = await daVistoria(banco, vistoriaId);
      final novos = [
        for (final p in fresca?.pendentes ?? const <PedidoEquipe>[])
          if (p.em.isAfter(inicio)) p,
      ];
      e = EquipeLocal(
          vistoriaId: e.vistoriaId,
          meuEmail: e.meuEmail,
          estado: estado,
          pendentes: novos,
          parteConcluida: fresca?.parteConcluida ?? e.parteConcluida); // o banco manda: concluir ou reabrir no meio do envio vale
      await _gravar(banco, e);
      // 4) Ambientes que os outros criaram e este celular ainda não tem.
      await _criarFaltando(banco, modelos, vistoriaId, ambientesFaltando(estado, [for (final a in ambientes) a['id'] as String]));
      return ResultadoEquipe(e, avisos: avisos);
    } catch (erro) {
      debugPrint('EquipeVistoria.sincronizar: $erro');
      return ResultadoEquipe(e, avisos: avisos, online: false);
    }
  }

  static Future<String> _nomeAmbiente(Banco banco, String chave) async {
    final l = await banco.db.query('ambiente', columns: ['nome', 'complemento'], where: 'id = ?', whereArgs: [chave]);
    if (l.isEmpty) return 'O ambiente';
    final c = (l.first['complemento'] as String?) ?? '';
    return c.isEmpty ? l.first['nome'] as String : '${l.first['nome']} – $c';
  }

  /// Cria aqui, com o MESMO id, os ambientes da estrutura combinada (itens
  /// iniciais do modelo do painel; cada celular tem os seus itens).
  static Future<void> _criarFaltando(Banco banco, ModelosPainel modelos, String vistoriaId, List<AmbienteEstrutura> faltam) async {
    if (faltam.isEmpty) return;
    await banco.db.transaction((txn) async {
      for (final a in faltam) {
        await txn.insert('ambiente', {
          'id': a.chave,
          'vistoria_id': vistoriaId,
          'nome': a.nome,
          'complemento': a.complemento,
          'observacao': '',
          'ordem': a.ordem,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        var ordem = 0;
        final base = a.tipo.replaceFirst(RegExp(r' \d+$'), '');
        for (final i in modelos.itensIniciais(tipoDoModelo(base), ModeloAmbiente.painel)) {
          await txn.insert('item', {
            'id': const Uuid().v4(),
            'ambiente_id': a.chave,
            'nome': i.nome,
            'ordem': ordem++,
            'subitem': i.subitem ? 1 : 0,
            'cantos': i.cantos ? 1 : 0,
          });
        }
      }
    });
  }

  /// Gancho do envio de dados: se a vistoria é de equipe, manda a PARTE deste
  /// membro (rv_equipe_enviar_parte) no lugar de gravar `app_vistorias`.
  /// Devolve false para vistoria comum (o envio normal segue).
  static Future<bool> enviarParteSeEquipe(
    Banco banco,
    ServidorNuvem servidor,
    String vistoriaId,
    Map<String, Object?> snapshot,
    String hash,
  ) async {
    final e = await daVistoria(banco, vistoriaId);
    if (e == null) return false;
    final status = ((snapshot['vistoria'] as Map?)?['status'] as String?) ?? '';
    final concluida = e.parteConcluida ||
        (e.souLider && (status == 'finalizadaAguardandoEnvio' || status == 'enviada'));
    final parte = prepararParte(snapshot, estado: e.estado, eu: e.meuEmail, pendentes: e.pendentes, concluida: concluida);
    await servidor.rpc('rv_equipe_enviar_parte', {
      'p_vistoria': vistoriaId,
      'p_snapshot': parte,
      'p_hash': hash,
      'p_concluida': concluida,
    });
    return true;
  }
}
