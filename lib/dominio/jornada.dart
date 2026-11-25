import 'dart:convert';
import 'dart:math' as math;

import 'geofence.dart';
import 'modelos.dart';

/// Localização durante o expediente (LGPD): o app só compartilha a posição com o
/// escritório enquanto o vistoriador está trabalhando — vistoria em andamento,
/// ou entre a primeira vistoria começada hoje e a última vistoria de hoje
/// concluída. Fora disso (sem vistoria, dia encerrado, madrugada) nada é lido.
///
/// Tudo aqui é puro (sem GPS, sem rede, sem banco) para ser testado.

/// Janela máxima do expediente, mesmo com vistoria esquecida aberta.
const horaInicioExpediente = 6;
const horaFimExpediente = 22;

/// Intervalos do envio (Tiago, 25/11/2026: mapa da operação mais em tempo real): em
/// movimento (andou mais de 100 m), uma posição por minuto; parado, uma a cada 2 min
/// para o escritório saber que está ativo. Antes eram 3 e 5 min. São 55 s e não 60 para a
/// leitura de minuto em minuto não escapar por milésimos; o servidor ignora pontos a menos
/// de 50 s um do outro.
const intervaloMinimoPosicao = Duration(seconds: 55);
const intervaloMaximoPosicao = Duration(minutes: 2);
const distanciaMinimaPosicao = 100.0;

/// Fila offline: guarda no máximo este tanto (as mais antigas saem primeiro).
const limiteFilaPosicoes = 500;

bool _mesmoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

bool _concluidaNoApp(Vistoria v) =>
    v.status == StatusVistoria.finalizadaAguardandoEnvio || v.status == StatusVistoria.enviada;

/// Uma vistoria aberta há mais que isto (e não agendada para hoje) é tratada como esquecida.
const validadeAndamento = Duration(hours: 16);

bool andamentoValido(Vistoria v, DateTime agora) {
  final local = agora.toLocal();
  if (_mesmoDia(v.agendadaPara.toLocal(), local)) return true;
  final inicio = v.inicio;
  return inicio != null && local.difference(inicio.toLocal()) < validadeAndamento;
}

/// Está em expediente agora? (ver o comentário do arquivo)
bool emExpediente(List<Vistoria> vistorias, DateTime agora) {
  final local = agora.toLocal();
  if (local.hour < horaInicioExpediente || local.hour >= horaFimExpediente) return false;
  // Vistoria em andamento só vale se é de hoje (começada ou agendada hoje, ou
  // começada há menos de [validadeAndamento]). Uma esquecida aberta de outro
  // dia NÃO mantém o rastreio ligado nos dias seguintes (LGPD).
  if (vistorias.any((v) => v.status == StatusVistoria.emAndamento && andamentoValido(v, local))) return true;
  final comecouHoje = vistorias.any((v) => v.inicio != null && _mesmoDia(v.inicio!.toLocal(), local));
  if (!comecouHoje) return false;
  // Entre vistorias: ainda tem vistoria de hoje para fazer.
  return vistorias.any((v) => _mesmoDia(v.agendadaPara.toLocal(), local) && !_concluidaNoApp(v) && v.status != StatusVistoria.emAndamento);
}

/// A vistoria que o vistoriador está fazendo agora (para ligar a posição a ela).
Vistoria? vistoriaAtual(List<Vistoria> vistorias) {
  final abertas = vistorias.where((v) => v.status == StatusVistoria.emAndamento).toList()
    ..sort((a, b) => (b.inicio ?? b.agendadaPara).compareTo(a.inicio ?? a.agendadaPara));
  return abertas.isEmpty ? null : abertas.first;
}

/// Uma leitura de GPS pronta para ir ao painel (`rv_app_posicoes`).
class PontoGps {
  final double latitude;
  final double longitude;
  final double? precisao;
  final double? velocidade; // m/s
  final int? bateria;
  final DateTime em;
  final String? agendaId;
  final String? vistoriaId;

  const PontoGps({
    required this.latitude,
    required this.longitude,
    required this.em,
    this.precisao,
    this.velocidade,
    this.bateria,
    this.agendaId,
    this.vistoriaId,
  });

  Map<String, Object?> paraJson() => {
        'lat': latitude,
        'lng': longitude,
        if (precisao != null) 'acc': double.parse(precisao!.toStringAsFixed(1)),
        if (velocidade != null && velocidade! >= 0) 'velocidade': double.parse(velocidade!.toStringAsFixed(1)),
        if (bateria != null) 'bateria': bateria,
        'em': em.toUtc().toIso8601String(),
        if (agendaId != null) 'agenda_id': agendaId,
        // ids locais que não são uuid (vistoria antiga) o servidor ignora
        if (vistoriaId != null) 'vistoria_id': vistoriaId,
      };

