import 'dart:async';

import 'package:flutter/foundation.dart';

import 'backup_fotos.dart';
import 'fila_envio.dart';
import 'sincronizacao.dart' show MotorEnvio;
import 'snapshot_vistoria.dart';

/// "Reenviar agora" do painel (Tiago, 04/11/2026): a equipe pede, este celular manda de novo a versão atual da
/// vistoria (mesmo sem mudança) e as fotos que o servidor ainda não tem. Sem push: o app pergunta ao painel
/// (`rv_app_reenvios`) no máximo a cada minuto com o app aberto e em toda tarefa de segundo plano.
/// Quando tudo daquela vistoria está confirmado de novo, avisa (`rv_app_reenvio_feito`).
/// Servidor sem as funções (SQL ainda não rodado): segue em silêncio, como antes.
class ReenvioPainel {
  ReenvioPainel._();

  static const intervalo = Duration(minutes: 1);
  static DateTime _ultima = DateTime.fromMillisecondsSinceEpoch(0);

  /// Pedido em andamento neste processo: id do pedido → o que foi reaberto.
  static final _emAndamento = <String, PedidoReenvio>{};

  /// Algum pedido do escritório manda enviar agora, mesmo com "só Wi-Fi" (pelos dados móveis).
  static bool get forcando => _emAndamento.values.any((p) => p.forcar);

  /// Apaga a vistoria do celular (ligado no main: LimpezaLocal.removerVistoria). true = apagou.
  static Future<bool> Function(String vistoriaId)? aoRemover;

  @visibleForTesting
  static void zerar() {
    _ultima = DateTime.fromMillisecondsSinceEpoch(0);
    _emAndamento.clear();
  }

  /// Pergunta ao painel (respeitando o [intervalo], salvo [forcar]) e prepara os pedidos novos.
  /// Devolve true se pôs algo na fila agora (quem chamou deve rodar o envio de novo).
  static Future<bool> conferir(MotorEnvio motor, {bool forcar = false}) async {
    final agora = DateTime.now();
    if (!forcar && agora.difference(_ultima) < intervalo) return false;
    _ultima = agora;
    Object? r;
    try {
      r = await motor.servidor.rpc('rv_app_reenvios', {});
    } catch (e) {
      debugPrint('ReenvioPainel: não consultou: $e');
      return false;
    }
    var novo = false;
    for (final p in (r is List ? r : const [])) {
      if (p is! Map) continue;
      final id = '${p['id'] ?? ''}', vid = '${p['vistoria_id'] ?? ''}';
      if (id.isEmpty || vid.isEmpty || _emAndamento.containsKey(id)) continue;
      final noServidor = {for (final f in (p['fotos'] is List ? p['fotos'] as List : const [])) '$f'};
      final ped = await preparar(motor, pedidoId: id, vistoriaId: vid, fotosNoServidor: noServidor);
      if (ped == null) continue; // a vistoria não está neste celular
      _emAndamento[id] = ped.comControle(forcar: p['forcar'] == true, remover: p['remover'] == true);
      novo = true;
    }
    return novo;
  }

