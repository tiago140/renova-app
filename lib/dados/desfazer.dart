// "Desfazer" das últimas 3 ações da vistoria (Tiago, 26/11/2026): excluir ambiente, item ou foto, editar e
// duplicar ambiente. Antes de cada ação o app guarda as linhas do banco que ela muda (ambiente, itens, fotos);
// desfazer grava de volta essas linhas e apaga o que a ação criou. As fotos excluídas só saem do celular
// quando a ação deixa de poder ser desfeita (passa das 3 últimas). Fica gravado nas preferências: vale mesmo
// se o app fechar.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../dominio/modelos.dart';
import 'banco.dart';
import 'cofre_fotos.dart';
import 'preferencias.dart';

typedef Linhas = Map<String, List<Map<String, Object?>>>;

class AcaoDesfazer {
  final String rotulo; // "Excluir Cozinha"
  final Linhas linhas; // como estavam antes (voltam com "replace")
  final Map<String, List<String>> criados; // ids criados pela ação (saem ao desfazer)
  final List<String> arquivos; // fotos guardadas até a ação sair da lista
  final String quando;

  const AcaoDesfazer({required this.rotulo, this.linhas = const {}, this.criados = const {}, this.arquivos = const [],
      this.quando = ''});

  Map<String, Object?> json() => {'rotulo': rotulo, 'linhas': linhas, 'criados': criados, 'arquivos': arquivos, 'quando': quando};

  static AcaoDesfazer ler(Map<String, Object?> j) => AcaoDesfazer(
        rotulo: '${j['rotulo'] ?? ''}',
        linhas: {
          for (final e in ((j['linhas'] as Map?) ?? const {}).entries)
            '${e.key}': [for (final l in (e.value as List)) (l as Map).cast<String, Object?>()],
        },
        criados: {
          for (final e in ((j['criados'] as Map?) ?? const {}).entries) '${e.key}': [for (final x in (e.value as List)) '$x'],
        },
        arquivos: [for (final x in ((j['arquivos'] as List?) ?? const [])) '$x'],
        quando: '${j['quando'] ?? ''}',
      );
}

class Desfazer {
  static const maximo = 3;

  /// Muda a cada ação registrada ou desfeita (o botão da tela escuta).
  static final mudou = ValueNotifier<int>(0);

  static String _chave(String vistoriaId) => 'desfazer.$vistoriaId';

  static List<AcaoDesfazer> lista(String vistoriaId) {
    final t = Preferencias.instancia.lerTexto(_chave(vistoriaId)) ?? '';
    if (t.isEmpty) return const [];
    try {
      return [for (final j in (jsonDecode(t) as List)) AcaoDesfazer.ler((j as Map).cast<String, Object?>())];
    } catch (_) {
      return const [];
    }
  }

  static void _gravar(String vistoriaId, List<AcaoDesfazer> l) {
    Preferencias.instancia.gravarTexto(_chave(vistoriaId), jsonEncode([for (final a in l) a.json()]));
    mudou.value++;
  }

  /// Guarda a ação no topo; a 4ª mais antiga sai (e as fotos dela saem do celular).
  static Future<void> registrar(String vistoriaId, AcaoDesfazer a) async {
    final l = [AcaoDesfazer(rotulo: a.rotulo, linhas: a.linhas, criados: a.criados, arquivos: a.arquivos,
        quando: DateTime.now().toIso8601String()), ...lista(vistoriaId)];
    final sai = l.length > maximo ? l.sublist(maximo) : const <AcaoDesfazer>[];
    _gravar(vistoriaId, l.take(maximo).toList());
    for (final x in sai) {
      await apagarArquivos(x.arquivos);
    }
  }

