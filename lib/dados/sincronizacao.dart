import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;
import 'dart:ui' show DartPluginRegistrant;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import 'assinatura.dart';
import 'avisos_renova.dart';
import 'banco.dart';
import 'cofre_fotos.dart';
import 'equipe_vistoria.dart';
import 'fila_envio.dart';
import 'lote_gravacao.dart';
import 'medida_envio.dart';
import 'novidades_agenda.dart';
import 'preferencias.dart';
import 'preparo_video.dart';
import 'rastreio.dart';
import 'reenvio_painel.dart';
import 'relatorio_erros.dart';
import 'revisao_padrao.dart';
import 'retorno_camera.dart' show Aparelho;
import 'sessao.dart';
import 'snapshot_vistoria.dart';
import 'telemetria.dart';
import 'versao_ia.dart';
import '../dominio/modelos.dart' show StatusVistoria;

/// Envio para a nuvem: as fotos sobem sozinhas (com o app aberto e, no
/// Android, também com o app fechado), recomeçando de onde parou; e baixa a
/// vistoria feita em outro celular (montar a saída a partir da entrada).
///
/// Uso nas telas:
/// - `Sincronizacao.instancia.estado` / `estadoDa(vistoriaId)`: progresso;
/// - foto guardada pelo cofre entra na fila e começa a subir na hora (`fotoNova`);
///   `enfileirarTudo()` varre tudo (roda sozinho a cada minuto);
/// - `buscarEntradas` + `baixarVistoria` para trazer a entrada de outro vistoriador;
///   `buscarVistorias` (tipos à escolha) para a saída que vira revistoria.

/// Preferência "enviar só no Wi-Fi" (padrão: Wi-Fi e 4G).
const chaveSoWifi = 'nuvem.so_wifi';

const _tarefaPeriodica = 'renova-nuvem-periodica';
const _tarefaAgora = 'renova-nuvem-agora';
const _tarefaContinuar = 'renova-nuvem-continuar';
const _tarefaUrgente = 'renova-nuvem-urgente';
const _nomeTarefa = 'enviarFila';
const _tarefaAgenda = 'renova-agenda-periodica';
const _nomeAgenda = 'conferirAgenda';

/// Situação do envio (de uma vistoria ou do celular inteiro).
@immutable
class EstadoNuvem {
  /// Há login salvo (sem login nada sobe).
  final bool logado;

  /// Já entrou alguma coisa na fila (vistoria começada).
  final bool registrada;

  /// Fotos e vídeos: quantos existem e quantos o servidor já confirmou.
  final int total;
  final int confirmadas;

  /// Itens ainda não confirmados (fotos, miniaturas e dados).
  final int pendentes;
  final int enviando;
  final int erros;

  /// O servidor confirmou a VISTORIA (retrato: textos, ambientes, itens), e não
  /// só as fotos. Falso = a vistoria ainda não está no servidor, mesmo que todas
  /// as fotos estejam (21/12/2026). Nenhuma tela pode dizer "na nuvem" sem isto.
  final bool dadosConfirmados;

  /// Falta enviar e a última tentativa não achou internet (22/12/2026, faixa de envio).
  final bool semRede;

  /// Faltam fotos e o app está em "só no Wi-Fi", sem nada subindo agora.
  final bool esperandoWifi;

  /// Frase pronta para mostrar ("Enviando… 38 de 40", "Tudo na nuvem"…).
  final String mensagem;

  /// Motivos dos erros (sem repetição).
  final List<String> motivos;

  const EstadoNuvem({
    this.logado = false,
    this.registrada = false,
    this.total = 0,
    this.confirmadas = 0,
    this.pendentes = 0,
    this.enviando = 0,
    this.erros = 0,
    this.dadosConfirmados = false,
    this.semRede = false,
    this.esperandoWifi = false,
    this.mensagem = '',
    this.motivos = const [],
  });

  static const vazio = EstadoNuvem();

  /// Tudo confirmado no servidor: as fotos E a vistoria (21/12/2026).
  bool get completo => registrada && pendentes == 0 && dadosConfirmados;

  /// Só as fotos estão no servidor; a vistoria, não. É o caso que fazia a
  /// vistoria sumir em silêncio: o cartão precisa mostrar isto.
  bool get soFotosNaNuvem => registrada && !dadosConfirmados && total > 0 && confirmadas == total;

  /// 0 a 1 (fotos confirmadas).
  double get fracao => total == 0 ? (completo ? 1 : 0) : confirmadas / total;

  @override
  bool operator ==(Object other) =>
      other is EstadoNuvem &&
      other.logado == logado &&
      other.registrada == registrada &&
      other.total == total &&
      other.confirmadas == confirmadas &&
      other.pendentes == pendentes &&
      other.enviando == enviando &&
      other.erros == erros &&
      other.dadosConfirmados == dadosConfirmados &&
      other.semRede == semRede &&
      other.esperandoWifi == esperandoWifi &&
      other.mensagem == mensagem &&
      listEquals(other.motivos, motivos);

  @override
  int get hashCode => Object.hash(logado, registrada, total, confirmadas, pendentes, enviando, erros, dadosConfirmados,
      semRede, esperandoWifi, mensagem, Object.hashAll(motivos));

  @override
  String toString() =>
      'EstadoNuvem($confirmadas/$total, pendentes $pendentes, erros $erros, dados ${dadosConfirmados ? 'ok' : 'faltando'}, "$mensagem")';
}

/// Puro (testável): resume a fila por vistoria. [contagens] = linhas
/// (vistoria_id, tipo, estado, n); [erros] = linhas (vistoria_id, estado, erro).
/// A chave '' traz o resumo do celular inteiro.
Map<String, EstadoNuvem> resumirFila(
  List<Map<String, Object?>> contagens,
  List<Map<String, Object?>> erros, {
  required bool logado,
  bool soWifi = false,
  bool semRede = false,
  String? progresso,
}) {
  final grupos = <String, List<Map<String, Object?>>>{};
  for (final c in contagens) {
    grupos.putIfAbsent(c['vistoria_id'] as String, () => []).add(c);
    grupos.putIfAbsent('', () => []).add(c);
  }
  final motivosPor = <String, List<String>>{};
  final avisosPor = <String, List<String>>{};
  for (final e in erros) {
    final msg = e['erro'] as String?;
    if (msg == null || msg.isEmpty) continue;
    final destino = e['estado'] == EstadoFila.erro ? motivosPor : avisosPor;
    for (final k in [e['vistoria_id'] as String, '']) {
      final l = destino.putIfAbsent(k, () => []);
      if (!l.contains(msg)) l.add(msg);
    }
  }
  EstadoNuvem montar(String chave, List<Map<String, Object?>> linhas) {
    var total = 0, confirmadas = 0, pendentes = 0, enviando = 0, nErros = 0, pendFotos = 0;
    // A vistoria (retrato) só conta como no servidor quando existe um item
    // 'dados' CONFIRMADO; sem item nenhum ela nunca subiu (21/12/2026).
    var temDados = false, dadosFaltando = 0;
    for (final l in linhas) {
      final n = (l['n'] as num).toInt();
      final estado = l['estado'];
      final foto = l['tipo'] == TipoFila.foto;
      final dados = l['tipo'] == TipoFila.dados;
      if (foto) total += n;
      if (dados) {
        temDados = true;
        if (estado != EstadoFila.confirmado) dadosFaltando += n;
      }
      if (estado == EstadoFila.confirmado) {
        if (foto) confirmadas += n;
      } else {
        pendentes += n;
        if (!dados) pendFotos += n;
      }
      if (estado == EstadoFila.enviando) enviando += n;
      if (estado == EstadoFila.erro) nErros += n;
    }
    final dadosConfirmados = temDados && dadosFaltando == 0;
    final motivos = motivosPor[chave] ?? const <String>[];
    final avisos = avisosPor[chave] ?? const <String>[];
    final String mensagem;
    if (!logado) {
      mensagem = 'Entre para enviar';
    } else if (pendentes == 0 && dadosConfirmados) {
      mensagem = total > 0 ? 'Tudo na nuvem' : 'Dados na nuvem';
    } else if (pendentes == 0 && !dadosConfirmados) {
      // Fotos no servidor e a vistoria não: o pior caso, e o que ficava escondido.
      mensagem = total > 0
          ? 'Fotos enviadas, mas a VISTORIA ainda não subiu. Toque em Sincronizar e avise o escritório.'
          : 'A vistoria ainda não subiu. Toque em Sincronizar e avise o escritório.';
    } else if (enviando > 0) {
      mensagem = progresso ?? 'Enviando… $confirmadas de $total';
    } else if (nErros > 0 && motivos.isNotEmpty) {
      mensagem = motivos.first;
    } else if (soWifi && pendFotos > 0) {
      mensagem = 'Aguardando Wi-Fi para enviar as fotos';
    } else if (avisos.isNotEmpty) {
      mensagem = avisos.first;
    } else {
      mensagem = 'Na fila: $confirmadas de $total';
    }
    return EstadoNuvem(
      logado: logado,
      registrada: true,
      total: total,
      confirmadas: confirmadas,
      pendentes: pendentes,
      enviando: enviando,
      erros: nErros,
      dadosConfirmados: dadosConfirmados,
      semRede: semRede && pendentes > 0,
      esperandoWifi: soWifi && pendFotos > 0 && enviando == 0,
      mensagem: mensagem,
      motivos: List.unmodifiable(motivos),
    );
  }

  return {for (final g in grupos.entries) g.key: montar(g.key, g.value)};
}

/// Entrada (ou constatação) guardada no servidor, para montar a saída; ou a
/// saída, para montar a revistoria.
@immutable
class EntradaRemota {
  final String id;
  final String tipo; // entrada | constatacao | saida ('' = não veio)
  final String endereco;
  final DateTime? data;
  final String vistoriador;
  final int ambientes;

  const EntradaRemota({
    required this.id,
    this.tipo = '',
    required this.endereco,
    this.data,
    this.vistoriador = '',
    this.ambientes = 0,
  });

