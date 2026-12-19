import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';

import '../dados/cofre_fotos.dart';
import '../dados/desempenho.dart';
import '../dados/ditado.dart';
import '../dados/faststart.dart';
import '../dados/preferencias.dart';
import '../dados/processador_foto.dart';
import '../dados/relatorio_erros.dart';
import '../dados/retorno_camera.dart';
import '../dominio/conferencia.dart';
import '../dominio/mao_na_foto.dart' show RecusaFoto;
import '../dominio/lentes.dart';
import '../dominio/orientacao.dart';
import '../dominio/tremida.dart';
import '../main.dart';
import '../tema.dart';
import 'fotos_item_page.dart';
import 'marcacao_sheet.dart';
import 'visualizador_fotos_page.dart';

part 'camera_tela.dart';

const maxVideosPorItem = 3;
const duracaoMaxVideo = Duration(seconds: 15);

/// Câmeras do aparelho, consultadas uma vez por sessão do app (reabrir a
/// câmera não pergunta de novo ao sistema). Lista vazia não fica guardada.
final _camerasDaSessao = UmaVezPorSessao<List<CameraDescription>>(availableCameras, valido: (l) => l.isNotEmpty);

/// Opções de lente (0,6× / 1× / 2×…) já descobertas nesta sessão, por câmera
/// principal e modo (foto/vídeo): na reabertura a câmera já abre direto na
/// lente certa, sem abrir a principal só para medir o zoom.
final _lentesDaSessao = <String, List<OpcaoLente>>{};

/// "Pré-aquecer": a tela do item chama ao abrir, para a câmera abrir mais
/// rápido no "Fotografar" (lista de câmeras e grande-angular já prontas).
/// Barato e sem efeito visível; pode chamar quantas vezes quiser.
void aquecerCamera() {
  _camerasDaSessao().ignore();
  Aparelho.grandeAngular().ignore();
}

/// "Fotografar" no item: abre a câmera do app numa rota só, sem animação, e
/// volta direto para o item ao fechar. Devolve o mesmo que a tela de fotos:
/// 'proximo' (o vistoriador pediu o próximo item) ou nulo.
///
/// Se a câmera do app pedir a câmera do celular ('celular'), abre a tela de
/// fotos já indo para a câmera do celular (importação na volta); o resultado
/// dela ('proximo' ou nulo) é devolvido.
///
/// [aoGuardarPendentes]: chamado se, ao fechar a câmera, ainda havia fotos
/// sendo preparadas/gravadas por trás e todas terminaram (a tela do item
/// pode recarregar as miniaturas). As fotos nunca dependem disso para serem
/// guardadas.
Future<String?> abrirCameraDireto(
  BuildContext context, {
  required Servicos servicos,
  required AlvoFotos alvo,
  bool temProximo = false,
  bool comecarEmVideo = false,
  VoidCallback? aoGuardarPendentes,
  void Function(String texto)? aoDitar,
}) async {
  final navegador = Navigator.of(context);
  // Guarda o último texto ditado: se a câmera devolver 'celular' (0,6×), o ditado segue a partir dele.
  var textoAtual = alvo.texto;
  final ditar = aoDitar == null
      ? null
      : (String t) {
          textoAtual = t;
          aoDitar(t);
        };
  final r = await navegador.push<String>(PageRouteBuilder(
    opaque: true,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => CameraSequenciaPage(
        servicos: servicos,
        alvo: alvo,
        temProximo: temProximo,
        comecarEmVideo: comecarEmVideo,
        aoGuardarPendentes: aoGuardarPendentes,
        aoDitar: ditar),
  ));
  if (r != 'celular' || !navegador.mounted) return r;
  return navegador.push<String>(MaterialPageRoute(
      builder: (_) =>
          FotosItemPage(
              servicos: servicos,
              alvo: alvo,
              temProximo: temProximo,
              abrirCameraDoCelular: true,
              aoDitar: ditar,
              textoBase: textoAtual)));
}

/// Câmera em sequência do item: fica aberta, 1 toque = 1 foto, sem "Usar Foto".
/// A tela não gira; a foto é gravada na posição em que o celular estava.
/// Orienta as fotos em X e o que o texto cita, mas deixa tirar quantas fotos
/// quiser e nunca troca de item sozinha. Modo vídeo: até 3 de 15 s por item.
/// Grande-angular (0,5/0,6×) pelo zoom < 1 ou pela outra câmera traseira que o
/// aparelho libera; quando não libera, o botão 0,6× devolve 'celular' (a tela
/// de fotos abre a câmera do próprio celular com a volta rápida).
class CameraSequenciaPage extends StatefulWidget {
  final Servicos servicos;
  final AlvoFotos alvo;
  final bool temProximo;
  final bool comecarEmVideo;

  /// Veio pelo botão 0,6×: se a grande-angular não abrir aqui, devolve 'celular'.
  final bool pedirGrandeAngular;

  /// Ver [abrirCameraDireto].
  final VoidCallback? aoGuardarPendentes;

  /// Ditado enquanto fotografa: recebe o texto inteiro do item a cada pedaço falado (nulo = sem o botão).
  final void Function(String texto)? aoDitar;

  const CameraSequenciaPage(
      {super.key,
      required this.servicos,
      required this.alvo,
      this.temProximo = false,
      this.comecarEmVideo = false,
      this.pedirGrandeAngular = false,
      this.aoGuardarPendentes,
      this.aoDitar});

  @override
  State<CameraSequenciaPage> createState() => _CameraSequenciaPageState();
}

class _CameraSequenciaPageState extends State<CameraSequenciaPage> with WidgetsBindingObserver {
  final _uuid = const Uuid();
  CameraDescription? _principal;
  CameraDescription? _ultraWide;
  CameraController? _controle;
  List<OpcaoLente> _lentes = const [];
  GrandeAngular _grande = GrandeAngular.nenhuma;
  OpcaoLente? _lente;
  String? _erro;
  ModoFlash _flash = ModoFlash.desligado;

