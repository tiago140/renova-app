import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../dominio/limpeza.dart';
import '../dominio/modelos.dart';
import 'backup_fotos.dart';
import 'banco.dart';
import 'cofre_fotos.dart';
import 'fila_envio.dart';
import 'relatorio_erros.dart';
import 'sessao.dart';
import 'sincronizacao.dart';
import 'snapshot_vistoria.dart';

/// Resultado de uma limpeza.
class ResultadoLimpeza {
  final int arquivos;
  final int bytes;

  /// Vistorias que saíram do celular.
  final int vistorias;

  /// Fotos que ficaram por ainda não estarem confirmadas no servidor.
  final int naoConfirmadas;

  /// Vistorias confirmadas e liberadas que ficaram só por esperar os dias
  /// da contestação (o "Liberar espaço" manual pode tirá-las).
  final int aguardandoDias;

  const ResultadoLimpeza(
      {this.arquivos = 0, this.bytes = 0, this.vistorias = 0, this.naoConfirmadas = 0, this.aguardandoDias = 0});
}

/// Libera espaço no celular sem nunca perder foto (regras em [oQueLimpar]).
///
/// Sozinha, a limpeza só tira uma vistoria inteira (fotos, miniaturas e dados)
/// quando o servidor confirma todas as fotos e o snapshot, a diz
/// liberada/encerrada e passou o prazo (rv_app_limpeza2,
/// padrão 1 dia, ajustável em rv_ajustes 'app_limpeza'). Até lá as fotos inteiras
/// ficam na pasta privada do app. O "Liberar espaço" do Perfil ([limpar] com
/// `manual: true`) dispensa só a espera dos dias — nunca a confirmação.
/// Roda sozinha ao abrir, a cada 30 min e depois de envios confirmados.
class LimpezaLocal {
  LimpezaLocal({
    required this.banco,
    required this.pastaVistorias,
    Future<Object?> Function()? consultarServidor,
    Future<bool> Function(String vistoriaId)? todaNaNuvem,
    this.fotosNoServidor,
    this.reenviar,
    this.backup = Duration.zero,
  })  : _consultar = consultarServidor,
        _todaNaNuvem = todaNaNuvem ?? Sincronizacao.instancia.vistoriaTodaNaNuvem;

  final Banco banco;

  /// Pasta `<app>/vistorias` do cofre (só arquivos dentro dela são apagados).
  final Directory pastaVistorias;
  final Future<Object?> Function()? _consultar;
  final Future<bool> Function(String) _todaNaNuvem;

  /// Fotos que o servidor confirma ter agora. Nulo = sem o passo do backup de 24 h (testes antigos).
  final Future<Set<String>> Function(String vistoriaId)? fotosNoServidor;

  /// Põe de volta na fila o que falta no servidor, a partir do backup.
  final Future<void> Function(String vistoriaId, Set<String> noServidor)? reenviar;

  /// Tempo mínimo com as fotos guardadas depois de tudo confirmado (no app, [tempoBackup]).
  final Duration backup;

  static LimpezaLocal? _instancia;
  static LimpezaLocal? get instancia => _instancia;

  /// Testes/prints: usa esta limpeza sem ligar os timers.
  @visibleForTesting
  static void usar(LimpezaLocal? l) => _instancia = l;

  /// Espaço usado pelas fotos/vídeos no celular (nulo = ainda medindo).
  final espaco = ValueNotifier<int?>(null);

  bool _rodando = false;
  Timer? _atraso;
  Timer? _laco;
  int _confirmadasVistas = -1;
  DateTime _ultimaConsulta = DateTime.fromMillisecondsSinceEpoch(0);