  factory EntradaRemota.deJson(Map<String, Object?> j) => EntradaRemota(
        id: j['id'] as String,
        tipo: (j['tipo'] as String?) ?? '',
        endereco: (j['endereco'] as String?) ?? '',
        data: j['data'] == null ? null : DateTime.tryParse(j['data'] as String)?.toLocal(),
        vistoriador: (j['vistoriador'] as String?) ?? '',
        ambientes: (j['ambientes'] as num?)?.toInt() ?? 0,
      );
}

/// Puro (testável): token de acesso da sessão salva pelo Supabase no aparelho,
/// se ainda vale por pelo menos 1 minuto. A tarefa de segundo plano nunca
/// renova o login (renovar em dois lugares ao mesmo tempo derrubaria a sessão
/// do app); quem renova é o app aberto, inclusive ao ir para o fundo.
String? tokenDaSessaoSalva(String? json, DateTime agora) {
  if (json == null || json.isEmpty) return null;
  try {
    final j = jsonDecode(json);
    if (j is! Map) return null;
    final token = j['access_token'];
    final expira = j['expires_at'];
    if (token is! String || token.isEmpty || expira is! num) return null;
    final fim = DateTime.fromMillisecondsSinceEpoch(expira.toInt() * 1000, isUtc: true);
    return fim.difference(agora.toUtc()) > const Duration(minutes: 1) ? token : null;
  } catch (_) {
    return null;
  }
}

/// Chave onde o supabase_flutter guarda a sessão (`sb-<projeto>-auth-token`).
String chaveSessaoSupabase(String url) => 'sb-${Uri.parse(url).host.split('.').first}-auth-token';

/// Token lido direto do aparelho (para a tarefa de segundo plano).
Future<String?> tokenSalvoNoAparelho() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return tokenDaSessaoSalva(prefs.getString(chaveSessaoSupabase(Sessao.url)), DateTime.now());
  } catch (_) {
    return null;
  }
}

/// Puro (testável): texto do aviso do envio em segundo plano.
String textoEnviando(int fotos) => fotos == 1 ? 'Enviando 1 foto…' : 'Enviando $fotos fotos…';

/// Põe na fila a foto/vídeo recém-guardado e a miniatura (no vídeo, o quadro que vira a "cara" dele no PDF).
/// Idempotente; a mesma coisa que a varredura faria, só que na hora.
Future<void> enfileirarFotoNova(FilaEnvio fila, FotoSalva foto, {DateTime? agora}) async {
  final t = agora ?? DateTime.now();
  final id = idFila(TipoFila.foto, foto.id);
  final atual = await fila.item(id);
  if (atual == null) {
    await fila.garantir(TipoFila.foto, foto.id, foto.vistoriaId, agora: t);
  } else if (atual.estado == EstadoFila.confirmado) {
    // Foto refeita com o mesmo id (ex.: editor): sobe de novo.
    await fila.reabrir(id, agora: t);
  }
  final mini = idFila(TipoFila.miniatura, foto.id);
  final m = await fila.item(mini);
  if (m == null) {
    await fila.garantir(TipoFila.miniatura, foto.id, foto.vistoriaId, agora: t);
  } else if (m.estado == EstadoFila.confirmado) {
    await fila.reabrir(mini, agora: t);
  }
}

const _canalAparelho = MethodChannel('br.com.renovavistoria/retorno_camera');

/// Rede atual sem limite de dados (Wi-Fi)? Nulo = não sabe (fora do Android,
/// segundo plano, aparelho sem a informação).
Future<bool?> redeSemLimite() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    final r = await _canalAparelho.invokeMethod<String>('rede');
    return switch (r) { 'semLimite' => true, 'movel' => false, _ => null };
  } catch (_) {
    return null;
  }
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');

/// Quem envia de fato: pega os itens vencidos da fila e manda um por vez.
/// Igual com o app aberto e na tarefa de segundo plano.
class MotorEnvio {
  final Banco banco;
  final FilaEnvio fila;
  final ServidorNuvem servidor;

  /// Avisado a cada passo (para atualizar o progresso na tela).
  VoidCallback? aoMudar;

  /// Texto do envio em andamento ("Enviando vídeo 12,0 de 80,0 MB").
  String? progresso;

  int _falhasRede = 0;
  DateTime? _pausaRedeAte;

  /// Versão (tabela vistoria_versao) de cada vistoria já conferida e em dia no servidor.
  final _versaoConferida = <String, int>{};

  /// Vistorias travadas pelo escritório já avisadas nesta abertura.
  final _travadasAvisadas = <String>{};

  /// Medição do envio (bytes, kbps, falhas). Em memória; quem usa decide quando guardar.
  final MedidaEnvio medida;

  /// Junta as mudanças seguidas dos dados de uma vistoria num envio só (espera
  /// [esperaJuntarDados]; finalizada/"Sincronizar" sobe já). Falso (padrão):
  /// sobe na hora, como a tarefa de segundo plano e os testes esperam.
  final bool juntarDados;

  /// Grava as linhas de `app_fotos` em lote (várias fotos, um pedido só).
  late final ColetorGravacao _coletor;

  MotorEnvio(
      {required this.banco,
      required this.fila,
      required this.servidor,
      this.aoMudar,
      MedidaEnvio? medida,
      this.juntarDados = false,
      Duration janelaLote = const Duration(milliseconds: 80)})
      : medida = medida ?? MedidaEnvio.instancia {
    _coletor = ColetorGravacao(
      gravarLote: (linhas) => servidor.gravar('app_fotos', linhas),
      gravarUma: (linha) => servidor.gravar('app_fotos', [linha]),
      janela: janelaLote,
    );
  }

  /// Quedas de rede seguidas (zera no primeiro envio que dá certo): o laço usa para baixar o paralelismo.
  int get falhasSeguidasRede => _falhasRede;

  /// Quantos lotes de gravação de fotos já saíram (para os testes).
  @visibleForTesting
  int get debugLotesGravados => _coletor.lotes;

  /// Pedido de reenvio do painel: confere a vistoria de novo na próxima varredura.
  void esquecerConferencia(String vistoriaId) => _versaoConferida.remove(vistoriaId);

  /// Vistorias cuja presença no servidor já foi reconferida nesta sessão do app.
  final _reconferidas = <String>{};

  @visibleForTesting
  void debugEsquecerReconferencia() => _reconferidas.clear();

  /// Reconfere no servidor as vistorias que a fila dá por ENVIADAS (21/12/2026).
  ///
  /// Versões antigas confirmavam o envio só pelo "200 OK", então pode haver
  /// vistoria marcada como enviada que nunca chegou (REVIST-2026-00461: 83 fotos
  /// no servidor, vistoria nenhuma). Uma vez por sessão, por vistoria: se o
  /// servidor não tem a vistoria, o item volta para a fila e sobe de novo.
  /// Melhor esforço: sem internet ou com erro, não mexe em nada e tenta depois.
  Future<void> reconferirEnviadas() async {
    final confirmados = await banco.db.rawQuery(
        'SELECT f.ref_id FROM fila_envio f JOIN vistoria v ON v.id = f.ref_id '
        'WHERE f.tipo = ? AND f.estado = ? AND v.id NOT IN (SELECT vistoria_id FROM vistoria_remota)',
        [TipoFila.dados, EstadoFila.confirmado]);
    for (final l in confirmados) {
      final id = l['ref_id'] as String;
      if (!_reconferidas.add(id)) continue;
      try {
        final c = await servidor.conferirVistoria(id);
        if (c != null && c.id == id) continue; // está lá: nada a fazer
        RelatorioErros.instancia.registrar(
            StateError('Vistoria $id estava marcada como enviada e NÃO está no servidor: voltou para a fila'),
            StackTrace.current,
            origem: 'nuvem');
        _versaoConferida.remove(id);
        await fila.reabrir(idFila(TipoFila.dados, id), agora: DateTime.now());
      } catch (_) {
        // Sem internet / servidor ocupado: tenta na próxima sessão.
        _reconferidas.remove(id);
        return;
      }
    }
  }

  /// Fotos confirmadas por vistoria desde a última conferência no servidor.
  final _desdeConferencia = <String, int>{};

  /// Vistorias finalizadas já conferidas por inteiro, e fotos que já voltaram para a fila uma vez (não repete).
  final _fechadasConferidas = <String>{};
  final _voltaramParaFila = <String>{};

  /// Pergunta ao servidor quais fotos ele tem, a cada [conferirACada] enviadas e quando a vistoria finalizada não tem
  /// mais nada para subir. Foto dada por enviada aqui e que ele não tem volta para a fila, se o arquivo ainda está no
  /// celular. Lista vazia é sinal de acesso vencido, não de foto perdida: não mexe em nada. Devolve quantas voltaram.
  Future<int> conferirNoServidor() async {
    var voltaram = 0;
    try {
      final finalizadas = await banco.db.rawQuery(
          'SELECT v.id FROM vistoria v WHERE v.status IN (?, ?) '
          'AND v.id NOT IN (SELECT vistoria_id FROM vistoria_remota) '
          'AND EXISTS (SELECT 1 FROM foto f WHERE f.vistoria_id = v.id) '
          'AND NOT EXISTS (SELECT 1 FROM foto f WHERE f.vistoria_id = v.id AND f.enviada_em IS NULL)',
          [StatusVistoria.finalizadaAguardandoEnvio.name, StatusVistoria.enviada.name]);
      final fechadas = {for (final l in finalizadas) l['id'] as String}..removeAll(_fechadasConferidas);
      final alvos = {
        for (final e in _desdeConferencia.entries)
          if (e.value >= conferirACada) e.key,
        // Só a que enviou alguma coisa nesta sessão: as antigas já foram conferidas quando fecharam.
        ...fechadas.where(_desdeConferencia.containsKey),
      };
      for (final vid in alvos) {
        final aqui = await banco.db.rawQuery(
            'SELECT id, caminho FROM foto WHERE vistoria_id = ? AND enviada_em IS NOT NULL '
            'AND id NOT IN (SELECT foto_id FROM foto_remota)',
            [vid]);
        if (aqui.isEmpty) continue;
        final la = await servidor.fotosConfirmadas(vid);
        _desdeConferencia[vid] = 0;
        if (la.isEmpty) {
          _desdeConferencia.remove(vid); // não pergunta de novo a cada rodada; volta a contar no próximo envio
          continue;
        }
        var faltou = 0;
        for (final f in aqui) {
          final id = f['id'] as String;
          if (la.contains(id) || !_voltaramParaFila.add(id)) continue;
          final arquivo = File(f['caminho'] as String);
          if (!await arquivo.exists() || await arquivo.length() == 0) continue;
          faltou++;
          await banco.db.update('foto', {'enviada_em': null}, where: 'id = ?', whereArgs: [id]);
          await fila.garantir(TipoFila.foto, id, vid);
          await fila.reabrir(idFila(TipoFila.foto, id));
        }
        voltaram += faltou;
        if (fechadas.contains(vid) && faltou == 0) _fechadasConferidas.add(vid);
        aoConferir?.call(vid, aqui.length, faltou);
      }
    } catch (_) {
      // Sem internet ou servidor ocupado: a próxima rodada confere.
    }
    return voltaram;
  }