  /// Regra dos terços (o vistoriador escolhe uma vez e o app lembra).
  bool _grade = Preferencias.instancia.lerBool('camera.grade');

  /// Ditado na câmera (03/12/2026): ligado uma vez, o app lembra e já abre ouvindo nos próximos itens.
  final _ditado = Ditado();
  SessaoDitado? _sessaoDitado;
  bool _ditando = false;
  String _textoDitado = '';

  // Zoom por pinça (limites da câmera aberta).
  double _zoom = 1, _zoomMin = 1, _zoomMax = 1, _zoomNoInicio = 1;
  double? _zoomAoVivo;
  Timer? _fimZoom;

  List<FotoSalva> _fotos = const [];
  final List<String?> _marcacoes = [];
  String? _marcacao;

  /// Fotos tiradas e ainda sendo processadas/gravadas (fila em segundo plano).
  int _naFila = 0;
  Future<void> _fila = Future.value();

  /// Agrupamento de repetidas: por trás, uma por vez, sem segurar a fila.
  Future<void> _agrupamento = Future.value();
  int _agrupando = 0;

  /// Toque no disparador durante uma captura: tira a próxima assim que ela acabar.
  bool _disparoPendente = false;

  /// Arquivo cru da última foto, mostrado na hora até a miniatura ficar pronta.
  String? _ultimaCrua;

  /// Flash branco curto do disparo (feedback instantâneo).
  bool _clarao = false;
  Timer? _fimClarao;

  /// Ponto de foco tocado no visor (anel some sozinho).
  Offset? _pontoFoco;
  Timer? _fimFoco;

  // Vídeo
  late bool _modoVideo = widget.comecarEmVideo;
  bool _gravandoVideo = false;
  bool _ditadoAposVideo = false;
  DateTime? _inicioVideo;
  Timer? _limiteVideo;
  // Pausa (Tiago, 08/12/2026): o tempo do vídeo só corre fora da pausa.
  bool _pausadoVideo = false;
  Duration _acumuladoVideo = Duration.zero;
  DateTime? _retomadoEm;
  // Impede parar/descartar duas vezes (toque duplo no disparador travava a câmera).
  bool _paradaEmCurso = false;
  Duration get _decorridoVideo =>
      _acumuladoVideo + (_retomadoEm == null ? Duration.zero : DateTime.now().difference(_retomadoEm!));

  // Estabilizador e orientação (acelerômetro).
  /// Ligado por padrão; em celular antigo e fraco fica sempre ligado.
  bool _estabilizador = true;
  final _detector = detectorDeDisparo();