  /// Liga a limpeza automática (chamar no main, depois da sincronização).
  static LimpezaLocal iniciar({required Banco banco, required Directory raiz}) {
    final l = _instancia ??= LimpezaLocal(
        banco: banco,
        pastaVistorias: Directory(p.join(raiz.path, 'vistorias')),
        backup: tempoBackup,
        fotosNoServidor: Sincronizacao.instancia.fotosConfirmadas,
        reenviar: Sincronizacao.instancia.reenviarDoBackup);
    // Cada foto confirmada no servidor: limpa a grande (sem consultar o servidor).
    Sincronizacao.instancia.estado.addListener(l._aoMudarNuvem);
    // De tempos em tempos (e logo após abrir): pergunta ao servidor o que já foi liberado.
    l._laco ??= Timer.periodic(const Duration(minutes: 30), (_) => unawaited(l.limpar()));
    Timer(const Duration(seconds: 40), () => unawaited(l.limpar()));
    unawaited(l.medirEspaco());
    return l;
  }

  void _aoMudarNuvem() {
    final n = Sincronizacao.instancia.estado.value.confirmadas;
    if (n == _confirmadasVistas) return;
    _confirmadasVistas = n;
    _atraso?.cancel();
    _atraso = Timer(const Duration(seconds: 8), () {
      // Consulta o servidor no máximo a cada 10 min por aqui.
      final consultar = DateTime.now().difference(_ultimaConsulta) > const Duration(minutes: 10);
      unawaited(limpar(consultarServidor: consultar));
    });
  }

  Future<Object?> _consultarPadrao() async {
    final cliente = http.Client();
    try {
      return await ServidorNuvem(cliente: cliente, url: Sessao.url, chaveAnon: Sessao.chaveAnon, token: Sessao.tokenValido)
          .rpc('rv_app_limpeza2', {});
    } finally {
      cliente.close();
    }
  }