  static const conferirACada = 30;

  /// Resultado de cada conferência (telemetria).
  void Function(String vistoriaId, int conferidas, int faltavam)? aoConferir;

  /// Quanto falta da pausa de rede (nulo = sem pausa). Para os testes.
  @visibleForTesting
  Duration? get debugPausaRede => _pausaRedeAte?.difference(DateTime.now());

  /// Sem internet há pouco: espera antes de tentar de novo (não gasta bateria).
  bool get emPausaDeRede => _pausaRedeAte != null && DateTime.now().isBefore(_pausaRedeAte!);

  /// Põe na fila toda foto/vídeo ainda sem confirmação e o snapshot de cada
  /// vistoria que mudou desde o último envio. Pode chamar sempre (idempotente).
  /// [imediato]: os dados que mudaram sobem já, sem a espera de juntar mudanças.
  Future<void> enfileirarTudo({bool? imediato}) async {
    final db = banco.db;
    final agora = DateTime.now();
    // Vistoria em equipe: fotos na subpasta do membro (caminhoNoServidor).
    await EquipeVistoria.carregarPastas(db);
    await enfileirarDados(imediato: imediato);
    final fotos = await db.rawQuery('''
      SELECT f.id, f.vistoria_id, f.midia, q.estado AS estado_fila FROM foto f
      LEFT JOIN fila_envio q ON q.id = 'foto:' || f.id
      WHERE f.enviada_em IS NULL AND f.id NOT IN (SELECT foto_id FROM foto_remota)''');
    for (final f in fotos) {
      final id = f['id'] as String;
      final vid = f['vistoria_id'] as String;
      final estado = f['estado_fila'] as String?;
      if (estado == null) {
        await fila.garantir(TipoFila.foto, id, vid, agora: agora);
        await fila.garantir(TipoFila.miniatura, id, vid, agora: agora); // vídeo: o quadro (poster)
      } else if (estado == EstadoFila.confirmado) {
        // O celular diz que não subiu (foto refeita com o mesmo id): manda de novo.
        await fila.reabrir(idFila(TipoFila.foto, id), agora: agora);
      }
    }
  }

  /// Só os dados (retrato) das vistorias: põe na fila o que mudou. Barato (só
  /// exporta e confere o que teve a versão alterada), por isso roda a cada
  /// rodada. Dados que mudaram esperam [esperaJuntarDados] (juntar mudanças
  /// seguidas) quando [juntarDados]; vistoria finalizada/concluída e
  /// [imediato] sobem já.
  Future<void> enfileirarDados({bool? imediato}) async {
    final db = banco.db;
    final agora = DateTime.now();
    final seco = imediato ?? !juntarDados;
    // Cópia baixada de outro celular (vistoria_remota) não sobe de novo — MENOS quando
    // tem foto tirada AQUI (fora de foto_remota): aí ela está sendo trabalhada neste
    // celular e precisa subir, senão as fotos sobem e a vistoria nunca (21/12/2026).
    final vistorias = await db.rawQuery('SELECT v.id, v.status, COALESCE(x.versao, 0) AS versao FROM vistoria v '
        'LEFT JOIN vistoria_versao x ON x.vistoria_id = v.id WHERE v.inicio IS NOT NULL '
        'AND (v.id NOT IN (SELECT vistoria_id FROM vistoria_remota) '
        '     OR EXISTS (SELECT 1 FROM foto f WHERE f.vistoria_id = v.id '
        '                AND f.id NOT IN (SELECT foto_id FROM foto_remota)))');
    for (final v in vistorias) {
      final id = v['id'] as String;
      final versao = v['versao'] as int;
      // Nada mudou desde a última conferência: não exporta nem calcula o hash de novo.
      if (_versaoConferida[id] == versao) {
        // "Sincronizar": o que está só esperando para juntar mudanças sobe já.
        if (imediato == true) await fila.adiantar(idFila(TipoFila.dados, id));
        continue;
      }
      final status = v['status'];
      final finalizada =
          status == StatusVistoria.finalizadaAguardandoEnvio.name || status == StatusVistoria.enviada.name;
      final atual = await fila.item(idFila(TipoFila.dados, id));
      // Montar o retrato e a impressão digital pesa numa vistoria grande e só serve para comparar com o que já
      // subiu: quem ainda está esperando na fila não precisa (o envio lê a versão atual na hora).
      final hash = atual?.estado == EstadoFila.confirmado ? hashSnapshot(await exportarVistoria(banco, id)) : null;
      if (atual == null) {
        await fila.garantir(TipoFila.dados, id, id, agora: agora);
        _versaoConferida[id] = versao;
      } else if (atual.estado == EstadoFila.confirmado && atual.hash != hash) {
        await fila.reabrir(atual.id, agora: agora, espera: esperaDosDados(finalizada: finalizada, imediato: seco));
        _versaoConferida[id] = versao;
      } else if (atual.estado == EstadoFila.confirmado) {
        // Enviada e igual ao que está no servidor: só volta a conferir quando mudar.
        _versaoConferida[id] = versao;
      } else if (atual.estado != EstadoFila.enviando) {
        // Já está esperando para subir (o envio lê a versão atual na hora). Finalizada: sobe já.
        _versaoConferida[id] = versao;
        if (finalizada || seco) await fila.adiantar(atual.id);
      }
      // "enviando": o retrato em voo pode ser da versão anterior; confere de novo na próxima.
    }
  }

  /// Há quanto tempo a vistoria concluída mais antiga espera por fotos ainda não confirmadas (nulo = nenhuma).
  /// Serve para o "só Wi-Fi" não segurar fotos de vistoria já concluída por horas (18/12/2026).
  Future<Duration?> concluidaParadaHa() async {
    final l = await banco.db.rawQuery(
        "SELECT MIN(v.fim) AS fim FROM vistoria v WHERE v.status IN (?, ?) AND v.fim IS NOT NULL AND EXISTS ("
        "SELECT 1 FROM fila_envio f WHERE f.vistoria_id = v.id AND f.tipo <> ? AND f.estado <> ?)",
        [StatusVistoria.finalizadaAguardandoEnvio.name, StatusVistoria.enviada.name, TipoFila.dados, EstadoFila.confirmado]);
    final fim = l.isEmpty ? null : l.first['fim'] as String?;
    final quando = fim == null ? null : DateTime.tryParse(fim);
    return quando == null ? null : DateTime.now().toUtc().difference(quando.toUtc());
  }

  /// Processa a fila por até [limite]. [incluirArquivos] falso = só os dados
  /// (modo "só Wi-Fi" sem Wi-Fi garantido). Devolve falso se parou por falta de login.
  ///
  /// Os dados (retrato da vistoria) sobem um por vez e em ordem, antes das
  /// fotos; fotos, vídeos e miniaturas sobem [paralelos] ao mesmo tempo (ver
  /// [enviosSimultaneos]). Cada item é reservado na fila antes de enviar
  /// (nunca dois envios do mesmo item) e uma falha de rede pausa todos.
  Future<bool> processar({
    Duration limite = const Duration(minutes: 2),
    bool incluirArquivos = true,
    int paralelos = 3,
  }) async {
    final fim = DateTime.now().add(limite);
    _semLogin = false;
    bool podeSeguir() => !_semLogin && !emPausaDeRede && DateTime.now().isBefore(fim);
    medida.abrirRodada();
    try {
      // Antes de tudo: vistoria dada por enviada que não está no servidor volta para a fila.
      try {
        await reconferirEnviadas();
      } catch (_) {}
      while (podeSeguir()) {
        // Vistoria alterada enquanto as fotos subiam entra na fila (e sobe depois da espera de juntar).
        try {
          await enfileirarDados();
        } catch (_) {}
        final fezDados = await _lote(const {TipoFila.dados}, 1, podeSeguir);
        // A cada leva de arquivos volta aos dados (vistoria alterada sobe logo).
        final fezArquivos = incluirArquivos && podeSeguir()
            ? await _lote(const {TipoFila.foto, TipoFila.miniatura}, max(1, paralelos), podeSeguir)
            : false;
        // No ritmo de 30 em 30 e com a vistoria finalizada: o servidor diz o que tem; a que faltar volta para a fila.
        final voltaram = await conferirNoServidor();
        if (!fezDados && !fezArquivos && voltaram == 0) break;
      }
    } finally {
      medida.fecharRodada();
    }
    return !_semLogin;
  }

  /// Faltou login no meio da rodada: todos param.
  bool _semLogin = false;

  /// Quando começou a pausa de rede em curso (uma queda conta uma vez só,
  /// mesmo com vários envios caindo juntos).
  DateTime? _pausaRedeDesde;

  /// Qual envio está escrevendo em [progresso] (vídeo grande).
  String? _progressoDe;