  static PontoGps? deJson(Map<String, Object?> j) {
    final lat = (j['lat'] as num?)?.toDouble();
    final lng = (j['lng'] as num?)?.toDouble();
    final em = DateTime.tryParse('${j['em']}');
    if (lat == null || lng == null || em == null) return null;
    return PontoGps(
      latitude: lat,
      longitude: lng,
      em: em,
      precisao: (j['acc'] as num?)?.toDouble(),
      velocidade: (j['velocidade'] as num?)?.toDouble(),
      bateria: (j['bateria'] as num?)?.toInt(),
      agendaId: j['agenda_id'] as String?,
      vistoriaId: j['vistoria_id'] as String?,
    );
  }
}

/// Manda esta leitura? Sim na primeira, quando passou o intervalo máximo, ou
/// quando andou mais de 100 m e já passou o intervalo mínimo.
bool deveEnviarPosicao({PontoGps? ultimo, required PontoGps novo}) {
  if (ultimo == null) return true;
  final passou = novo.em.difference(ultimo.em);
  if (passou >= intervaloMaximoPosicao) return true;
  if (passou < intervaloMinimoPosicao) return false;
  return distanciaMetros(ultimo.latitude, ultimo.longitude, novo.latitude, novo.longitude) > distanciaMinimaPosicao;
}

/// Fila offline (texto JSON por item, como fica nas preferências): junta e corta no limite.
List<String> filaComPonto(List<String> fila, PontoGps p, {int limite = limiteFilaPosicoes}) {
  final nova = [...fila, jsonEncode(p.paraJson())];
  return nova.length <= limite ? nova : nova.sublist(nova.length - limite);
}

/// Lê a fila; itens corrompidos são descartados.
List<PontoGps> lerFila(List<String> fila) => [
      for (final t in fila)
        if (_decodificar(t) case final m?) ?PontoGps.deJson(m),
    ];

Map<String, Object?>? _decodificar(String t) {
  try {
    final j = jsonDecode(t);
    return j is Map ? j.cast<String, Object?>() : null;
  } catch (_) {
    return null;
  }
}

/// Lotes para o servidor (até 200 por chamada).
List<List<PontoGps>> lotes(List<PontoGps> pontos, {int tamanho = 200}) => [
      for (var i = 0; i < pontos.length; i += tamanho) pontos.sublist(i, math.min(i + tamanho, pontos.length)),
    ];

/// Check-in no formato do Renova Campo / portal (`portal_checkins` via `rv_app_checkin`):
/// tipo 'inicio' (vira "chegada") ou 'fim' (vira "saida"); a distância ao imóvel é
/// calculada no servidor com o endereço da agenda.
Map<String, Object?> corpoCheckin({
  required String agendaId,
  required String tipo,
  required double latitude,
  required double longitude,
  double? precisao,
  int? bateria,
  DateTime? em,
}) {
  assert(tipo == 'inicio' || tipo == 'fim');
  return {
    'p_agenda_id': agendaId,
    'p_tipo': tipo,
    'p_lat': latitude,
    'p_lng': longitude,
    'p_acc': precisao == null ? null : double.parse(precisao.toStringAsFixed(1)),
    'p_bateria': bateria,
    // Hora real do check-in: se for enviado depois (sem internet), vale esta.
    if (em != null) 'p_em': em.toUtc().toIso8601String(),
  };
}

// ---------------- Segundo plano (Android) ----------------
//
// Com qualquer permissão de localização ("o tempo todo" ou só "durante o uso"),
// o app mantém um serviço em primeiro plano do Android (notificação fixa
// "Renova · expediente em andamento") enquanto durar o expediente acima — e SÓ
// nele: liga com o app na tela na primeira vistoria começada do dia, para quando
// a última é concluída ou às 22h. Com "durante o uso", o Android mantém a
// localização do serviço com o app minimizado; com "o tempo todo", também se o
// app for fechado e na tarefa periódica. Nunca liga sozinho depois de reiniciar o
// celular. Fora do expediente nada é lido (LGPD).

/// Como está a localização do expediente neste celular (Perfil).
enum EstadoLocalizacao {
  /// "Permitir o tempo todo": envia também com o app fechado/no bolso.
  ativa,

  /// "Só enquanto o app estiver em uso": envia com o app aberto ou minimizado
  /// (serviço ligado com o app na tela); fechado de vez, para.
  soAppAberto,

  /// Sem permissão ou GPS desligado: nada é enviado.
  desligada,
}

/// Junta o que o sistema diz (GPS ligado? permissão de uso? "o tempo todo"?).
EstadoLocalizacao estadoLocalizacao({required bool gpsLigado, required bool permiteUso, required bool permiteSempre}) {
  if (!gpsLigado || (!permiteUso && !permiteSempre)) return EstadoLocalizacao.desligada;
  return permiteSempre ? EstadoLocalizacao.ativa : EstadoLocalizacao.soAppAberto;
}