  /// Limpa o que as regras permitem. Sem resposta do servidor (sem internet
  /// ou login) nada sai: só ele sabe o que foi liberado e há quantos dias.
  /// [manual] (botão do Perfil): dispensa a espera dos dias da contestação.
  Future<ResultadoLimpeza> limpar({bool consultarServidor = true, bool manual = false}) async {
    if (_rodando) return const ResultadoLimpeza();
    _rodando = true;
    try {
      await prepararTabelasRemotas(banco.db);
      await FilaEnvio.preparar(banco.db);
      var liberadas = <String, LiberadaNoServidor>{};
      if (consultarServidor && (_consultar != null || Sessao.logado)) {
        try {
          liberadas = lerLimpezaServidor(await (_consultar ?? _consultarPadrao)());
          _ultimaConsulta = DateTime.now();
        } catch (_) {
          // Sem internet/login: só mede o espaço.
        }
      }
      final r = await _aplicar(liberadas, manual: manual);
      if (consultarServidor) await _encerrarBackups();
      await medirEspaco();
      return r;
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'limpeza');
      return const ResultadoLimpeza();
    } finally {
      _rodando = false;
    }
  }

  Future<ResultadoLimpeza> _aplicar(Map<String, LiberadaNoServidor> liberadas, {required bool manual}) async {
    final db = banco.db;
    final vistorias = {
      for (final v in await db.query('vistoria', columns: ['id', 'status', 'fim'])) v['id'] as String: v,
    };
    // Vistorias que o servidor liberou mas ainda estão na espera dos dias.
    final aguardando = <String>{};
    final comAjuste = {
      for (final l in await db.rawQuery("SELECT DISTINCT vistoria_id FROM refazer WHERE estado IN ('pendente', 'aberto')"))
        l['vistoria_id'] as String,
    };
    final remotas = {for (final l in await db.query('foto_remota', columns: ['foto_id'])) l['foto_id'] as String};
    final fotos = await db.query('foto', columns: ['id', 'vistoria_id', 'caminho', 'midia', 'enviada_em']);
    final todaNaNuvem = <String, bool>{};
    // Por vistoria: pode sair inteira? (falso assim que UMA foto não puder)
    final podeSair = <String, bool>{};
    var naoConfirmadas = 0;
    for (final f in fotos) {
      final id = f['id'] as String;
      final vid = f['vistoria_id'] as String;
      final confirmada = f['enviada_em'] != null || remotas.contains(id);
      if (!confirmada) {
        naoConfirmadas++;
        podeSair[vid] = false;
        continue;
      }
      final v = vistorias[vid];
      final status = v == null ? null : StatusVistoria.values.asNameMap()[v['status']];
      final fechada = v != null &&
          v['fim'] != null &&
          (status == StatusVistoria.finalizadaAguardandoEnvio || status == StatusVistoria.enviada);
      final liberada = liberadas[vid];
      final acao = oQueLimpar(
        confirmada: confirmada,
        vistoriaFechada: fechada,
        comAjuste: comAjuste.contains(vid),
        liberadaNoServidor: liberada != null,
        servidorConfirmaAFoto: liberada != null && liberada.confirma(id),
        vistoriaTodaNaNuvem: liberada != null && (todaNaNuvem[vid] ??= await _todaNaNuvem(vid)),
        diasDesdeLiberacao: liberada?.diasDesdeLiberacao,
        diasMinimos: liberada?.diasMinimos ?? diasLimpezaPadrao,
        manual: manual,
      );
      if (acao == Limpar.nada) {
        podeSair[vid] = false;
        if (liberada != null &&
            !manual &&
            fechada &&
            !comAjuste.contains(vid) &&
            liberada.confirma(id) &&
            (todaNaNuvem[vid] ?? false) &&
            (liberada.diasDesdeLiberacao ?? -1) < liberada.diasMinimos) {
          aguardando.add(vid);
        }
        continue;
      }
      podeSair.putIfAbsent(vid, () => true);
    }
    // Só saem vistorias em que TODAS as fotos passaram nas regras.
    var arquivos = 0, bytes = 0, nVistorias = 0;
    for (final e in podeSair.entries) {
      if (!e.value) continue;
      final vid = e.key;
      // Liberada, mas ainda no backup de 24 h: espera (o "Liberar espaço" do Perfil dispensa).
      if (!manual && !await _backupVencido(vid)) continue;
      // Backup antes de tirar do celular (18/12/2026): sem o backup gravado, a vistoria fica.
      if (!await guardarBackup(vid)) continue;
      for (final f in fotos.where((f) => f['vistoria_id'] == vid)) {
        final caminho = f['caminho'] as String;
        bytes += await _apagar(caminho, (n) => arquivos += n);
        if (f['midia'] != 'video') bytes += await _apagar(nomeMiniatura(caminho), (n) => arquivos += n);
      }
      await _apagarDados(vid);
      await _apagarPasta(vid);
      nVistorias++;
    }
    aguardando.removeAll(podeSair.entries.where((e) => e.value).map((e) => e.key));
    return ResultadoLimpeza(
        arquivos: arquivos,
        bytes: bytes,
        vistorias: nVistorias,
        naoConfirmadas: naoConfirmadas,
        aguardandoDias: aguardando.length);
  }

  /// Última confirmação do servidor (fotos e textos). Nulo = não dá para saber.
  Future<DateTime?> confirmadaEm(String vistoriaId) async {
    final l = await banco.db.rawQuery(
        "SELECT MAX(enviada_em) AS u FROM foto WHERE vistoria_id = ? "
        "UNION ALL SELECT MAX(atualizado_em) FROM fila_envio WHERE vistoria_id = ? AND estado = 'confirmado'",
        [vistoriaId, vistoriaId]);
    final d = [for (final r in l) ?DateTime.tryParse('${r['u'] ?? ''}')];
    return d.isEmpty ? null : d.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  Future<bool> _backupVencido(String vistoriaId) async {
    if (backup == Duration.zero) return true;
    final c = await confirmadaEm(vistoriaId);
    return c != null && DateTime.now().difference(c) >= backup;
  }

  /// Fim do backup de 24 h (Tiago, 22/12/2026): apaga as FOTOS da vistoria 100% enviada, conferindo de novo cada uma no
  /// servidor. Os textos (pequenos) ficam escondidos até a liberação, para um pedido de ajuste. Faltou foto lá: reenvia.
  Future<void> _encerrarBackups() async {
    final consultar = fotosNoServidor;
    if (consultar == null) return;
    final db = banco.db;
    final fechadas = await db.rawQuery("SELECT v.id FROM vistoria v WHERE v.fim IS NOT NULL AND v.status IN (?, ?) "
        "AND v.id NOT IN (SELECT vistoria_id FROM vistoria_remota) "
        "AND v.id NOT IN (SELECT vistoria_id FROM refazer WHERE estado IN ('pendente', 'aberto'))",
        [StatusVistoria.finalizadaAguardandoEnvio.name, StatusVistoria.enviada.name]);
    for (final l in fechadas) {
      final vid = l['id'] as String;
      try {
        final pasta = Directory(p.join(pastaVistorias.path, vid));
        if (!await pasta.exists() || !await _backupVencido(vid) || !await _todaNaNuvem(vid)) continue;
        final fotos = await db.rawQuery('SELECT id, caminho, midia FROM foto WHERE vistoria_id = ? '
            'AND id NOT IN (SELECT foto_id FROM foto_remota)', [vid]);
        if (fotos.isEmpty) continue;
        final la = await consultar(vid);
        final acao = acaoDoBackup(
            confirmadaEm: await confirmadaEm(vid),
            agora: DateTime.now(),
            fotosNoCelular: {for (final f in fotos) f['id'] as String},
            noServidor: la,
            tempo: backup);
        if (acao == AcaoBackup.reenviar && !BackupFotos.semArquivos(vid)) {
          RelatorioErros.instancia.registrar(
              StateError('Backup: faltam fotos da vistoria $vid no servidor; reenviando'), StackTrace.current, origem: 'limpeza');
          await reenviar?.call(vid, la);
        }
        if (acao != AcaoBackup.apagar) continue;
        BackupFotos.marcar(vid); // antes de apagar: se o app fechar no meio, ninguém acha que a foto se perdeu
        for (final f in fotos) {
          final caminho = f['caminho'] as String;
          await _apagar(caminho, (_) {});
          if (f['midia'] != 'video') await _apagar(nomeMiniatura(caminho), (_) {});
        }
        await _apagarPasta(vid);
      } catch (e, pilha) {
        if (!erroDeRede(e)) RelatorioErros.instancia.registrar(e, pilha, origem: 'limpeza');
      }
    }
  }

  /// Controle do escritório (Tiago, 27/11/2026): tira a vistoria do celular (fotos, miniaturas e dados) — só depois de
  /// tudo confirmado no servidor, igual à limpeza; o vistoriador não edita mais. true = apagou.
  Future<bool> removerVistoria(String vistoriaId) async {
    if (!await _todaNaNuvem(vistoriaId)) return false;
    if (!await guardarBackup(vistoriaId)) return false;
    final fotos = await banco.db.query('foto', columns: ['caminho', 'midia'], where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
    for (final f in fotos) {
      final caminho = f['caminho'] as String;
      await _apagar(caminho, (_) {});
      if (f['midia'] != 'video') await _apagar(nomeMiniatura(caminho), (_) {});
    }
    await _apagarDados(vistoriaId);
    await _apagarPasta(vistoriaId);
    unawaited(medirEspaco());
    return true;
  }

  /// Pasta dos backups (fora da pasta das vistorias, que a limpeza esvazia). Cada backup é um JSON pequeno com os
  /// dados da vistoria e o recibo das fotos; as fotos ficam no servidor.
  Directory get pastaBackup => Directory(p.join(pastaVistorias.parent.path, 'backup_vistorias'));

  /// Dias que o backup fica no celular.
  static const diasBackup = 60;

  /// Grava o backup dos dados da vistoria antes de ela sair do celular. true = gravado (ou já existia).
  Future<bool> guardarBackup(String vistoriaId) async {
    try {
      final pasta = pastaBackup;
      await pasta.create(recursive: true);
      final arquivo = File(p.join(pasta.path, '$vistoriaId.json'));
      if (await arquivo.exists() && await arquivo.length() > 0) return true;
      final snap = await exportarVistoria(banco, vistoriaId);
      final recibos = await banco.db.query('foto', columns: ['id', 'sha256', 'enviada_em'], where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
      final temp = File('${arquivo.path}.tmp');
      await temp.writeAsString(jsonEncode({
        'salvo_em': DateTime.now().toUtc().toIso8601String(),
        'vistoria_id': vistoriaId,
        'snapshot': snap,
        'fotos': recibos,
      }), flush: true);
      await temp.rename(arquivo.path);
      unawaited(_limparBackupsAntigos());
      return true;
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'limpeza');
      return false;
    }
  }

  Future<void> _limparBackupsAntigos() async {
    try {
      final limite = DateTime.now().subtract(const Duration(days: diasBackup));
      await for (final e in pastaBackup.list(followLinks: false)) {
        if (e is File && e.path.endsWith('.json') && (await e.lastModified()).isBefore(limite)) await e.delete();
      }
    } on FileSystemException {
      // Fica para a próxima.
    }
  }

  /// Dados da vistoria no banco local (ela some da lista do celular; continua
  /// no painel e pode ser baixada de novo). Só chamado quando tudo está confirmado.
  Future<void> _apagarDados(String vistoriaId) async {
    final db = banco.db;
    await db.transaction((t) async {
      for (final tabela in ['foto', 'medidor', 'refazer', 'revisao_remota', 'fila_envio', 'foto_remota', 'vistoria_remota']) {
        await t.delete(tabela, where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
      }
      await t.delete('item', where: 'ambiente_id IN (SELECT id FROM ambiente WHERE vistoria_id = ?)', whereArgs: [vistoriaId]);
      await t.delete('ambiente', where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
      await t.delete('vistoria', where: 'id = ?', whereArgs: [vistoriaId]);
    });
  }

  /// Pasta da vistoria (só dentro da pasta das vistorias), se ficou vazia.
  Future<void> _apagarPasta(String vistoriaId) async {
    final pasta = Directory(p.join(pastaVistorias.path, vistoriaId));
    if (!dentroDaPasta(pastaVistorias.path, pasta.path)) return;
    try {
      if (await pasta.exists() && await pasta.list(recursive: true).where((e) => e is File).isEmpty) {
        await pasta.delete(recursive: true);
      }
    } on FileSystemException {
      // Fica a pasta vazia; não é perda.
    }
  }

  /// Apaga um arquivo da pasta das vistorias. Devolve os bytes liberados.
  Future<int> _apagar(String caminho, void Function(int) contar) async {
    if (!dentroDaPasta(pastaVistorias.path, caminho)) return 0;
    final f = File(caminho);
    try {
      if (!await f.exists()) return 0;
      final n = await f.length();
      await f.delete();
      contar(1);
      return n;
    } on FileSystemException {
      return 0;
    }
  }

  /// Soma o tamanho das fotos, miniaturas e vídeos guardados no celular.
  Future<int> medirEspaco() async {
    var total = 0;
    try {
      if (await pastaVistorias.exists()) {
        await for (final e in pastaVistorias.list(recursive: true, followLinks: false)) {
          if (e is File) {
            try {
              total += await e.length();
            } on FileSystemException {
              // Arquivo sumiu no meio da contagem.
            }
          }
        }
      }
    } on FileSystemException {
      // Pasta inacessível: mostra o que deu para somar.
    }
    espaco.value = total;
    return total;
  }

  @visibleForTesting
  void parar() {
    _laco?.cancel();
    _atraso?.cancel();
    Sincronizacao.instancia.estado.removeListener(_aoMudarNuvem);
  }
}