  /// Uma leva de até [teto] itens dos [tipos], com [trabalhadores] envios ao
  /// mesmo tempo. Devolve se enviou (ou tentou) algum.
  Future<bool> _lote(Set<String> tipos, int trabalhadores, bool Function() podeSeguir, {int teto = 40}) async {
    final aFazer = <ItemFila>[];
    final vistos = <String>{}; // cada item no máximo uma vez por leva
    var acabou = false;
    var iniciados = 0;
    var algum = false;
    Future<void>? buscando;

    Future<ItemFila?> proximo() async {
      while (true) {
        if (!podeSeguir() || iniciados >= teto) return null;
        if (aFazer.isNotEmpty) return aFazer.removeAt(0);
        if (acabou) return null;
        // Um busca na fila por vez; os outros esperam a mesma busca.
        final b = buscando ??= () async {
          final l = await fila.devidos(DateTime.now(), tipos: tipos, limite: 20);
          final novos = [for (final i in l) if (vistos.add(i.id)) i];
          aFazer.addAll(novos);
          if (novos.isEmpty) acabou = true;
        }();
        try {
          await b;
        } finally {
          if (identical(buscando, b)) buscando = null;
        }
      }
    }

    Future<void> trabalhador() async {
      for (var it = await proximo(); it != null; it = await proximo()) {
        if (!await fila.reservar(it.id, DateTime.now())) continue; // outro processo pegou
        iniciados++;
        algum = true;
        await _tentar(it);
      }
    }

    await Future.wait([for (var i = 0; i < trabalhadores; i++) trabalhador()]);
    return algum;
  }

  /// Envia um item já reservado e trata a falha (nunca lança).
  Future<void> _tentar(ItemFila it) async {
    final inicio = DateTime.now();
    aoMudar?.call();
    try {
      await _processar(it);
      // Só limpa a pausa se ela é de antes deste envio começar (senão é uma
      // queda que outro envio acabou de ver).
      final desde = _pausaRedeDesde;
      if (desde == null || desde.isBefore(inicio)) {
        _falhasRede = 0;
        _pausaRedeAte = null;
        _pausaRedeDesde = null;
      }
    } on ErroEnvio catch (e) {
      await fila.falhar(it.id, DateTime.now(), e.mensagem, permanente: e.permanente, contar: !e.semLogin);
      if (e.semLogin) {
        _semLogin = true;
      } else {
        medida.registrarFalha(e.mensagem);
      }
    } catch (e, pilha) {
      if (erroDeRede(e)) {
        final desde = _pausaRedeDesde;
        if (desde == null || desde.isBefore(inicio)) {
          _falhasRede++;
          _pausaRedeDesde = DateTime.now();
          _pausaRedeAte = _pausaRedeDesde!.add(esperaRede(_falhasRede));
        }
        await fila.falhar(it.id, DateTime.now(), 'Sem internet agora; tenta de novo sozinho.', contar: false);
        medida.registrarFalha('Sem internet agora', rede: true);
      } else {
        medida.registrarFalha('Erro inesperado ao enviar');
        RelatorioErros.instancia.registrar(e, pilha, origem: 'nuvem');
        await fila.falhar(it.id, DateTime.now(), 'Erro inesperado ao enviar; tentando de novo.');
      }
    } finally {
      if (_progressoDe == it.id) {
        progresso = null;
        _progressoDe = null;
      }
    }
    aoMudar?.call();
  }

  Future<void> _processar(ItemFila it) => switch (it.tipo) {
        TipoFila.dados => _enviarDados(it),
        TipoFila.foto => _enviarFoto(it),
        TipoFila.miniatura => _enviarMiniatura(it),
        _ => fila.remover(it.id),
      };

  Future<void> _enviarDados(ItemFila it) async {
    final existe = await banco.db.query('vistoria', columns: ['id'], where: 'id = ?', whereArgs: [it.refId]);
    if (existe.isEmpty) {
      // A vistoria não está mais neste celular: não dá para enviar. Nunca em silêncio
      // (21/12/2026): avisa o painel, porque pode haver foto dela já no servidor.
      RelatorioErros.instancia.registrar(
          StateError('Dados da vistoria ${it.refId} saíram da fila: a vistoria não está mais neste celular'),
          StackTrace.current,
          origem: 'nuvem');
      return fila.remover(it.id);
    }
    final snap = await exportarVistoria(banco, it.refId);
    final hash = hashSnapshot(snap);
    // Vistoria em equipe: sobe a PARTE deste membro; o servidor junta as partes.
    if (await EquipeVistoria.enviarParteSeEquipe(banco, servidor, it.refId, snap, hash)) {
      unawaited(Assinatura.enviarPendentes());   // a parte subiu: a assinatura do vistoriador pode subir
      return fila.confirmar(it.id, DateTime.now(), hash: hash);
    }
    final v = snap['vistoria'] as Map<String, Object?>;
    // Revisão padrão: a vistoria concluída só sobe depois que a Nova revisou (ou o vistoriador liberou).
    if (v['status'] == StatusVistoria.finalizadaAguardandoEnvio.name && RevisaoPadrao.retida(it.refId)) {
      return fila.falhar(it.id, DateTime.now(), 'Aguardando a Revisão padrão da Nova.', contar: false);
    }
    final totalFotos = (snap['fotos'] as List).length;
    final enviadoEm = DateTime.now().toUtc();
    await servidor.gravar('app_vistorias', [
      {
        'id': it.refId,
        'tipo': v['tipo'] ?? 'entrada',
        'status': v['status'] ?? '',
        'endereco': v['endereco'] ?? '',
        'agenda_id': v['agenda_id'],
        'entrada_id': v['entrada_id'],
        'snapshot': snap,
        'snapshot_hash': hash,
        'total_fotos': totalFotos,
        'atualizado_em': enviadoEm.toIso8601String(),
      }
    ]);
    // CONFERE no servidor antes de dar a vistoria por enviada (21/12/2026, vistoria
    // REVIST-2026-00461: as 83 fotos subiram, a vistoria não, e o app mostrou "Na
    // nuvem 83/83"). O "200 OK" do gravar não é prova: só a linha lida de volta é.
    // Não bateu → a fila tenta de novo sozinha, para sempre, e o cartão mostra a pendência.
    final conferencia = await servidor.conferirVistoria(it.refId);
    if (!vistoriaConfere(conferencia, id: it.refId, hash: hash, totalFotos: totalFotos)) {
      if (servidorNaoGravou(conferencia, enviadoEm)) {
        if (_travadasAvisadas.add(it.refId)) {
          RelatorioErros.instancia.registrar(
              StateError('Vistoria ${it.refId} travada no servidor: o que o celular mudou depois não entrou'),
              StackTrace.current,
              origem: 'nuvem');
        }
        // Permanente: fica na fila com o aviso e só tenta de vez em quando (30 min) ou no "Tentar agora".
        throw const ErroEnvio(avisoVistoriaTravada, permanente: true);
      }
      final noServidor = conferencia == null
          ? 'sem a vistoria'
          : 'hash ${conferencia.snapshotHash}, ${conferencia.totalFotos} fotos';
      RelatorioErros.instancia.registrar(
          StateError('Vistoria ${it.refId} não confere no servidor depois de enviar '
              '(servidor: $noServidor; celular: hash $hash, $totalFotos fotos)'),
          StackTrace.current,
          origem: 'nuvem');
      throw const ErroEnvio('O servidor não confirmou a vistoria; enviando de novo.');
    }
    await fila.confirmar(it.id, DateTime.now(), hash: hash);
    unawaited(Assinatura.enviarPendentes());   // a vistoria subiu: a assinatura do vistoriador pode subir
  }

  Future<Map<String, Object?>?> _foto(String id) async {
    final l = await banco.db.query('foto', where: 'id = ?', whereArgs: [id]);
    return l.isEmpty ? null : l.first;
  }

  Future<void> _enviarFoto(ItemFila it) async {
    final f = await _foto(it.refId);
    if (f == null) return fila.remover(it.id); // apagada no celular
    final agora = DateTime.now();
    if (f['enviada_em'] != null) return fila.confirmar(it.id, agora);
    // A ORIGINAL primeiro (Tiago, 24/12/2026): a miniatura e a versão da IA são itens próprios da fila e só vão
    // depois que não há mais foto original esperando. Antes subiam junto e disputavam a internet e o processador.
    medida.registrarEnvio(await _enviarFotoPrincipal(it, f));
    final vid = f['vistoria_id'] as String;
    _desdeConferencia[vid] = (_desdeConferencia[vid] ?? 0) + 1;
  }