  static Future<void> apagarArquivos(List<String> caminhos) async {
    for (final c in caminhos) {
      for (final f in [File(c), File(nomeMiniatura(c))]) {
        try {
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    }
  }

  /// Desfaz as [quantas] ações mais recentes (na ordem: a mais nova primeiro). Devolve os rótulos desfeitos.
  static Future<List<String>> desfazer(Banco banco, String vistoriaId, {int quantas = 1}) async {
    final l = [...lista(vistoriaId)];
    final feitos = <String>[];
    for (var i = 0; i < quantas && l.isNotEmpty; i++) {
      final a = l.removeAt(0);
      await banco.db.transaction((txn) async {
        for (final e in a.criados.entries) {
          for (final id in e.value) {
            await txn.delete(e.key, where: 'id = ?', whereArgs: [id]);
          }
        }
        // ambiente antes dos itens, itens antes das fotos
        for (final t in ['ambiente', 'item', 'foto']) {
          for (final linha in a.linhas[t] ?? const <Map<String, Object?>>[]) {
            await txn.insert(t, linha, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      });
      feitos.add(a.rotulo);
    }
    _gravar(vistoriaId, l);
    return feitos;
  }

  // ------------------------------------------------------------ fotografias das linhas antes da ação

  static Future<List<String>> _comSubitens(Database db, List<String> raizes) async {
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
    return ids;
  }

  static Future<Linhas> linhasDosItens(Banco banco, List<String> raizes) async {
    final ids = await _comSubitens(banco.db, raizes);
    final itens = <Map<String, Object?>>[];
    final fotos = <Map<String, Object?>>[];
    for (final id in ids) {
      itens.addAll(await banco.db.query('item', where: 'id = ?', whereArgs: [id]));
      fotos.addAll(await banco.db.query('foto', where: 'item_id = ?', whereArgs: [id]));
    }
    return {'item': itens, 'foto': fotos};
  }

  static Future<Linhas> linhasDoAmbiente(Banco banco, String ambienteId) async {
    final amb = await banco.db.query('ambiente', where: 'id = ?', whereArgs: [ambienteId]);
    final raizes = [for (final i in await banco.db.query('item', columns: ['id'], where: 'ambiente_id = ?', whereArgs: [ambienteId])) i['id'] as String];
    final resto = await linhasDosItens(banco, raizes);
    return {'ambiente': amb, ...resto};
  }

  static Future<String?> vistoriaDoItem(Banco banco, String itemId) async {
    final r = await banco.db.rawQuery(
        'SELECT a.vistoria_id FROM item i JOIN ambiente a ON a.id = i.ambiente_id WHERE i.id = ?', [itemId]);
    return r.isEmpty ? null : r.first['vistoria_id'] as String?;
  }

  // ------------------------------------------------------------ ações com "Desfazer"

  static Future<void> excluirAmbiente(Banco banco, Ambiente a) async {
    final linhas = await linhasDoAmbiente(banco, a.id);
    final arquivos = [for (final f in linhas['foto'] ?? const <Map<String, Object?>>[]) '${f['caminho']}'];
    await banco.excluirAmbiente(a.id); // sem o cofre: as fotos ficam até a ação sair da lista
    await registrar(a.vistoriaId, AcaoDesfazer(rotulo: 'Excluir ${a.titulo}', linhas: linhas, arquivos: arquivos));
  }

  static Future<void> excluirItem(Banco banco, String itemId, String nome, {bool entradaEmBranco = false}) async {
    final vistoriaId = await vistoriaDoItem(banco, itemId);
    final linhas = await linhasDosItens(banco, [itemId]);
    final arquivos = [for (final f in linhas['foto'] ?? const <Map<String, Object?>>[]) '${f['caminho']}'];
    await banco.excluirItem(itemId, entradaEmBranco: entradaEmBranco);
    if (vistoriaId != null) {
      await registrar(vistoriaId, AcaoDesfazer(rotulo: 'Excluir $nome', linhas: linhas, arquivos: arquivos));
    }
  }

  static Future<void> excluirFoto(Banco banco, FotoSalva foto, String rotulo) async {
    // a foto e as do grupo dela (excluir a 1ª do grupo desfaz o grupo: desfazer volta tudo)
    final linhas = await banco.db.query('foto', where: 'id = ? OR grupo_id = ?', whereArgs: [foto.id, foto.id]);
    await banco.db.delete('foto', where: 'id = ?', whereArgs: [foto.id]);
    await registrar(foto.vistoriaId, AcaoDesfazer(rotulo: rotulo, linhas: {'foto': linhas}, arquivos: [foto.caminho]));
  }

  /// Chamar ANTES de mudar o texto dos itens: guarda como estavam.
  static Future<void> editarItens(Banco banco, String vistoriaId, List<String> ids, String rotulo,
      {List<String> criados = const []}) async {
    final antes = <Map<String, Object?>>[];
    for (final id in ids) {
      antes.addAll(await banco.db.query('item', where: 'id = ?', whereArgs: [id]));
    }
    await registrar(vistoriaId, AcaoDesfazer(rotulo: rotulo, linhas: {'item': antes}, criados: {'item': criados}));
  }

  static Future<void> editarAmbiente(Banco banco, Ambiente a, {required String nome, required String complemento,
      required String observacao}) async {
    final antes = await banco.db.query('ambiente', where: 'id = ?', whereArgs: [a.id]);
    await banco.db.update('ambiente', {'nome': nome, 'complemento': complemento, 'observacao': observacao},
        where: 'id = ?', whereArgs: [a.id]);
    await registrar(a.vistoriaId, AcaoDesfazer(rotulo: 'Editar ${a.titulo}', linhas: {'ambiente': antes}));
  }

  /// Depois de duplicar: desfazer apaga a cópia (ambiente e itens) e volta a ordem dos ambientes.
  static Future<void> registrarDuplicado(Banco banco, String vistoriaId, Ambiente copia, Linhas ordemAntes) async {
    final itens = [for (final i in await banco.db.query('item', columns: ['id'], where: 'ambiente_id = ?', whereArgs: [copia.id])) i['id'] as String];
    await registrar(vistoriaId, AcaoDesfazer(rotulo: 'Duplicar (${copia.nome})', linhas: ordemAntes,
        criados: {'item': itens, 'ambiente': [copia.id]}));
  }

  static Future<Linhas> ordemDosAmbientes(Banco banco, String vistoriaId) async =>
      {'ambiente': await banco.db.query('ambiente', where: 'vistoria_id = ?', whereArgs: [vistoriaId])};
}