  /// Leituras dos últimos segundos: o movimento no instante de cada foto
  /// (junto com a nitidez, decide se a foto saiu tremida).
  final _movimento = RegistroMovimento();
  final _orientacao = Orientacao();
  int _graus = 0;
  final List<StreamSubscription<dynamic>> _sensores = [];
  Timer? _espera;
  DateTime? _armadoEm;
  double _firmeza = 0;
  Timer? _telaSensor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _carregarFotos(sugerir: true);
    _iniciarCamera();
    _ligarSensores();
    _textoDitado = widget.alvo.texto;
    if (widget.aoDitar != null && !_modoVideo && Preferencias.instancia.lerBool('camera.ditar')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ligarDitado();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _sensores) {
      s.cancel();
    }
    _espera?.cancel();
    _fimClarao?.cancel();
    _fimFoco?.cancel();
    _fimZoom?.cancel();
    _telaSensor?.cancel();
    _sessaoDitado = null;
    unawaited(_ditado.parar().catchError((_) {}));
    final c = _controle;
    _controle = null;
    if (c != null) {
      // Solta a câmera por trás (a volta para o item não espera). Com vídeo
      // gravando (ex.: "voltar" do sistema), primeiro termina e guarda o vídeo.
      if (c.value.isRecordingVideo) {
        unawaited(_pararVideo(c).whenComplete(c.dispose));
      } else {
        _limiteVideo?.cancel();
        unawaited(c.dispose().catchError((_) {}));
      }
    } else {
      _limiteVideo?.cancel();
    }
    // Fotos ainda sendo gravadas seguem por trás; avisa quem abriu quando acabarem.
    final aviso = widget.aoGuardarPendentes;
    if (_naFila > 0 && aviso != null) unawaited(_fila.whenComplete(aviso));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    final c = _controle;
    if (estado == AppLifecycleState.inactive && c != null) {
      // A câmera precisa ser liberada quando o app sai da frente. Com vídeo
      // gravando, primeiro termina e guarda o vídeo; só então solta a câmera.
      _controle = null;
      _soltando = () async {
        if (c.value.isRecordingVideo) await _pararVideo(c);
        await c.dispose();
      }();
    } else if (estado == AppLifecycleState.resumed && c == null && _principal != null) {
      final ultra = _lente?.modo == ModoLente.cameraUltraWide ? _ultraWide : null;
      (_soltando ?? Future<void>.value()).whenComplete(() {
        if (mounted && _controle == null) _abrir(ultra ?? _principal!, _lente);
      });
    }
  }

  /// Câmera sendo liberada (app saiu da frente); reabrir espera terminar.
  Future<void>? _soltando;

  /// Avisos da tela de baixo (o do app inteiro): uma foto tremida que só fica
  /// pronta depois de a câmera fechar ainda é avisada na tela do item.
  ScaffoldMessengerState? _mensageiro;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mensageiro = ScaffoldMessenger.maybeOf(context);
  }

  void _ligarSensores() {
    try {
      _sensores.add(userAccelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
        final t = DateTime.now();
        _detector.aceleracao(e.x, e.y, e.z, t);
        _movimento.aceleracao(e.x, e.y, e.z, t);
      }, onError: (_) {}));
      _sensores.add(gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
        final t = DateTime.now();
        _detector.giro(e.x, e.y, e.z, t);
        _movimento.giro(e.x, e.y, e.z, t);
      }, onError: (_) {}));
      _sensores.add(accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
        final g = _orientacao.atualizar(e.x, e.y);
        if (g != _graus && mounted) setState(() => _graus = g);
      }, onError: (_) {}));
      _telaSensor = Timer.periodic(const Duration(milliseconds: 120), (_) {
        // Só redesenha enquanto espera firmar (a tela parada não gasta bateria em celular antigo).
        if (mounted && _estabilizador && !_modoVideo && _armadoEm != null) setState(() => _firmeza = _detector.firmeza());
      });
    } catch (_) {
      _estabilizador = false; // aparelho sem sensores: disparo normal
    }
  }

  Future<void> _carregarFotos({bool sugerir = false}) async {
    final fotos = await widget.servicos.banco.fotosDoItem(widget.alvo.itemId);
    if (!mounted) return;
    setState(() {
      _fotos = fotos;
      // Com disparos ainda na fila, a lista local já está à frente do banco.
      if (_naFila == 0) {
        _marcacoes
          ..clear()
          ..addAll(fotos.where((f) => !f.ehVideo).map((f) => f.marcacao));
      }
      if (sugerir) _marcacao = proximaMarcacao(_conferencia(), _marcacoes);
    });
  }

  Conferencia _conferencia() =>
      conferir(texto: widget.alvo.texto, marcacoes: _marcacoes, exigeCantos: widget.alvo.exigeCantos);

  int get _videos => _fotos.where((f) => f.ehVideo).length;

  Future<void> _iniciarCamera() async {
    try {
      final cameras = await _camerasDaSessao();
      final traseiras = cameras.where((c) => c.lensDirection == CameraLensDirection.back).toList();
      if (traseiras.isEmpty) throw CameraException('sem_camera', 'Nenhuma câmera traseira encontrada');
      // Detectado uma vez no aparelho (Camera2) e guardado: qual é a principal
      // e, se houver, a outra traseira mais aberta (no Android o nome = id da Camera2).
      _grande = await Aparelho.grandeAngular();
      CameraDescription? porId(String? id) => id == null ? null : traseiras.where((c) => c.name == id).firstOrNull;
      _principal = traseiras.where((c) => c.lensType == CameraLensType.wide).firstOrNull ??
          porId(_grande.idPrincipal) ??
          traseiras.first;
      _ultraWide = traseiras.where((c) => c.lensType == CameraLensType.ultraWide).firstOrNull ??
          (_grande.modo == ModoGrande.outraCamera ? porId(_grande.idCamera) : null);
      final chaveLentes = '${_principal!.name}|${_ultraWide?.name ?? ''}|$_modoVideo';
      final lembradas = _lentesDaSessao[chaveLentes];
      if (lembradas != null && lembradas.isNotEmpty) {
        // Reabertura: já sabe as lentes; abre direto na primeira (sem abrir a principal antes).
        _lentes = lembradas;
        if (widget.pedirGrandeAngular && !_temGrande(lembradas) && Platform.isAndroid) {
          if (mounted) Navigator.pop(context, 'celular');
          return;
        }
        final primeira = lembradas.first;
        await _abrir(primeira.modo == ModoLente.cameraUltraWide ? _ultraWide! : _principal!, primeira);
        if (mounted) setState(() => _lente = primeira);
        return;
      }
      await _abrir(_principal!, null);
      final c = _controle;
      if (c == null) return;
      double zoomMinimo = 1, zoomMaximo = 1;
      var zoomConhecido = false;
      try {
        zoomMinimo = await c.getMinZoomLevel();
        zoomMaximo = await c.getMaxZoomLevel();
        zoomConhecido = true;
      } on CameraException {
        // Sem informação de zoom: fica só no 1×.
      }
      _lentes = opcoesDeLente(
        temUltraWideSeparada: _ultraWide != null,
        zoomMinimo: zoomMinimo,
        zoomMaximo: zoomMaximo,
        rotuloGrande: _ultraWide != null ? _grande.rotulo : rotuloFator(zoomMinimo),
      );
      final temGrande = _temGrande(_lentes);
      if (zoomConhecido) _lentesDaSessao[chaveLentes] = _lentes;
      if (widget.pedirGrandeAngular && !temGrande && Platform.isAndroid) {
        // O aparelho disse que tinha, mas a câmera do app não alcança: daqui em
        // diante o 0,6× vai direto para a câmera do celular.
        await Aparelho.marcarSemGrandeAngular();
        _lentesDaSessao.clear();
        if (mounted) Navigator.pop(context, 'celular');
        return;
      }
      // Padrão da apostila: ângulo aberto → começa na grande-angular quando existir.
      await _trocarLente(_lentes.first);
    } on CameraException catch (e) {
      // A lista guardada pode estar velha (câmera sumiu/trocou): consulta de novo na próxima.
      _camerasDaSessao.esquecer();
      _lentesDaSessao.clear();
      if (mounted) setState(() => _erro = e.description ?? e.code);
    }
  }

  static bool _temGrande(List<OpcaoLente> lentes) =>
      lentes.isNotEmpty && (lentes.first.zoom < 1 || lentes.first.modo == ModoLente.cameraUltraWide);

  /// Foto: resolução alta, sem áudio. Vídeo: 720p já compactado (1 Mbps de
  /// vídeo + AAC 96 kbps, ~2 MB por 15 s), para não pesar na nuvem (egress,
  /// 30/10/2026); depois de gravar ganha faststart (ver [aplicarFaststart]).
  Future<void> _abrir(CameraDescription desc, OpcaoLente? lente) async {
    final antigo = _controle;
    _controle = null;
    if (mounted) setState(() {});
    await antigo?.dispose();
    final c = _modoVideo
        ? CameraController(desc, ResolutionPreset.high,
            enableAudio: true, videoBitrate: 1000000, audioBitrate: 96000, imageFormatGroup: ImageFormatGroup.jpeg)
        // Resolução no tamanho que o laudo grava (ver presetCaptura): nem maior, nem menor.
        : CameraController(desc, presetCaptura(Desempenho.instancia.nivel),
            enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
    try {
      await c.initialize();
      // A captura fica sempre "em pé"; a rotação real vem do sensor (ver _disparar).
      await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await c.setFlashMode(_flash.paraCamera(video: _modoVideo)).catchError((_) {});
      if (lente != null && lente.modo == ModoLente.zoom) await c.setZoomLevel(lente.zoom);
      _zoom = lente != null && lente.modo == ModoLente.zoom ? lente.zoom : 1;
      try {
        _zoomMin = await c.getMinZoomLevel();
        _zoomMax = math.min(await c.getMaxZoomLevel(), 10);
      } on CameraException {
        _zoomMin = _zoomMax = _zoom;
      }
      // Foco e exposição contínuos: o disparo nunca espera "travar" o foco.
      unawaited(c.setFocusMode(FocusMode.auto).catchError((_) {}));
      unawaited(c.setExposureMode(ExposureMode.auto).catchError((_) {}));
    } on CameraException catch (e) {
      await c.dispose();
      if (mounted) setState(() => _erro = e.description ?? e.code);
      return;
    }
    if (!mounted) return c.dispose();
    setState(() {
      _controle = c;
      _erro = null;
    });
  }

  Future<void> _trocarLente(OpcaoLente lente) async {
    if (_gravandoVideo) return;
    final precisa = lente.modo == ModoLente.cameraUltraWide ? _ultraWide! : _principal!;
    if (_controle?.description != precisa) {
      await _abrir(precisa, lente);
    } else if (lente.modo == ModoLente.zoom) {
      await _controle!.setZoomLevel(lente.zoom);
      _zoom = lente.zoom;
    }
    if (mounted) setState(() => _lente = lente);
  }

  Future<void> _trocarModo(bool video) async {
    if (video == _modoVideo) return;
    if (_gravandoVideo) await _pararVideo();
    // Modo vídeo usa o microfone: o ditado para (o vistoriador liga de novo ao voltar para foto).
    if (video && _ditando) await _pararDitado();
    if (!mounted) return;
    setState(() => _modoVideo = video);
    final ultra = _lente?.modo == ModoLente.cameraUltraWide ? _ultraWide : null;
    if (_principal != null) await _abrir(ultra ?? _principal!, _lente);
  }

  // ---------- Foto ----------

  /// Toque no disparador: com estabilizador, arma e espera o celular firmar
  /// (no máximo [esperaMaximaEstabilizador]); sem estabilizador, dispara na hora.
  void _tocarDisparador() {
    if (_modoVideo) {
      _gravandoVideo ? _pararVideo() : _gravarVideo();
      return;
    }
    if (!_estabilizador) {
      _disparar();
      return;
    }
    if (_armadoEm != null) return;
    HapticFeedback.selectionClick();
    setState(() => _armadoEm = DateTime.now());
    _espera = Timer.periodic(const Duration(milliseconds: 40), (t) {
      final agora = DateTime.now();
      if (deveDisparar(estavel: _detector.estavel(agora), esperando: agora.difference(_armadoEm!))) {
        t.cancel();
        setState(() => _armadoEm = null);
        _disparar();
      }
    });
  }

  /// Clarão branco curto + contador já somado: o vistoriador vê que tirou,
  /// antes mesmo de a câmera devolver o arquivo.
  void _piscar() {
    _fimClarao?.cancel();
    setState(() => _clarao = true);
    _fimClarao = Timer(const Duration(milliseconds: 90), () {
      if (mounted) setState(() => _clarao = false);
    });
  }

  Future<void> _disparar() async {
    final c = _controle;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isTakingPicture) {
      // Toque no meio de uma captura não se perde: sai logo em seguida.
      _disparoPendente = true;
      return;
    }
    HapticFeedback.lightImpact();
    final marcacao = _marcacao;
    final lente = _lente?.rotulo ?? '1';
    final graus = _graus;
    final quando = DateTime.now();
    // Movimento em volta do disparo, medido logo depois dele (não espera a fila).
    final movimento = Future<MovimentoDisparo?>.delayed(depoisDoDisparo, () => _movimento.noDisparo(quando));
    _piscar();
    setState(() {
      _naFila++;
      _marcacoes.add(marcacao);
      // Sugere a próxima marcação (próximo canto, depois o que o texto cita) —
      // o item continua o mesmo até o vistoriador tocar em "Próximo item".
      _marcacao = proximaMarcacao(_conferencia(), _marcacoes);
    });
    try {
      final arquivo = await c.takePicture();
      // Miniatura na hora, direto do arquivo cru (a definitiva chega da fila).
      if (mounted) setState(() => _ultimaCrua = arquivo.path);
      // Processa (gira, reduz, assinatura) e grava em fila, fora do caminho do próximo disparo.
      _fila = _fila.then((_) => _guardarFoto(arquivo.path, graus, marcacao, lente, quando, movimento));
    } on CameraException catch (e) {
      if (mounted) {
        setState(() {
          _marcacoes.removeLast();
          _naFila--;
        });
      }
      _avisar('Foto não tirada: ${e.description ?? e.code}');
    }
    if (_disparoPendente && mounted) {
      _disparoPendente = false;
      unawaited(_disparar());
    }
  }

  Future<void> _guardarFoto(String caminho, int graus, String? marcacao, String lente, DateTime quando,
      Future<MovimentoDisparo?> movimento) async {
    try {
      final proc = await processarFoto(caminho, rotacao: graus);
      // Foto preta (câmera tapada, no bolso) ou com mão/joinha na frente: nunca entra; o vistoriador tira de novo.
      final recusa = proc.recusa;
      if (recusa != null) {
        await _recusarFoto(caminho, marcacao, recusa);
        return;
      }
      // Foto tremida (nitidez baixa + celular mexendo no disparo) não entra na
      // vistoria nem na fila de envio: o vistoriador tira de novo.
      final itemId = widget.alvo.itemId;
      final medido = await movimento;
      final decisao =
          decidirTremida(nitidez: proc.nitidez, movimento: medido, recusadasSeguidas: tremidasSeguidas.de(itemId));
      if (decisao == DecisaoTremida.refazer ||
          (decisao == DecisaoTremida.perguntar && !await _perguntarSeMantem(proc))) {
        tremidasSeguidas.recusou(itemId);
        await _recusarTremida(caminho, marcacao, perguntou: decisao == DecisaoTremida.perguntar);
        return;
      }
      tremidasSeguidas.guardou(itemId);
      final foto = await widget.servicos.cofre.guardar(
        dados: proc.bytes,
        miniatura: proc.miniatura,
        hashPronto: proc.sha256,
        id: _uuid.v4(),
        vistoriaId: widget.alvo.vistoriaId,
        ambiente: widget.alvo.ambienteNome,
        item: widget.alvo.itemNome,
        itemId: widget.alvo.itemId,
        lente: lente,
        capturadaEm: quando,
        marcacao: marcacao,
        assinatura: proc.hash == 0 ? null : proc.hash,
        nitidez: proc.nitidez,
      );
      // A foto nova entra na lista da tela sem reler o banco.
      if (mounted) {
        setState(() {
          _fotos = acrescentarFoto(_fotos, foto);
          if (_ultimaCrua == caminho) _ultimaCrua = null;
        });
      }
      File(caminho).delete().ignore(); // temporário da câmera: se falhar, o sistema limpa
      // Pouca nitidez sem certeza de que tremeu (mexeu um pouco): só avisa. Sem
      // sensor, como antes, só no celular lento (parede lisa daria aviso sempre).
      if (decisao == DecisaoTremida.avisar && (medido != null || Desempenho.instancia.nivel == Nivel.lento)) {
        _avisar('A foto pode ter saído tremida. Se quiser, tire outra.');
      }
      _agruparPorTras(foto);
    } catch (e) {
      _avisar('Falha ao salvar foto: $e');
      if (mounted && _ultimaCrua == caminho) setState(() => _ultimaCrua = null);
    } finally {
      if (mounted) setState(() => _naFila--);
      _talvezRecarregar();
    }
  }

  /// Foto recusada (preta, mão na frente): some da tela e do celular; aviso que trava até "Tirar de novo".
  Future<void> _recusarFoto(String caminho, String? marcacao, RecusaFoto recusa) async {
    File(caminho).delete().ignore();
    if (!mounted) {
      _mensageiro
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text('${recusa.mensagem} A última foto de ${widget.alvo.itemNome} não foi guardada.'),
            duration: const Duration(seconds: 6)));
      return;
    }
    setState(() {
      _marcacoes.remove(marcacao);
      if (marcacao != null) _marcacao = marcacao;
      if (_ultimaCrua == caminho) _ultimaCrua = null;
    });
    HapticFeedback.heavyImpact();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.no_photography_rounded, color: CoresRenova.laranja, size: 40),
        title: Text(recusa.titulo),
        content: Text('${recusa.mensagem}\n\nEsta foto não foi guardada.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tirar de novo'))],
      ),
    );
  }

  /// Foto tremida recusada: some da tela (contador, marcação) e do celular, e
  /// o vistoriador vê o aviso que trava até tocar em "Tirar de novo". Com a
  /// câmera já fechada, avisa na tela do item.
  Future<void> _recusarTremida(String caminho, String? marcacao, {required bool perguntou}) async {
    File(caminho).delete().ignore();
    if (!mounted) {
      _mensageiro
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text('$mensagemFotoTremida A última foto de ${widget.alvo.itemNome} não foi guardada.'),
            duration: const Duration(seconds: 6)));
      return;
    }
    final ligouEstabilizador = !_estabilizador;
    setState(() {
      _marcacoes.remove(marcacao);
      // A próxima foto volta a ser a recusada (ex.: o mesmo canto).
      if (marcacao != null) _marcacao = marcacao;
      if (_ultimaCrua == caminho) _ultimaCrua = null;
      // Tremeu: daqui em diante a câmera espera o celular firmar para disparar.
      _estabilizador = true;
    });
    HapticFeedback.heavyImpact();
    // Na segunda vez o vistoriador já escolheu "Tirar de novo" no aviso.
    if (perguntou) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.blur_on_rounded, color: CoresRenova.laranja, size: 40),
        title: const Text(mensagemFotoTremida),
        content: Text('Esta foto não foi guardada.'
            '${ligouEstabilizador ? '\n\nO "Esperar firmar" foi ligado: a foto sai quando o celular parar.' : ''}'),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tirar de novo')),
        ],
      ),
    );
  }

  /// Tremida de novo no mesmo item: pode ser uma superfície lisa de verdade
  /// (parede, teto). Verdadeiro = manter a foto. Câmera fechada = não guarda.
  Future<bool> _perguntarSeMantem(FotoProcessada proc) async {
    if (!mounted) return false;
    final miniatura = proc.miniatura;
    final manter = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.blur_on_rounded, color: CoresRenova.laranja, size: 40),
        title: const Text('Foto tremida de novo'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          // A foto em questão (miniatura já de pé), para o vistoriador julgar.
          // Só a altura: o diálogo mede a largura pelo conteúdo.
          if (miniatura != null) ...[
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(miniatura, height: 160, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
            ),
            const SizedBox(height: 12),
          ],
          const Text('Tire de novo com o celular parado. Se for parede ou teto liso, sem detalhes, '
              'pode manter assim mesmo.'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Manter assim mesmo')),
          FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Tirar de novo')),
        ],
      ),
    );
    return manter == true;
  }

  /// Repetidas: o banco compara com as anteriores, então é uma por vez — mas
  /// numa fila própria, sem atrasar a gravação da próxima foto.
  void _agruparPorTras(FotoSalva foto) {
    _agrupando++;
    _agrupamento = _agrupamento.then((_) async {
      try {
        final grupo = await widget.servicos.banco.agruparRepetida(foto);
        if (grupo > 1) _avisar('Foto repetida: juntei com as iguais (grupo de $grupo). O laudo usa a mais nítida.');
      } catch (_) {
        // Sem agrupar, a foto continua guardada; o agrupamento não é essencial.
      } finally {
        _agrupando--;
        _talvezRecarregar();
      }
    });
  }

  /// Relê do banco uma vez só, quando a fila e o agrupamento esvaziam
  /// (atualiza os grupos de repetidas na lista).
  void _talvezRecarregar() {
    if (_naFila == 0 && _agrupando == 0 && mounted) _carregarFotos();
  }

  /// Toque no visor: foco e exposição naquele ponto, sem esperar a câmera.
  void _focarEm(Offset local, Size area) {
    final c = _controle;
    if (c == null || !c.value.isInitialized || _modoVideo && _gravandoVideo) return;
    final ponto = Offset(
      (local.dx / area.width).clamp(0.0, 1.0),
      (local.dy / area.height).clamp(0.0, 1.0),
    );
    if (c.value.focusPointSupported) unawaited(c.setFocusPoint(ponto).catchError((_) {}));
    if (c.value.exposurePointSupported) unawaited(c.setExposurePoint(ponto).catchError((_) {}));
    _fimFoco?.cancel();
    setState(() => _pontoFoco = local);
    _fimFoco = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _pontoFoco = null);
    });
  }

  /// Pinça com dois dedos: zoom contínuo entre os limites da câmera aberta.
  void _pinca(double escala, int dedos) {
    final c = _controle;
    if (dedos < 2 || c == null || !c.value.isInitialized || _zoomMax <= _zoomMin) return;
    final z = (_zoomNoInicio * escala).clamp(_zoomMin, _zoomMax);
    if ((z - _zoom).abs() < 0.03) return; // poucas chamadas: leve em celular antigo
    _zoom = z;
    unawaited(c.setZoomLevel(z).catchError((_) {}));
    _fimZoom?.cancel();
    setState(() => _zoomAoVivo = z);
  }

  void _fimPinca() {
    _fimZoom?.cancel();
    _fimZoom = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _zoomAoVivo = null);
    });
  }

  Future<void> _alternarFlash() async {
    setState(() => _flash = _flash.proximo);
    HapticFeedback.selectionClick();
    await _controle?.setFlashMode(_flash.paraCamera(video: _modoVideo)).catchError((_) {});
  }

  void _alternarGrade() {
    setState(() => _grade = !_grade);
    Preferencias.instancia.gravarBool('camera.grade', _grade);
  }

  // ---------- Ditado ----------

  Future<void> _alternarDitado() async {
    if (_ditando) {
      Preferencias.instancia.gravarBool('camera.ditar', false);
      await _pararDitado();
      return;
    }
    Preferencias.instancia.gravarBool('camera.ditar', true);
    await _ligarDitado();
  }

  /// Liga o microfone: o que for falado entra no fim do texto do item (nada é apagado).
  Future<void> _ligarDitado() async {
    final aoDitar = widget.aoDitar;
    if (aoDitar == null || _ditando || _gravandoVideo) return;
    final base = _textoDitado;
    final sessao = _sessaoDitado = SessaoDitado(base, base.length);
    setState(() => _ditando = true);
    final ok = await _ditado.iniciar(
      aoResultado: (trecho, palavras) {
        if (!mounted || _sessaoDitado != sessao) return;
        sessao.resultado(trecho, palavras);
        if (sessao.texto == _textoDitado) return;
        setState(() => _textoDitado = sessao.texto);
        aoDitar(sessao.texto);
      },
      aoParar: () {
        if (_sessaoDitado == sessao) _sessaoDitado = null;
        if (mounted) setState(() => _ditando = false);
      },
    );
    if (!ok) {
      _sessaoDitado = null;
      if (mounted) setState(() => _ditando = false);
      _avisar('Reconhecimento de voz indisponível. Permita o microfone ou dite no card do item.');
    }
  }

  Future<void> _pararDitado() async {
    _sessaoDitado = null;
    if (mounted) setState(() => _ditando = false);
    await _ditado.parar();
  }

  // ---------- Vídeo ----------

  DeviceOrientation get _orientacaoAparelho => switch (_graus) {
        90 => DeviceOrientation.landscapeRight,
        180 => DeviceOrientation.portraitDown,
        270 => DeviceOrientation.landscapeLeft,
        _ => DeviceOrientation.portraitUp,
      };

  Future<void> _gravarVideo() async {
    final c = _controle;
    if (c == null || !c.value.isInitialized || c.value.isRecordingVideo) return;
    if (_videos >= maxVideosPorItem) {
      _avisar('Limite de $maxVideosPorItem vídeos por item. Exclua um para gravar outro.');
      return;
    }
    // O vídeo grava o som: o ditado pausa e volta quando o vídeo termina.
    final voltarDitado = _ditando;
    if (voltarDitado) await _pararDitado();
    _ditadoAposVideo = voltarDitado;
    try {
      await c.lockCaptureOrientation(_orientacaoAparelho);
      await c.startVideoRecording();
      HapticFeedback.mediumImpact();
      setState(() {
        _gravandoVideo = true;
        _pausadoVideo = false;
        _inicioVideo = DateTime.now();
        _acumuladoVideo = Duration.zero;
        _retomadoEm = _inicioVideo;
      });
      _limiteVideo = Timer.periodic(const Duration(milliseconds: 250), (t) {
        if (!mounted) return;
        if (_decorridoVideo >= duracaoMaxVideo) {
          t.cancel();
          _pararVideo();
        } else {
          setState(() {});
        }
      });
    } on CameraException catch (e) {
      _avisar('Vídeo não iniciado: ${e.description ?? e.code}');
    }
  }

  /// Pausa ou continua a gravação sem perder o que já foi gravado.
  Future<void> _pausarOuContinuar() async {
    final c = _controle;
    if (c == null || !c.value.isRecordingVideo || _paradaEmCurso) return;
    try {
      if (_pausadoVideo) {
        await c.resumeVideoRecording();
        _retomadoEm = DateTime.now();
        if (mounted) setState(() => _pausadoVideo = false);
      } else {
        await c.pauseVideoRecording();
        _acumuladoVideo = _decorridoVideo;
        _retomadoEm = null;
        if (mounted) setState(() => _pausadoVideo = true);
      }
      HapticFeedback.selectionClick();
    } on CameraException catch (e) {
      _avisar('Não foi possível ${_pausadoVideo ? 'continuar' : 'pausar'} o vídeo: ${e.description ?? e.code}');
    }
  }

  /// "Zerar": para a gravação e joga fora, sem guardar. O vistoriador grava de novo na hora.
  Future<void> _descartarVideo() async {
    final c = _controle;
    if (c == null || _paradaEmCurso) return;
    _paradaEmCurso = true;
    _limiteVideo?.cancel();
    try {
      if (c.value.isRecordingVideo) {
        final arquivo = await c.stopVideoRecording().timeout(const Duration(seconds: 12));
        unawaited(File(arquivo.path).delete().catchError((_) => File(arquivo.path)));
      }
      HapticFeedback.mediumImpact();
      _avisar('Vídeo descartado.');
    } on TimeoutException {
      _avisar('A câmera demorou a responder. Reiniciando…');
      await _reiniciarCamera();
    } catch (_) {
      // Já não estava gravando: segue como descartado.
    } finally {
      _paradaEmCurso = false;
      _zerarEstadoVideo();
    }
  }

  void _zerarEstadoVideo() {
    _pausadoVideo = false;
    _acumuladoVideo = Duration.zero;
    _retomadoEm = null;
    if (mounted) setState(() => _gravandoVideo = false);
  }

  /// Câmera que parou de responder: solta e abre de novo (a gravação em curso se perde).
  Future<void> _reiniciarCamera() async {
    final antigo = _controle;
    _controle = null;
    if (mounted) setState(() {});
    unawaited(antigo?.dispose().catchError((_) {}));
    if (_principal != null && mounted) {
      final ultra = _lente?.modo == ModoLente.cameraUltraWide ? _ultraWide : null;
      await _abrir(ultra ?? _principal!, _lente);
    }
  }

  /// Próximo item, Pronto, Fechar ou Foto durante a gravação: termina e guarda o vídeo na hora e segue.
  Future<void> _terminarEDepois(VoidCallback seguir) async {
    if (_gravandoVideo) await _pararVideo();
    if (mounted) seguir();
  }

  Future<void> _pararVideo([CameraController? controle]) async {
    final c = controle ?? _controle;
    if (_paradaEmCurso && controle == null) return;
    _limiteVideo?.cancel();
    if (c == null || !c.value.isRecordingVideo) {
      _zerarEstadoVideo();
      return;
    }
    _paradaEmCurso = true;
    final duracao = _decorridoVideo;
    try {
      final arquivo = await c.stopVideoRecording().timeout(const Duration(seconds: 12));
      HapticFeedback.mediumImpact();
      _zerarEstadoVideo();
      _paradaEmCurso = false;
      if (_ditadoAposVideo && mounted && !_modoVideo) {
        _ditadoAposVideo = false;
        unawaited(_ligarDitado());
      }
      // índice (moov) no começo: o painel e o laudo tocam sem buscar o fim do arquivo. Falhou: fica como gravou.
      await aplicarFaststart(arquivo.path);
      // Guarda antes de qualquer outra coisa na câmera (que pode estar sendo solta).
      await widget.servicos.cofre.guardar(
        origem: File(arquivo.path),
        id: _uuid.v4(),
        vistoriaId: widget.alvo.vistoriaId,
        ambiente: widget.alvo.ambienteNome,
        item: widget.alvo.itemNome,
        itemId: widget.alvo.itemId,
        lente: _lente?.rotulo ?? '1',
        midia: 'video',
        duracaoMs: duracao.inMilliseconds,
      );
      if (controle == null) {
        try {
          await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
        } catch (_) {}
      }
      if (mounted) await _carregarFotos();
    } on TimeoutException {
      _paradaEmCurso = false;
      _zerarEstadoVideo();
      _avisar('A câmera travou ao parar o vídeo. Reiniciando; grave de novo.');
      if (controle == null) await _reiniciarCamera();
    } on CameraException catch (e) {
      _paradaEmCurso = false;
      _zerarEstadoVideo();
      _avisar('Falha ao gravar vídeo: ${e.description ?? e.code}');
    } catch (e, pilha) {
      // Falha ao guardar no celular (disco cheio etc.): avisa e registra, nunca em silêncio.
      _paradaEmCurso = false;
      _zerarEstadoVideo();
      RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
      _avisar('O vídeo não foi guardado: $e');
    }
  }

  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  Future<void> _escolherMarcacao() async {
    final escolha = await escolherMarcacao(context,
        texto: widget.alvo.texto, exigeCantos: widget.alvo.exigeCantos, atual: _marcacao);
    if (escolha != null) setState(() => _marcacao = escolha.valor);
  }

  void _verFotos() {
    Navigator.push(context, MaterialPageRoute(
            builder: (_) => VisualizadorFotosPage(servicos: widget.servicos, fotos: _fotos, inicial: _fotos.length - 1)))
        .then((_) => _carregarFotos());
  }

  /// Foto da entrada por cima da prévia (saída): qual delas e se está à mostra.
  int _ref = 0;
  bool _fantasma = true;

  /// Prévia da câmera preenchendo a tela inteira (corta as bordas, como a câmera do celular). Na saída, com a foto
  /// da ENTRADA do item por cima, meio transparente, para repetir o mesmo ângulo (toque: próxima; segurar: esconde).
  Widget? _previa() {
    final c = _controle;
    if (c == null || !c.value.isInitialized) return null;
    final previa = FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: c.value.previewSize?.height ?? 1,
        height: c.value.previewSize?.width ?? 1,
        child: CameraPreview(c),
      ),
    );
    final refs = widget.alvo.referencias;
    if (refs.isEmpty) return previa;
    final i = _ref % refs.length;
    return Stack(fit: StackFit.expand, children: [
      previa,
      if (_fantasma)
        IgnorePointer(
          child: Opacity(opacity: 0.38, child: Image.file(File(refs[i]), fit: BoxFit.cover, gaplessPlayback: true)),
        ),
      Align(
        alignment: const Alignment(0, -0.62),
        child: GestureDetector(
          onTap: () => setState(() {
            if (!_fantasma) {
              _fantasma = true;
            } else {
              _ref = (_ref + 1) % refs.length;
            }
          }),
          onLongPress: () => setState(() => _fantasma = !_fantasma),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(20)),
            child: Text(
              _fantasma
                  ? 'MESMO ÂNGULO DA ENTRADA · ${i + 1}/${refs.length}${refs.length > 1 ? ' · toque: próxima' : ''} · segure: esconder'
                  : 'Mostrar a foto da entrada',
              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget? _miniatura() {
    final ultima = _fotos.where((f) => !f.ehVideo).lastOrNull;
    final definitiva = ultima == null
        ? null
        : Image.file(File(ultima.miniatura), fit: BoxFit.cover, cacheWidth: 200, gaplessPlayback: true);
    if (_ultimaCrua == null) return definitiva;
    // Cru da câmera, decodificado já pequeno (fora da thread de UI).
    return Image.file(File(_ultimaCrua!),
        fit: BoxFit.cover,
        cacheWidth: 160,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => definitiva ?? const Icon(Icons.photo_rounded, color: Colors.white38));
  }

  /// Já abriu a câmera e não há grande-angular aqui (só Android tem a câmera do celular).
  bool get _semGrande =>
      Platform.isAndroid &&
      _lentes.isNotEmpty &&
      !_lentes.any((l) => l.modo == ModoLente.cameraUltraWide || l.zoom < 1);

  @override
  Widget build(BuildContext context) {
    final conf = _conferencia();
    final cantos = widget.alvo.exigeCantos;
    return Scaffold(
      backgroundColor: Colors.black,
      body: TelaCamera(
        visor: _previa(),
        falhou: _erro != null,
        aoTentarDeNovo: () {
          setState(() => _erro = null);
          _iniciarCamera();
        },
        itemNome: widget.alvo.itemNome,
        dica: cantos && !_modoVideo ? 'Fotos em X: ${conf.cantosFeitos}/$cantosPorItem' : null,
        proximaFoto: _marcacao ?? 'detalhe / extra',
        faltas: conf.faltamFotos.map((f) => 'falta: $f').join(' · '),
        modoVideo: _modoVideo,
        gravandoVideo: _gravandoVideo,
        tempoVideo: _inicioVideo == null ? null : _decorridoVideo,
        pausado: _pausadoVideo,
        aoPausar: _pausarOuContinuar,
        aoDescartar: _descartarVideo,
        duracaoMaxima: duracaoMaxVideo,
        temProximo: widget.temProximo,
        armado: _armadoEm != null,
        firmeza: _firmeza,
        estabilizador: _estabilizador,
        grade: _grade,
        ditando: widget.aoDitar == null ? null : _ditando,
        ditadoTexto: _textoDitado,
        aoDitar: _alternarDitado,
        flash: _flash,
        cantosFeitos: cantos ? {for (var n = 1; n <= cantosPorItem; n++) if (_marcacoes.contains(marcacaoCanto(n))) n} : null,
        lentes: _lentes,
        lente: _lente,
        grandePeloCelular: _semGrande,
        zoomAoVivo: _zoomAoVivo,
        fotos: _marcacoes.length,
        miniatura: _miniatura(),
        processando: _naFila > 0,
        pontoFoco: _pontoFoco,
        clarao: _clarao,
        graus: _graus,
        aoFechar: () => _terminarEDepois(() => Navigator.pop(context)),
        aoPronto: () => _terminarEDepois(() => Navigator.pop(context)),
        aoProximo: () => _terminarEDepois(() => Navigator.pop(context, 'proximo')),
        aoDisparar: _tocarDisparador,
        aoFlash: _alternarFlash,
        aoGrade: _alternarGrade,
        aoEstabilizador: () {
          if (Desempenho.instancia.muitoFraco && _estabilizador) {
            _avisar('Neste celular o estabilizador fica ligado para as fotos saírem nítidas.');
            return;
          }
          setState(() => _estabilizador = !_estabilizador);
        },
        aoTrocarModo: _trocarModo,
        aoLente: _trocarLente,
        aoGrandePeloCelular: () => Navigator.pop(context, 'celular'),
        aoMiniatura: _fotos.isEmpty ? null : _verFotos,
        aoMarcacao: _escolherMarcacao,
        aoTocarVisor: _focarEm,
        aoPincaInicio: () => _zoomNoInicio = _zoom,
        aoPinca: _pinca,
        aoPincaFim: _fimPinca,
      ),
    );
  }
}