  /// Sobe a foto/vídeo, grava a linha dela no servidor (em lote) e confirma. Devolve os bytes enviados.
  Future<int> _enviarFotoPrincipal(ItemFila it, Map<String, Object?> f) async {
    final vid = f['vistoria_id'] as String;
    final video = f['midia'] == 'video';
    final destino = caminhoNoServidor(vid, it.refId, video: video);
    final tipoConteudo = video ? 'video/mp4' : 'image/jpeg';
    final original = File(f['caminho'] as String);
    if (!await original.exists()) {
      throw ErroEnvio(video ? 'O vídeo não está mais no celular.' : 'A foto não está mais no celular.', permanente: true);
    }
    // Vídeo grande sobe numa cópia mais leve (o original fica intacto no celular); foto e vídeo leve sobem como estão.
    var arquivo = video ? await PreparoVideo.paraEnvio(original) : original;
    // Foto vazia no celular (arquivo existe, 0 byte): nunca sobe um arquivo vazio como se fosse a foto. Sobe a miniatura no
    // lugar (melhor que perder) e avisa o painel; sem miniatura, pede para tirar de novo. Mesma regra do iPhone.
    if (!video && await arquivo.length() == 0) {
      final mini = File(nomeMiniatura(original.path));
      if (await mini.exists() && await mini.length() > 0) {
        arquivo = mini;
        RelatorioErros.instancia.registrar(
            StateError('Foto ${it.refId} vazia no celular: subiu a miniatura'), StackTrace.current, origem: 'nuvem');
      } else {
        throw const ErroEnvio('A foto ficou vazia no celular. Tire de novo.', permanente: true);
      }
    }
    final leve = arquivo.path != original.path;
    final tamanho = await arquivo.length();

    // Repetição depois de falha: talvez já tenha chegado inteira (só faltou confirmar).
    var jaNoServidor = false;
    if (it.tentativas > 0 && it.urlUpload == null) {
      jaNoServidor = await servidor.tamanhoNoServidor(destino) == tamanho;
    }
    // Confere o arquivo com o hash da captura (qualquer tamanho, lendo aos
    // pedaços) e calcula o MD5 que o servidor usa para conferir o que recebeu.
    // Roda num isolate: a tela não sente (vídeos de dezenas de MB).
    final (shaAtual, md5Arquivo) = await compute(hashesDoArquivo, arquivo.path);
    if (!leve && shaAtual != f['sha256']) {
      // Sobe mesmo assim (melhor que perder) e avisa o painel.
      RelatorioErros.instancia.registrar(
          StateError('Foto ${it.refId} diferente do hash gravado na captura'), StackTrace.current, origem: 'nuvem');
    }
    if (!jaNoServidor) {
      final simples = tamanho <= limiteEnvioSimples;
      if (simples) {
        await servidor.enviarSimples(destino, await arquivo.readAsBytes(), tipoConteudo);
      } else {
        final raf = await arquivo.open();
        try {
          await servidor.tus().enviar(
                bucket: ServidorNuvem.bucket,
                objeto: destino,
                tamanho: tamanho,
                tipoConteudo: tipoConteudo,
                urlSalva: it.urlUpload,
                ler: (inicio, fim) async {
                  await raf.setPosition(inicio);
                  return raf.read(fim - inicio);
                },
                aoAvancar: (url, offset) async {
                  await fila.salvarProgresso(it.id, url, offset, DateTime.now());
                  _progressoDe = it.id;
                  progresso = 'Enviando ${video ? 'vídeo' : 'foto'} ${_mb(offset)} de ${_mb(tamanho)} MB';
                  aoMudar?.call();
                },
              );
        } finally {
          await raf.close();
        }
      }
      // Só confirma quando o servidor diz que o arquivo inteiro está lá. No
      // envio simples de primeira, quem confere é o próprio servidor ao gravar
      // a linha (gatilho rv_app_fotos_conferir: arquivo ausente, tamanho ou
      // MD5 diferente → recusa e o app reenvia), então a pergunta extra só
      // fica para o vídeo/arquivo grande (TUS) e para as repetições.
      if (precisaConferirTamanho(simples: simples, tentativas: it.tentativas)) {
        final noServidor = await servidor.tamanhoNoServidor(destino);
        if (noServidor != tamanho) {
          await fila.salvarProgresso(it.id, null, 0, DateTime.now());
          throw const ErroEnvio('O servidor ainda não confirmou o arquivo; enviando de novo.');
        }
      }
    }
    final confirmadaEm = DateTime.now().toUtc().toIso8601String();
    final linha = {
        'id': it.refId,
        'vistoria_id': vid,
        'item_id': f['item_id'],
        'storage_path': destino,
        'sha256': leve ? shaAtual : f['sha256'],
        'bytes': tamanho,
        'midia': f['midia'] ?? 'foto',
        'marcacao': f['marcacao'],
        'origem': f['origem'],
        'capturada_em': f['capturada_em'],
        'confirmada': true,
        'confirmada_em': confirmadaEm,
        'md5': md5Arquivo,
    };
    try {
      // Várias fotos juntas num pedido só (janela de ~80 ms); só segue quando o servidor confirmou ESTA linha.
      await _coletor.gravar(linha);
    } catch (e) {
      // O servidor conferiu o arquivo e ele não bate com o do celular (ou não
      // chegou): envia de novo do zero, em vez de confirmar uma foto errada.
      if ('$e'.contains('foto_divergente') || '$e'.contains('foto_ausente')) {
        await fila.salvarProgresso(it.id, null, 0, DateTime.now());
        throw const ErroEnvio('O servidor recebeu a foto diferente da do celular; enviando de novo.');
      }
      rethrow;
    }
    await banco.db.update('foto', {'enviada_em': confirmadaEm}, where: 'id = ?', whereArgs: [it.refId]);
    if (leve) await PreparoVideo.limpar(original.path);
    await fila.confirmar(it.id, DateTime.now());
    return tamanho;
  }

  Future<void> _enviarMiniatura(ItemFila it) async {
    final f = await _foto(it.refId);
    if (f == null) return fila.remover(it.id);
    final caminho = f['caminho'] as String;
    if (!await File(caminho).exists()) return fila.confirmar(it.id, DateTime.now());
    final mini = File(nomeMiniatura(caminho));
    if (!await mini.exists()) {
      // Vídeo: o quadro de 0,5 s vira a "cara" do vídeo no PDF e na web (`<vídeo>.mini.jpg` no servidor).
      if (f['midia'] == 'video') {
        await CofreFotos.gerarQuadroDoVideo(caminho);
      } else {
        await CofreFotos.gerarMiniatura(caminho);
      }
    }
    // Miniatura é só conforto (pode ser refeita da foto): sem ela, segue.
    if (!await mini.exists()) return fila.confirmar(it.id, DateTime.now());
    final destino = miniaturaNoServidor(caminhoNoServidor(f['vistoria_id'] as String, it.refId));
    final dados = await mini.readAsBytes();
    await servidor.enviarSimples(destino, dados, 'image/jpeg');
    medida.registrarEnvio(dados.length, fotos: 0);
    if (f['midia'] != 'video') await _enviarVersaoIa(caminho, f['vistoria_id'] as String, it);
    await fila.confirmar(it.id, DateTime.now());
  }

  /// Versão da IA (~1024 px, `{foto}.ia.jpg`) ao lado da foto no servidor, junto com a miniatura. É conforto, como
  /// a miniatura: não gerou, segue; o envio falhou, o item tenta de novo (até 3 vezes — depois a NOVA usa a original).
  Future<void> _enviarVersaoIa(String caminho, String vistoriaId, ItemFila it) async {
    final dados = await gerarVersaoIa(caminho);
    if (dados == null) return;
    try {
      await servidor.enviarSimples(versaoIaNoServidor(caminhoNoServidor(vistoriaId, it.refId)), dados, 'image/jpeg');
    } catch (_) {
      if (it.tentativas < 3) rethrow;
    }
  }
}

/// Envio para a nuvem com o app aberto (laço) + agendamento do segundo plano.
class Sincronizacao with WidgetsBindingObserver {
  Sincronizacao._();
  static final instancia = Sincronizacao._();

  final _estado = ValueNotifier<EstadoNuvem>(EstadoNuvem.vazio);
  final _porVistoria = <String, ValueNotifier<EstadoNuvem>>{};
  final _baixando = <String, Future<File?>>{};

  Banco? _banco;
  MotorEnvio? _motor;
  ServidorNuvem? _servidorCache;
  http.Client? _cliente;
  Timer? _laco;
  StreamSubscription<AuthState>? _login;
  bool _rodando = false;

  /// Pedido de rodada enquanto outra rodava (ex.: foto nova): roda de novo no fim.
  bool _deNovo = false;
  bool _iniciada = false;
  DateTime _ultimoEnfileirar = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _ultimoEstado = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _estadoAtrasado;

  /// Progresso do celular inteiro.
  ValueListenable<EstadoNuvem> get estado => _estado;

  /// Progresso de uma vistoria.
  ValueListenable<EstadoNuvem> estadoDa(String vistoriaId) {
    final n = _porVistoria.putIfAbsent(vistoriaId, () => ValueNotifier(EstadoNuvem(logado: Sessao.logado)));
    _pedirEstado();
    return n;
  }

  /// Enviar fotos só no Wi-Fi (padrão: Wi-Fi e 4G). Os dados (texto) sobem sempre.
  bool get soWifi => Preferencias.instancia.lerBool(chaveSoWifi);

  set soWifi(bool valor) {
    Preferencias.instancia.gravarBool(chaveSoWifi, valor);
    unawaited(_registrarSegundoPlano(trocouRede: true));
    unawaited(_rodada(forcarFila: false));
  }

  ServidorNuvem get _servidor => _servidorCache ??= ServidorNuvem(
        cliente: _cliente ??= http.Client(),
        url: Sessao.url,
        chaveAnon: Sessao.chaveAnon,
        token: Sessao.tokenValido,
      );

  Future<Banco> get _bancoPronto async => _banco ??= await Banco.abrir();