/// Rótulo curto do Perfil: "Localização no expediente: …".
String rotuloEstadoLocalizacao(EstadoLocalizacao e) => switch (e) {
      EstadoLocalizacao.ativa => 'Ativa',
      EstadoLocalizacao.soAppAberto => 'Ativa (com o app aberto ou minimizado)',
      EstadoLocalizacao.desligada => 'Desligada',
    };

/// Explicação curta do estado (Perfil).
String detalheEstadoLocalizacao(EstadoLocalizacao e) => switch (e) {
      EstadoLocalizacao.ativa =>
        'No expediente o escritório vê onde você está mesmo com o app fechado ou no bolso.',
      EstadoLocalizacao.soAppAberto =>
        'Com o app aberto ou minimizado o escritório vê onde você está; se o app for fechado de vez, para. '
            'Para não depender disso, toque em Corrigir e escolha "Permitir o tempo todo".',
      EstadoLocalizacao.desligada =>
        'Sem permissão de localização ou com o GPS desligado: o escritório não vê onde você está.',
    };

enum AcaoServicoFundo { iniciar, parar, manter }

/// Liga/desliga o serviço de localização do expediente (notificação fixa).
/// - Liga só em expediente, com permissão de localização (qualquer uma) e com o
///   app na tela (o Android não deixa ligar serviço de localização a partir do
///   fundo; com "durante o uso" ele só mantém a localização se ligou na tela).
/// - Desliga quando o expediente acaba (última vistoria concluída, 22h) ou a
///   permissão é retirada / o GPS é desligado.
AcaoServicoFundo decidirServicoFundo({
  required bool expediente,
  required EstadoLocalizacao estado,
  required bool rodando,
  required bool primeiroPlano,
}) {
  final deveRodar = expediente && estado != EstadoLocalizacao.desligada;
  if (rodando) return deveRodar ? AcaoServicoFundo.manter : AcaoServicoFundo.parar;
  return deveRodar && primeiroPlano ? AcaoServicoFundo.iniciar : AcaoServicoFundo.manter;
}

/// Mostra a tela que explica o "Permitir o tempo todo"? Uma vez só, no primeiro
/// expediente, e só se ainda não está ativa (depois, só pelo Perfil).
bool deveMostrarExplicacao({required bool expediente, required EstadoLocalizacao estado, required bool jaMostrada}) =>
    expediente && !jaMostrada && estado != EstadoLocalizacao.ativa;

/// Envio da fila: vai na hora, com o app na tela ou no fundo (mapa em tempo real,
/// 25/11/2026; antes, no fundo, juntava 3 posições ou 10 min). Sem internet a fila
/// segura e vai junto na próxima; fim do expediente manda o que sobrou.
const loteMinimoNoFundo = 1;
const esperaMaximaNoFundo = Duration(minutes: 10);

bool deveEnviarFila({
  required int tamanho,
  DateTime? maisAntigo,
  required DateTime agora,
  required bool primeiroPlano,
  required bool expediente,
}) {
  if (tamanho == 0) return false;
  if (primeiroPlano || !expediente || tamanho >= loteMinimoNoFundo) return true;
  return maisAntigo == null || agora.difference(maisAntigo) >= esperaMaximaNoFundo;
}

/// Leitura "última conhecida" do Android (tarefa periódica com o app fechado):
/// só serve se for recente e do expediente de hoje.
const idadeMaximaUltimaConhecida = Duration(minutes: 15);

bool ultimaConhecidaServe(DateTime em, DateTime agora) {
  final idade = agora.difference(em);
  return !idade.isNegative && idade <= idadeMaximaUltimaConhecida;
}

/// Nível de bateria aceito pelo painel (0–100); fora disso não manda.
int? bateriaValida(int? nivel) => nivel != null && nivel >= 0 && nivel <= 100 ? nivel : null;

/// Notificação fixa do serviço (Android).
const tituloNotificacaoExpediente = 'Renova · expediente em andamento';
const textoNotificacaoExpediente = 'Localização compartilhada com o escritório';

/// Texto do Perfil (LGPD).
const avisoLocalizacaoExpediente =
    'Durante o expediente — da primeira vistoria começada no dia até a última concluída, '
    'entre 6h e 22h — o app envia a sua localização e o nível da bateria ao escritório '
    'a cada 3 a 5 minutos, com o app aberto ou minimizado — e, com "Permitir o tempo todo", '
    'também com o app fechado. Enquanto isso, a notificação "$tituloNotificacaoExpediente" fica '
    'visível. Também registra onde você começou e concluiu cada '
    'vistoria. Fora do expediente nada é registrado. Os dados servem para acompanhar o campo, '
    'comprovar as vistorias e o repasse, ficam só com a Renova (LGPD) e você pode pedir a '
    'exclusão a qualquer momento.';