  /// Reabre os dados da vistoria e as fotos que o servidor não tem. Nulo = vistoria não está aqui
  /// (ou é uma cópia baixada de outro celular).
  static Future<PedidoReenvio?> preparar(MotorEnvio motor,
      {required String pedidoId, required String vistoriaId, required Set<String> fotosNoServidor}) async {
    final db = motor.banco.db, fila = motor.fila, agora = DateTime.now();
    await prepararTabelasRemotas(db);
    final existe = await db.query('vistoria', columns: ['id'], where: 'id = ?', whereArgs: [vistoriaId]);
    if (existe.isEmpty) return null;
    final remota = await db.query('vistoria_remota', where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
    if (remota.isNotEmpty) return null;
    motor.esquecerConferencia(vistoriaId);
    // os dados: a versão atual sobe de novo, mesmo igual à do servidor
    final idDados = idFila(TipoFila.dados, vistoriaId);
    if (await fila.item(idDados) == null) {
      await fila.garantir(TipoFila.dados, vistoriaId, vistoriaId, agora: agora);
    } else {
      await fila.reabrir(idDados, agora: agora);
    }
    // as fotos: as que o servidor não tem voltam para a fila
    final fotos = await db.rawQuery(
        'SELECT id FROM foto WHERE vistoria_id = ? AND id NOT IN (SELECT foto_id FROM foto_remota)', [vistoriaId]);
    var faltando = 0;
    for (final f in fotos) {
      final id = f['id'] as String;
      if (fotosNoServidor.contains(id)) continue;
      // Saiu do celular depois do backup de 24 h, já conferida no servidor: não há de onde reenviar, e não é perda.
      if (BackupFotos.semArquivos(vistoriaId)) continue;
      faltando++;
      await db.update('foto', {'enviada_em': null}, where: 'id = ?', whereArgs: [id]);
      for (final tipo in const [TipoFila.foto, TipoFila.miniatura]) {
        if (await fila.item(idFila(tipo, id)) == null) {
          await fila.garantir(tipo, id, vistoriaId, agora: agora);
        } else {
          await fila.reabrir(idFila(tipo, id), agora: agora);
        }
      }
    }
    return PedidoReenvio(pedidoId: pedidoId, vistoriaId: vistoriaId, fotosNoCelular: fotos.length, fotosFaltando: faltando);
  }

  /// Avisa o painel dos pedidos cuja vistoria já está toda confirmada de novo.
  static Future<int> concluir(MotorEnvio motor) async {
    var feitos = 0;
    for (final p in [..._emAndamento.values]) {
      // Tirar do celular só com o app aberto (a tarefa de segundo plano não apaga): o pedido espera.
      if (p.remover && aoRemover == null) continue;
      if (!await _todaConfirmada(motor, p.vistoriaId)) continue;
      try {
        await motor.servidor.rpc('rv_app_reenvio_feito', {'p_pedido': p.pedidoId, 'p_resultado': p.resultado()});
        _emAndamento.remove(p.pedidoId);
        feitos++;
        // "Tirar do celular" (controle do escritório, 27/11/2026): tudo confirmado no servidor → apaga daqui.
        if (p.remover && aoRemover != null) {
          try {
            if (await aoRemover!(p.vistoriaId)) {
              await motor.servidor.rpc('rv_app_reenvio_removido', {'p_pedido': p.pedidoId});
            }
          } catch (e) {
            debugPrint('ReenvioPainel: não tirou a vistoria do celular: $e');
          }
        }
      } catch (e) {
        debugPrint('ReenvioPainel: não avisou o painel: $e');
        // pedido cancelado no painel (não existe mais): esquece
        if ('$e'.contains('P0002') || '$e'.contains('não encontrado')) _emAndamento.remove(p.pedidoId);
      }
    }
    return feitos;
  }

  static Future<bool> _todaConfirmada(MotorEnvio motor, String vistoriaId) async {
    final db = motor.banco.db;
    final faltam = await db.rawQuery('SELECT COUNT(*) AS n FROM foto WHERE vistoria_id = ? AND enviada_em IS NULL', [vistoriaId]);
    if ((faltam.first['n'] as int) > 0) return false;
    final dados = await motor.fila.item(idFila(TipoFila.dados, vistoriaId));
    if (dados == null || dados.estado != EstadoFila.confirmado) return false;
    return dados.hash == hashSnapshot(await exportarVistoria(motor.banco, vistoriaId));
  }
}

@immutable
class PedidoReenvio {
  final String pedidoId;
  final String vistoriaId;
  final int fotosNoCelular;
  final int fotosFaltando;
  /// Envio forçado pelo escritório (sobe mesmo no "só Wi-Fi").
  final bool forcar;

  /// Depois de tudo confirmado, tirar a vistoria do celular.
  final bool remover;
  const PedidoReenvio({required this.pedidoId, required this.vistoriaId, required this.fotosNoCelular, required this.fotosFaltando,
      this.forcar = false, this.remover = false});

  PedidoReenvio comControle({required bool forcar, required bool remover}) => PedidoReenvio(
      pedidoId: pedidoId, vistoriaId: vistoriaId, fotosNoCelular: fotosNoCelular, fotosFaltando: fotosFaltando,
      forcar: forcar || remover, remover: remover);

  Map<String, Object?> resultado() =>
      {'dados': true, 'fotos_no_celular': fotosNoCelular, 'fotos_faltando': fotosFaltando, 'fotos_reenviadas': fotosFaltando};
}