  /// Chamar no main(), depois de Sessao.iniciar(). Não trava a abertura do app.
  Future<void> iniciar({Banco? banco}) async {
    if (_iniciada) return;
    _iniciada = true;
    try {
      _banco = banco ?? await Banco.abrir();
      await FilaEnvio.preparar(_banco!.db);
      await prepararTabelasRemotas(_banco!.db);
      await Preferencias.instancia.carregar();
      await MedidaEnvio.instancia.carregar();
      _motor = MotorEnvio(
          banco: _banco!, fila: FilaEnvio(_banco!.db), servidor: _servidor, aoMudar: _pedirEstado, juntarDados: true);
      _motor!.aoConferir = (vid, conferidas, faltavam) => Telemetria.instancia
          .anotar('conferencia_fotos', vistoria: vid, extra: {'conferidas': conferidas, 'faltavam': faltavam});
      CofreFotos.aoGuardar = fotoNova;
      WidgetsBinding.instance.addObserver(this);
      _login = Sessao.mudancas.listen((_) => unawaited(_rodada(forcarFila: true)), onError: (_) {});
      _agendarLaco();
      unawaited(_registrarSegundoPlano());
      unawaited(_rodada(forcarFila: true));
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'nuvem');
    }
  }

  /// Procura fotos e vistorias novas/alteradas e começa a enviar já.
  Future<void> enfileirarTudo() => _rodada(forcarFila: true);

  /// Olha a fila de tempos em tempos: 5 s com pendência, 10 s sem (ver [intervaloVarredura]). O próximo
  /// disparo é marcado ANTES da rodada, então uma rodada longa (vídeo grande) não atrasa a conferência.
  bool _noFundo = false;

  void _agendarLaco() {
    _laco?.cancel();
    if (!_iniciada) return;
    final pendencia = _estado.value.pendentes > 0;
    _laco = Timer(intervaloVarredura(pendencia: pendencia, noFundo: _noFundo), () {
      _agendarLaco();
      unawaited(_rodada());
    });
  }

  /// "Sincronizar" apertado: a próxima rodada sobe os dados na hora, sem esperar para juntar mudanças.
  bool _pedidoImediato = false;

  /// Foto/vídeo acabou de ser guardado no celular: entra na fila na hora (sem
  /// esperar a varredura de 1 min) e o envio começa já. Barato: só a foto.
  void fotoNova(FotoSalva foto) {
    final b = _banco;
    if (b == null || _motor == null) return;
    unawaited(() async {
      try {
        await enfileirarFotoNova(FilaEnvio(b.db), foto);
        _pedirEstado();
        await _rodada();
      } catch (e, pilha) {
        // A varredura de 1 min põe na fila de qualquer jeito.
        RelatorioErros.instancia.registrar(e, pilha, origem: 'nuvem');
      }
    }());
  }

  /// "Tentar agora": esquece as esperas (inclusive dos erros) e envia já.
  Future<void> tentarAgora() async {
    final b = await _bancoPronto;
    await FilaEnvio.preparar(b.db);
    await FilaEnvio(b.db).tentarTodosAgora();
    if (soWifi) unawaited(_agendarAgora());
    _pedidoImediato = true;
    await _rodada(forcarFila: true);
  }

  Future<void> _rodada({bool forcarFila = false}) async {
    final motor = _motor;
    if (motor == null) return;
    if (_rodando) {
      // Já está enviando: roda de novo no fim (pega o que entrou agora).
      _deNovo = true;
      return;
    }
    _rodando = true;
    _deNovo = false;
    final imediato = _pedidoImediato;
    _pedidoImediato = false;
    var houveTrabalho = false;
    bool? wifi;
    try {
      final agora = DateTime.now();
      final pendencia = _estado.value.pendentes > 0;
      if (forcarFila || agora.difference(_ultimoEnfileirar) > intervaloEnfileirar(pendencia: pendencia)) {
        await motor.enfileirarTudo(imediato: imediato ? true : null);
        _ultimoEnfileirar = agora;
        if (soWifi) unawaited(_agendarAgora());
      } else {
        // Os dados mudam o tempo todo (o vistoriador anota enquanto fotografa): confere a cada rodada, é barato.
        await motor.enfileirarDados(imediato: imediato ? true : null);
      }
      await _atualizarEstado();
      if (!Sessao.iniciada) await Sessao.recuperar(); // o login não abriu com o app: tenta de novo sozinho
      if (Sessao.logado && !motor.emPausaDeRede) {
        wifi = await redeSemLimite();
        // "Só Wi-Fi": com o Wi-Fi confirmado agora, as fotos sobem já (sem esperar o segundo plano).
        // Envio forçado pelo escritório (ReenvioPainel.forcando): as fotos sobem já, mesmo pelos dados móveis.
        await motor.processar(
            incluirArquivos: fotosPodemSubir(
                soWifi: soWifi,
                wifi: wifi,
                forcando: ReenvioPainel.forcando,
                concluidaParadaHa: soWifi && wifi != true ? await motor.concluidaParadaHa() : null),
            paralelos: enviosSimultaneos(wifi: wifi, falhasRede: motor.falhasSeguidasRede));
        houveTrabalho = motor.medida.ultimaRodada?.houveTrabalho ?? false;
        // "Reenviar agora" do painel: pergunta no máximo a cada minuto; o que entrou na fila sobe na próxima rodada.
        if (await ReenvioPainel.conferir(motor, forcar: forcarFila)) _deNovo = true;
        await ReenvioPainel.concluir(motor);
      }
    } catch (e, pilha) {
      if (!erroDeRede(e)) RelatorioErros.instancia.registrar(e, pilha, origem: 'nuvem');
    } finally {
      _rodando = false;
      await _atualizarEstado();
      unawaited(_aoFimDaRodada(motor, wifi, houveTrabalho));
      if (_deNovo && !(motor.emPausaDeRede)) {
        _deNovo = false;
        unawaited(_rodada());
      }
    }
  }

  /// Fim de uma rodada: guarda a medição e (no máximo 1x por minuto) manda o resumo do celular para a gerência.
  /// Tudo "melhor esforço": qualquer erro é ignorado e nunca entra na pausa de rede nem na fila.
  Future<void> _aoFimDaRodada(MotorEnvio motor, bool? wifi, bool houveTrabalho) async {
    try {
      if (houveTrabalho) await motor.medida.salvar();
      if (!Sessao.logado) return;
      final agora = DateTime.now();
      final m = motor.medida;
      if (_resumoSuspensoAte != null && agora.isBefore(_resumoSuspensoAte!)) return;
      if (!deveEnviarResumo(agora, m.ultimoResumoEm, houveTrabalho: houveTrabalho)) return;
      m.ultimoResumoEm = agora; // marca antes: duas rodadas seguidas não mandam duas vezes
      final usuarioId = Supabase.instance.client.auth.currentUser?.id;
      if (usuarioId == null || m.aparelhoId.isEmpty) return;
      final linha = linhaSyncEstado(
        usuarioId: usuarioId,
        email: Sessao.email ?? '',
        aparelhoId: m.aparelhoId,
        versaoApp: RelatorioErros.versao,
        fotosPendentes: await motor.fila.arquivosPendentes(),
        dadosPendentes: await motor.fila.dadosPendentes(),
        wifi: wifi,
        medida: m,
        agora: agora,
      );
      try {
        await _servidor.gravar('app_sync_estado', [linha]);
        await m.salvar();
      } catch (_) {
        // A tabela pode ainda não existir no servidor (docs/SYNC_ESTADO.md): tenta de novo só daqui a 30 min.
        _resumoSuspensoAte = agora.add(const Duration(minutes: 30));
      }
    } catch (_) {}
  }

  DateTime? _resumoSuspensoAte;

  /// Atualiza o progresso no máximo 3 vezes por segundo.
  void _pedirEstado() {
    final espera = const Duration(milliseconds: 300) - DateTime.now().difference(_ultimoEstado);
    if (espera.isNegative) {
      unawaited(_atualizarEstado());
    } else {
      _estadoAtrasado ??= Timer(espera, () {
        _estadoAtrasado = null;
        unawaited(_atualizarEstado());
      });
    }
  }

  Future<void> _atualizarEstado() async {
    final b = _banco;
    if (b == null) return;
    _ultimoEstado = DateTime.now();
    try {
      final contagens = await b.db.rawQuery(
          'SELECT vistoria_id, tipo, estado, COUNT(*) AS n FROM fila_envio GROUP BY vistoria_id, tipo, estado');
      final erros = await b.db.rawQuery(
          "SELECT vistoria_id, estado, erro FROM fila_envio WHERE erro IS NOT NULL AND estado != 'confirmado' "
          'GROUP BY vistoria_id, estado, erro LIMIT 200');
      final r = resumirFila(contagens, erros,
          logado: Sessao.logado, soWifi: soWifi, semRede: (_motor?.falhasSeguidasRede ?? 0) > 0, progresso: _motor?.progresso);
      _estado.value = r[''] ?? EstadoNuvem(logado: Sessao.logado, mensagem: Sessao.logado ? 'Nada para enviar' : 'Entre para enviar');
      for (final e in _porVistoria.entries) {
        e.value.value = r[e.key] ?? EstadoNuvem(logado: Sessao.logado, mensagem: Sessao.logado ? '' : 'Entre para enviar');
      }
    } catch (_) {
      // Tabela ainda não criada (primeira abertura): fica o estado anterior.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _noFundo = true;
      _agendarLaco();
      unawaited(_aoIrParaOFundo());
    } else if (state == AppLifecycleState.resumed) {
      _noFundo = false;
      _agendarLaco();
      // Sem forçar a varredura completa: com a câmera do celular o app volta centenas de vezes por dia, as fotos novas
      // já entram na fila ao serem guardadas e a varredura segue o intervalo dela (30 s a 1 min).
      unawaited(_rodada());
    }
  }

  /// App indo para o fundo: renova o login (a tarefa de segundo plano usa o
  /// token salvo, que vale ~1 h) e agenda a continuação do envio.
  Future<void> _aoIrParaOFundo() async {
    try {
      if (Sessao.iniciada && Sessao.logado) {
        final auth = Supabase.instance.client.auth;
        final expira = auth.currentSession?.expiresAt;
        final resta = expira == null
            ? Duration.zero
            : DateTime.fromMillisecondsSinceEpoch(expira * 1000).difference(DateTime.now());
        if (resta < const Duration(minutes: 40)) {
          await auth.refreshSession().timeout(const Duration(seconds: 15));
        }
      }
    } catch (_) {
      // Sem internet: a tarefa tenta com o token que houver.
    }
    final b = _banco;
    if (b == null) return;
    final fila = FilaEnvio(b.db);
    final falta = await fila.proximaEspera(DateTime.now());
    if (falta != null) await _agendarAgora(atraso: falta);
    // Fotos prontas para subir: continua já em segundo plano, com o aviso
    // "Enviando N fotos…" (o Android não fecha o envio no meio).
    if (Sessao.logado && falta == Duration.zero) {
      final n = await fila.arquivosPendentes();
      if (n > 0) await _agendarUrgente(n);
    }
  }

  /// Tarefa única, já (com prioridade), que continua o envio com o app no
  /// fundo, mostrando "Enviando N fotos…" enquanto roda. Se o Android não
  /// deixar (cota esgotada, aparelho antigo), vira uma tarefa comum: o envio
  /// segue igual, só sem a prioridade. Dura no máximo [_limiteUrgente].
  Future<void> _agendarUrgente(int fotos) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      // "Com prioridade" só no Android 12+: antes disso o WorkManager exige do
      // plugin uma informação que ele não dá (a tarefa falharia).
      final sdk = ((await Aparelho.info())?['sdk'] as num?)?.toInt() ?? 0;
      await Workmanager().registerOneOffTask(
        _tarefaUrgente,
        _nomeTarefa,
        constraints: _restricoes(),
        inputData: {'soWifi': soWifi, 'urgente': true},
        existingWorkPolicy: ExistingWorkPolicy.keep,
        expedited: sdk >= 31,
        outOfQuotaPolicy: OutOfQuotaPolicy.runAsNonExpeditedWorkRequest,
        foregroundServiceConfig: ForegroundServiceConfig(
          notificationTitle: 'Renova Vistoria',
          notificationText: textoEnviando(fotos),
          notificationChannelId: 'renova_envio',
          notificationChannelName: 'Envio das fotos',
          notificationId: 7420,
          foregroundServiceType: ForegroundServiceType.shortService,
        ),
      );
    } catch (e) {
      debugPrint('Sincronizacao: não agendou o envio em segundo plano: $e');
    }
  }

  Constraints _restricoes() => Constraints(networkType: soWifi ? NetworkType.unmetered : NetworkType.connected);

  /// Tarefa periódica (a cada 15 min, com rede) que envia com o app fechado.
  Future<void> _registrarSegundoPlano({bool trocouRede = false}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await Workmanager().initialize(despachanteNuvem);
      await Workmanager().registerPeriodicTask(
        _tarefaPeriodica,
        _nomeTarefa,
        frequency: const Duration(minutes: 15),
        constraints: _restricoes(),
        inputData: {'soWifi': soWifi},
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
      // "Nova vistoria": a agenda é conferida com qualquer rede (4G também), mesmo com "enviar só no Wi-Fi",
      // que vale só para as fotos.
      await Workmanager().registerPeriodicTask(
        _tarefaAgenda,
        _nomeAgenda,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
      if (trocouRede) await _agendarAgora(substituir: true);
    } catch (e) {
      debugPrint('Sincronizacao: segundo plano indisponível: $e');
    }
  }

  /// Tarefa única (assim que houver rede adequada).
  Future<void> _agendarAgora({Duration atraso = Duration.zero, bool substituir = false}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await Workmanager().registerOneOffTask(
        _tarefaAgora,
        _nomeTarefa,
        initialDelay: atraso < const Duration(seconds: 5) ? const Duration(seconds: 5) : atraso,
        constraints: _restricoes(),
        inputData: {'soWifi': soWifi},
        existingWorkPolicy: substituir ? ExistingWorkPolicy.replace : ExistingWorkPolicy.keep,
      );
    } catch (e) {
      debugPrint('Sincronizacao: não agendou o envio: $e');
    }
  }

  // ---------- Vistoria de outro celular ----------

  /// Entradas/constatações do servidor cujo endereço contém [busca] (sem
  /// acento nem maiúsculas), mais recentes primeiro. Lança [ErroEnvio] com a
  /// mensagem pronta (sem internet, sem login…).
  Future<List<EntradaRemota>> buscarEntradas(String busca) async {
    try {
      final r = await _servidor.rpc('app_buscar_entradas', {'busca': busca.trim()});
      if (r is! List) return const [];
      return [for (final l in r) EntradaRemota.deJson((l as Map).cast<String, Object?>())];
    } catch (e) {
      throw _traduzir(e);
    }
  }

  /// Como [buscarEntradas], mas dos [tipos] pedidos (entrada, constatacao,
  /// saida): a revistoria procura a saída feita em outro celular.
  Future<List<EntradaRemota>> buscarVistorias(String busca, List<String> tipos) async {
    try {
      final r = await _servidor.rpc('app_buscar_vistorias', {'busca': busca.trim(), 'tipos': tipos});
      if (r is! List) return const [];
      return [for (final l in r) EntradaRemota.deJson((l as Map).cast<String, Object?>())];
    } catch (e) {
      throw _traduzir(e);
    }
  }

  /// Entradas já pré-baixadas nesta abertura do app (não baixa de novo a cada atualização da agenda).
  static final Set<String> _preBaixadas = {};

  /// Saída agendada com a entrada achada no servidor (Tiago 05/11/2026): baixa a entrada antes de o vistoriador
  /// chegar no imóvel, para montar a saída mesmo sem internet. Silencioso: falhou, tenta na próxima atualização.
  Future<void> preBaixarOrigem(String idRemoto) async {
    if (idRemoto.isEmpty || !_preBaixadas.add(idRemoto)) return;
    try {
      final b = await _bancoPronto;
      final local = await b.db.query('vistoria', columns: ['id'], where: 'id = ?', whereArgs: [idRemoto], limit: 1);
      if (local.isNotEmpty) {
        unawaited(preBaixarFotos(idRemoto)); // dados já aqui: garante as fotos (as que faltarem)
        return;
      }
      await baixarVistoria(idRemoto);
    } catch (_) {
      _preBaixadas.remove(idRemoto);
    }
  }

  /// Baixa a vistoria [idRemoto] (dados; as fotos vêm quando forem abertas) e
  /// devolve o id dela neste celular. Se ela foi feita neste celular, só devolve o id.
  Future<String> baixarVistoria(String idRemoto) async {
    final b = await _bancoPronto;
    await prepararTabelasRemotas(b.db);
    final local = await b.db.query('vistoria', columns: ['id'], where: 'id = ?', whereArgs: [idRemoto]);
    final remota = await b.db.query('vistoria_remota', where: 'vistoria_id = ?', whereArgs: [idRemoto]);
    if (local.isNotEmpty && remota.isEmpty) return idRemoto;
    try {
      final snap = await _servidor.rpc('app_baixar_vistoria', {'p_id': idRemoto});
      if (snap is! Map) {
        throw const ErroEnvio('Vistoria não encontrada no servidor (ou sem permissão para ver).', permanente: true);
      }
      final pasta = (await getApplicationSupportDirectory()).path;
      final id = await importarVistoria(b, snap.cast<String, Object?>(), pastaFotos: pasta);
      unawaited(preBaixarFotos(id));
      return id;
    } catch (e) {
      throw _traduzir(e);
    }
  }

  ErroEnvio _traduzir(Object e) {
    if (e is ErroEnvio) return e;
    if (e is FormatException) return ErroEnvio(e.message, permanente: true);
    if (erroDeRede(e)) return const ErroEnvio('Sem internet. Conecte-se e tente de novo.');
    return ErroEnvio('Não foi possível falar com o servidor agora ($e).');
  }

  /// Vistorias com as fotos sendo pré-baixadas agora (uma rodada por vistoria de cada vez).
  static final Set<String> _fotosEmPreBaixa = {};

  /// Fotos baixadas ao mesmo tempo no pré-download.
  static const paraleloFotos = 6;

  /// Fotos da vistoria baixada (entrada usada na saída), em qualquer rede (Tiago 06/11/2026): primeiro TODAS as
  /// miniaturas (as grades abrem na hora), depois as originais, na ordem dos ambientes e itens, [paraleloFotos] de
  /// cada vez. Assim, quando o vistoriador abre um item, as fotos já estão no celular (abre em menos de 1 s).
  /// O que já está no celular não baixa de novo; falhou, a foto baixa quando for aberta.
  Future<void> preBaixarFotos(String vistoriaId) async {
    if (!_fotosEmPreBaixa.add(vistoriaId)) return;
    try {
      final b = await _bancoPronto;
      final l = await b.db.rawQuery(
          "SELECT f.* FROM foto f LEFT JOIN item i ON i.id = f.item_id LEFT JOIN ambiente a ON a.id = i.ambiente_id "
          "WHERE f.vistoria_id = ? AND f.oculta = 0 AND f.midia = 'foto' "
          "ORDER BY COALESCE(a.ordem, 9999), COALESCE(i.ordem, 9999), f.capturada_em",
          [vistoriaId]);
      final fotos = [for (final f in l) fotoDeLinha(f)];
      await _emParalelo(fotos, (f) => garantirArquivo(f, miniatura: true));
      await _emParalelo(fotos, (f) => garantirArquivo(f));
    } catch (_) {
      // Sem pressa: cada foto baixa quando for aberta.
    } finally {
      _fotosEmPreBaixa.remove(vistoriaId);
    }
  }

  /// Roda [tarefa] para cada foto, no máximo [paraleloFotos] ao mesmo tempo.
  static Future<void> _emParalelo(List<FotoSalva> fotos, Future<Object?> Function(FotoSalva) tarefa) async {
    var proxima = 0;
    Future<void> trabalhador() async {
      while (proxima < fotos.length) {
        final f = fotos[proxima++];
        try {
          await tarefa(f);
        } catch (_) {}
      }
    }

    await Future.wait([for (var i = 0; i < paraleloFotos; i++) trabalhador()]);
  }

  /// Arquivo da foto que já está no celular, sem baixar nada (null = ainda não desceu).
  File? arquivoLocal(FotoSalva foto, {bool miniatura = false}) {
    final caminho = miniatura && !foto.ehVideo ? nomeMiniatura(foto.caminho) : foto.caminho;
    if (File(caminho).existsSync()) return File(caminho);
    if (miniatura && File(foto.caminho).existsSync()) return File(foto.caminho);
    return null;
  }

  /// O arquivo da foto neste celular; se não está (vistoria baixada de outro
  /// celular), baixa do servidor e guarda. Nulo = não deu (sem internet etc.).
  /// [miniatura]: só a miniatura (cai para a foto inteira se não houver).
  Future<File?> garantirArquivo(FotoSalva foto, {bool miniatura = false}) {
    final querMini = miniatura && !foto.ehVideo;
    final destino = querMini ? nomeMiniatura(foto.caminho) : foto.caminho;
    if (File(destino).existsSync()) return Future.value(File(destino));
    if (querMini && File(foto.caminho).existsSync()) return Future.value(File(foto.caminho));
    return _baixando.putIfAbsent(
        destino, () => _baixar(foto, destino, querMini).whenComplete(() => _baixando.remove(destino)));
  }

  Future<File?> _baixar(FotoSalva foto, String destino, bool miniatura) async {
    try {
      final b = await _bancoPronto;
      await prepararTabelasRemotas(b.db);
      final r = await b.db.query('foto_remota', where: 'foto_id = ?', whereArgs: [foto.id]);
      final noServidor = r.isNotEmpty
          ? r.first['storage_path'] as String
          : caminhoNoServidor(foto.vistoriaId, foto.id, video: foto.ehVideo);
      final dados = await _servidor.baixar(miniatura ? miniaturaNoServidor(noServidor) : noServidor);
      if (dados == null) return miniatura ? await garantirArquivo(foto) : null;
      final arquivo = File(destino);
      await arquivo.parent.create(recursive: true);
      final temporario = File('$destino.parcial');
      await temporario.writeAsBytes(dados, flush: true);
      await temporario.rename(destino);
      return arquivo;
    } catch (_) {
      return null;
    }
  }

  // ---------- Conferências ----------

  /// Fotos desta vistoria que o servidor tem e conferiu, perguntando agora.
  Future<Set<String>> fotosConfirmadas(String vistoriaId) => _servidor.fotosConfirmadas(vistoriaId);

  /// Vistoria enviada que deu problema: põe na fila o que o servidor não tem, a partir do backup deste celular.
  /// Devolve quantas fotos vão subir de novo (os textos sobem sempre). Nulo = a vistoria não está mais aqui.
  Future<int?> reenviarDoBackup(String vistoriaId, Set<String> noServidor) async {
    final motor = _motor;
    if (motor == null) return null;
    final p = await ReenvioPainel.preparar(motor, pedidoId: 'backup', vistoriaId: vistoriaId, fotosNoServidor: noServidor);
    await _atualizarEstado();
    unawaited(_rodada(forcarFila: true));
    return p?.fotosFaltando;
  }

  /// Tudo da vistoria confirmado no servidor (fotos, vídeos e dados atuais).
  Future<bool> vistoriaTodaNaNuvem(String vistoriaId) async {
    final b = await _bancoPronto;
    await FilaEnvio.preparar(b.db);
    await prepararTabelasRemotas(b.db);
    final remota = await b.db.query('vistoria_remota', where: 'vistoria_id = ?', whereArgs: [vistoriaId]);
    if (remota.isNotEmpty) return true;
    final faltam = await b.db.rawQuery(
        'SELECT COUNT(*) AS n FROM foto WHERE vistoria_id = ? AND enviada_em IS NULL', [vistoriaId]);
    if ((faltam.first['n'] as int) > 0) return false;
    final dados = await FilaEnvio(b.db).item(idFila(TipoFila.dados, vistoriaId));
    if (dados == null || dados.estado != EstadoFila.confirmado) return false;
    return dados.hash == hashSnapshot(await exportarVistoria(b, vistoriaId));
  }

  /// Pode liberar espaço apagando a vistoria do celular: 100% confirmada há
  /// mais de 7 dias. O app nunca apaga nada sozinho; isto só informa.
  Future<bool> podeApagarLocal(String vistoriaId) async {
    if (!await vistoriaTodaNaNuvem(vistoriaId)) return false;
    final b = await _bancoPronto;
    final l = await b.db.rawQuery(
        'SELECT MAX(atualizado_em) AS u FROM fila_envio WHERE vistoria_id = ? '
        'UNION ALL SELECT baixada_em FROM vistoria_remota WHERE vistoria_id = ?',
        [vistoriaId, vistoriaId]);
    final datas = [for (final r in l) if (r['u'] != null) DateTime.parse(r['u'] as String)];
    if (datas.isEmpty) return false;
    final ultima = datas.reduce((a, b) => a.isAfter(b) ? a : b);
    return DateTime.now().toUtc().difference(ultima) > const Duration(days: 7);
  }

  /// Para os testes / ao sair do app.
  @visibleForTesting
  void parar() {
    _laco?.cancel();
    _login?.cancel();
    _estadoAtrasado?.cancel();
    if (_iniciada) WidgetsBinding.instance.removeObserver(this);
    _iniciada = false;
  }
}

/// Monta o registro da foto a partir da linha crua do banco.
FotoSalva fotoDeLinha(Map<String, Object?> l) => FotoSalva(
      id: l['id'] as String,
      vistoriaId: l['vistoria_id'] as String,
      ambiente: (l['ambiente'] as String?) ?? '',
      item: (l['item'] as String?) ?? '',
      itemId: (l['item_id'] as String?) ?? '',
      caminho: l['caminho'] as String,
      sha256: (l['sha256'] as String?) ?? '',
      bytes: (l['bytes'] as int?) ?? 0,
      capturadaEm: DateTime.tryParse((l['capturada_em'] as String?) ?? '')?.toLocal() ?? DateTime.now(),
      lente: (l['lente'] as String?) ?? '',
      origem: (l['origem'] as String?) ?? 'app',
      origemId: l['origem_id'] as String?,
      marcacao: l['marcacao'] as String?,
      midia: (l['midia'] as String?) ?? 'foto',
      duracaoMs: l['duracao_ms'] as int?,
      assinatura: l['assinatura'] as int?,
      nitidez: (l['nitidez'] as num?)?.toDouble(),
      grupoId: l['grupo_id'] as String?,
      oculta: ((l['oculta'] as int?) ?? 0) == 1,
    );

// ---------- Segundo plano (Android, app fechado) ----------

/// Ponto de entrada da tarefa de segundo plano (WorkManager do Android).
@pragma('vm:entry-point')
void despachanteNuvem() {
  // Tarefa de segundo plano roda num isolate novo: sem isto os plugins (shared_preferences, path_provider,
  // sqflite...) não estão registrados e o envio falhava com "MissingPluginException" (app_erros).
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask((tarefa, dados) async {
    try {
      if (tarefa == _nomeAgenda) {
        await conferirAgendaEmSegundoPlano();
        return true;
      }
      await processarEmSegundoPlano(soWifiAoAgendar: dados?['soWifi'] == true, urgente: dados?['urgente'] == true);
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'segundo_plano');
      await RelatorioErros.instancia.enviar();
    }
    // Sempre "deu certo": quem decide a próxima tentativa é a nossa fila.
    return true;
  });
}

/// Tempo da tarefa "urgente" (serviço curto do Android, que dá ~3 min): para
/// de pegar fotos novas antes disso; o que faltar segue na continuação.
const _limiteUrgente = Duration(seconds: 100);

/// Envia o que der em até 8 minutos (o Android dá 10 por tarefa; a urgente,
/// [_limiteUrgente]) e, se ainda faltar, agenda a continuação para quando o
/// próximo item vencer.
Future<void> processarEmSegundoPlano({bool soWifiAoAgendar = false, bool urgente = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Preferencias.instancia.carregar();
  // O banco fica aberto: no Android a conexão é compartilhada com o app.
  final banco = await Banco.abrir();
  await FilaEnvio.preparar(banco.db);
  await prepararTabelasRemotas(banco.db);
  final cliente = http.Client();
  try {
    // Expediente com o app fechado: manda a última posição conhecida (se recente).
    await posicaoEmSegundoPlano(banco, cliente: cliente, token: tokenSalvoNoAparelho);
    // "Nova vistoria": o sistema mandou algo novo para este vistoriador → notificação local.
    await NovidadesAgenda.conferir(cliente: cliente, token: tokenSalvoNoAparelho, forcar: true);
    // Avisos da Renova (painel › Operação › "Enviar aviso") → notificação local, mesmo com o app fechado.
    await AvisosRenova.conferir(cliente: cliente, token: tokenSalvoNoAparelho, forcar: true);
    final fila = FilaEnvio(banco.db);
    final motor = MotorEnvio(
      banco: banco,
      fila: fila,
      servidor: ServidorNuvem(cliente: cliente, url: Sessao.url, chaveAnon: Sessao.chaveAnon, token: tokenSalvoNoAparelho),
    );
    await MedidaEnvio.instancia.carregar();
    await motor.enfileirarTudo();
    await ReenvioPainel.conferir(motor, forcar: true); // "Reenviar agora" pedido no painel
    final soWifi = Preferencias.instancia.lerBool(chaveSoWifi);
    // Tarefa agendada "com qualquer rede" mas o vistoriador mudou para só Wi-Fi: só os dados.
    final arquivos = fotosPodemSubir(
        soWifi: soWifi,
        wifi: soWifiAoAgendar ? true : null,
        concluidaParadaHa: soWifi && !soWifiAoAgendar ? await motor.concluidaParadaHa() : null);
    final comLogin = await motor.processar(
        limite: urgente ? _limiteUrgente : const Duration(minutes: 8),
        incluirArquivos: arquivos,
        paralelos: enviosSimultaneos(falhasRede: motor.falhasSeguidasRede));
    if (motor.medida.ultimaRodada?.houveTrabalho ?? false) await motor.medida.salvar();
    if (!comLogin) return; // espera o app ser aberto (login renovado)
    await ReenvioPainel.concluir(motor);
    final falta = await fila.proximaEspera(DateTime.now(), tipos: arquivos ? null : {TipoFila.dados});
    if (falta != null) {
      await Workmanager().registerOneOffTask(
        _tarefaContinuar,
        _nomeTarefa,
        initialDelay: falta < const Duration(seconds: 30) ? const Duration(seconds: 30) : falta,
        constraints: Constraints(networkType: soWifi ? NetworkType.unmetered : NetworkType.connected),
        inputData: {'soWifi': soWifi},
        // Encadeia depois desta tarefa (substituir cancelaria a que está rodando).
        existingWorkPolicy: ExistingWorkPolicy.update,
      );
    }
  } finally {
    cliente.close();
  }
}

/// Só a agenda ("Nova vistoria" → notificação local), com qualquer rede: leve, sem abrir a fila de envio.
Future<void> conferirAgendaEmSegundoPlano() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Preferencias.instancia.carregar();
  final cliente = http.Client();
  try {
    await NovidadesAgenda.conferir(cliente: cliente, token: tokenSalvoNoAparelho, forcar: true);
    // Avisos da Renova (painel › Operação › "Enviar aviso") → notificação local, mesmo com o app fechado.
    await AvisosRenova.conferir(cliente: cliente, token: tokenSalvoNoAparelho, forcar: true);
  } finally {
    cliente.close();
  }
}

/// SHA-256 e MD5 do arquivo, lidos aos pedaços (sem carregar vídeo inteiro
/// na memória). Top-level: roda num isolate (compute), fora da thread de UI.
Future<(String, String)> hashesDoArquivo(String caminho) async {
  final sha = _Coletor();
  final md = _Coletor();
  final entradaSha = sha256.startChunkedConversion(sha);
  final entradaMd5 = md5.startChunkedConversion(md);
  await for (final pedaco in File(caminho).openRead()) {
    entradaSha.add(pedaco);
    entradaMd5.add(pedaco);
  }
  entradaSha.close();
  entradaMd5.close();
  return (sha.valor.toString(), md.valor.toString());
}

/// Recebe o resultado de um hash calculado aos pedaços.
class _Coletor implements Sink<Digest> {
  late Digest valor;
  @override
  void add(Digest d) => valor = d;
  @override
  void close() {}
}
