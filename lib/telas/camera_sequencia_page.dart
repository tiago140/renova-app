import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';

import '../dados/escolha_camera.dart';
import '../dados/cofre_fotos.dart';
import '../dados/desempenho.dart';
import '../dados/ditado_app.dart';
import '../dados/faststart.dart';
import '../dados/fila_fotos.dart';
import '../dados/galeria_camera.dart';
import '../dados/preferencias.dart';
import '../dados/processador_foto.dart';
import '../dados/relatorio_erros.dart';
import '../dados/retorno_camera.dart';
import '../dados/telemetria.dart';
import '../dominio/conferencia.dart';
import '../dominio/foto_refeita.dart';
import '../dominio/lentes.dart';
import '../dominio/orientacao.dart';
import '../dominio/rajada.dart';
import '../dominio/tremida.dart';
import '../dominio/vez_da_camera.dart';
import '../main.dart';
import '../tema.dart';
import 'fotos_item_page.dart';
import 'marcacao_sheet.dart';
import 'visor_camera.dart';
import 'visor_pdf.dart';
import 'visualizador_fotos_page.dart';

part 'camera_tela.dart';

const maxVideosPorItem = 3;
const duracaoMaxVideo = Duration(seconds: 20); // Tiago, 24/12/2026 (antes 15 s)

/// Câmeras do aparelho, consultadas uma vez por sessão do app (reabrir a
/// câmera não pergunta de novo ao sistema). Lista vazia não fica guardada.
final _camerasDaSessao = UmaVezPorSessao<List<CameraDescription>>(availableCameras, valido: (l) => l.isNotEmpty);

/// Abrir e soltar câmera, de qualquer tela, sempre em fila (ver [VezDaCamera]).
final _vezDaCamera = VezDaCamera();

/// Solta a câmera sem nunca lançar nem travar a fila.
Future<void> _soltarCamera(CameraController? c) async {
  if (c == null) return;
  try {
    // Câmera que nem chegou a abrir: soltar dá "releaseFlutterSurfaceTexture" no CameraX. Não é perda de nada.
    await c.dispose().timeout(const Duration(seconds: 4));
  } catch (_) {}
}

/// Zoom mínimo e máximo já medidos, por par de câmeras (principal|grande-angular). Fica guardado no celular: a
/// câmera abre direto na lente certa, sem abrir a principal antes só para medir.
String _chaveZoom(String par) => 'camera.zoom.$par';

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
}) async {
  final navegador = Navigator.of(context);
  // Onde o celular permite, "Fotografar" já abre a câmera dele, sem passar pela do app (Tiago, 24/12/2026). Vídeo
  // continua na do app: é ela que limita a 20 segundos e guarda o som.
  if (!comecarEmVideo && await EscolhaCamera.instancia.decidir() == CameraEscolhida.celular) {
    if (!navegador.mounted) return null;
    return navegador.push<String>(PageRouteBuilder(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => FotosItemPage(
            servicos: servicos,
            alvo: alvo,
            temProximo: temProximo,
            abrirCameraDoCelular: true,
            voltarAoItem: true,
            aoGuardarPendentes: aoGuardarPendentes)));
  }
  if (!navegador.mounted) return null;
  // O ditado é do app inteiro (DitadoApp): segue da câmera do app para a câmera do celular sem parar.
  final r = await navegador.push<String>(PageRouteBuilder(
    opaque: true,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => CameraSequenciaPage(
        servicos: servicos,
        alvo: alvo,
        temProximo: temProximo,
        comecarEmVideo: comecarEmVideo,
        aoGuardarPendentes: aoGuardarPendentes),
  ));
  if (r != 'celular' || !navegador.mounted) return r;
  return navegador.push<String>(MaterialPageRoute(
      builder: (_) => FotosItemPage(servicos: servicos, alvo: alvo, temProximo: temProximo, abrirCameraDoCelular: true)));
}

/// Câmera em sequência do item: fica aberta, 1 toque = 1 foto, sem "Usar Foto".
/// A tela não gira; a foto é gravada na posição em que o celular estava.
/// Orienta as fotos em X e o que o texto cita, mas deixa tirar quantas fotos
/// quiser e nunca troca de item sozinha. Modo vídeo: até 3 de 20 s por item.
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

  const CameraSequenciaPage(
      {super.key,
      required this.servicos,
      required this.alvo,
      this.temProximo = false,
      this.comecarEmVideo = false,
      this.pedirGrandeAngular = false,
      this.aoGuardarPendentes});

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
  /// Desde 20/12/2026 é o ditado do app inteiro (DitadoApp): não para ao fechar a câmera, só com 5 s de
  /// silêncio, e volta sozinho na próxima foto.
  bool get _ditando => DitadoApp.instancia.ouvindoPara(widget.alvo.itemId);
  String get _textoDitado => DitadoApp.instancia.textoDe(widget.alvo.itemId);
  void _aoMudarDitado() {
    if (!mounted) return;
    final aviso = DitadoApp.instancia.aviso;
    if (aviso != null) {
      DitadoApp.instancia.aviso = null;
      _avisar(aviso);
    }
    setState(() {});
  }

  // Zoom por pinça (limites da câmera aberta).
  double _zoom = 1, _zoomMin = 1, _zoomMax = 1, _zoomNoInicio = 1;
  double? _zoomAoVivo;
  Timer? _fimZoom;

  List<FotoSalva> _fotos = const [];
  final List<String?> _marcacoes = [];
  String? _marcacao;

  /// Fila de preparo em segundo plano (gira, reduz, miniatura, cofre, repetidas).
  /// Vive fora desta tela: fotos que ainda estão sendo preparadas terminam
  /// mesmo com a câmera fechada e retomam na próxima abertura do app.
  FilaFotos get _fila => widget.servicos.fila;

  /// Fotos tiradas AQUI e ainda sem a versão final na grade (contador do visor).
  int _naFila = 0;

  /// Toques no disparador guardados enquanto a câmera devolve a foto anterior
  /// (rajada): cada um vira uma foto, nenhum se perde (ver [cabeMaisUmDisparo]).
  int _disparosGuardados = 0;

  /// Quando saiu a última foto: dentro de [janelaRajada] o disparo é imediato.
  DateTime? _ultimoDisparo;

  /// O que a fila avisava antes de esta tela abrir (devolvido no dispose, e só
  /// se ninguém tiver assumido no lugar desta tela enquanto isso).
  void Function(String aviso)? _avisoDeAntes;
  void Function(PedidoFoto pedido, FotoSalva? foto, FimDaFoto fim)? _terminoDeAntes;
  void Function()? _mudancaDeAntes;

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
    // Enquanto a câmera está aberta, os avisos e as fotos prontas da fila
    // aparecem aqui; ao fechar, voltam para quem cuidava antes (o app).
    _avisoDeAntes = _fila.aoAvisar;
    _terminoDeAntes = _fila.aoTerminar;
    _mudancaDeAntes = _fila.aoMudar;
    _fila.aoAvisar = _avisoDaFila;
    _fila.aoTerminar = _aoTerminarFoto;
    _fila.aoMudar = _redesenharPelaFila;
    _fila.aoSairSemImagem = _refazerSePuder;
    DitadoApp.instancia.addListener(_aoMudarDitado);
    // Sem a tela do item por baixo (grade de fotos, medidor): o ditado grava direto no item.
    unawaited(DitadoApp.garantirDestino(widget.servicos.banco, widget.alvo.itemId));
    // Na câmera do app o microfone só liga com o toque (Tiago, 24/12/2026).
    // Com esta câmera aberta, a galeria espera: o pedido do sistema para apagar tiraria a câmera da frente.
    GaleriaCamera.cameraDoAppAberta++;
    VisorPdf.entrouTelaCheia();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _desligarSensores();
    _espera?.cancel();
    _fimClarao?.cancel();
    _fimFoco?.cancel();
    _fimZoom?.cancel();
    // O ditado NÃO para ao fechar a câmera (regra do Tiago): segue no item e para só com 5 s de silêncio.
    DitadoApp.instancia.removeListener(_aoMudarDitado);
    DitadoApp.instancia.cancelarPausaDeVideo();
    final c = _controle;
    _controle = null;
    _limiteVideo?.cancel();
    _fimCongelado?.cancel();
    _congelado?.dispose();
    _congelado = null;
    // Solta a câmera por trás (a volta para o item não espera). Foto a caminho e vídeo gravando (ex.: "voltar" do
    // sistema) terminam e são guardados antes; a próxima câmera só abre depois desta soltar.
    if (c != null) unawaited(_vezDaCamera.fazer(() => _terminarESoltar(c)));
    GaleriaCamera.cameraDoAppAberta--;
    VisorPdf.saiuTelaCheia();
    final banco = widget.servicos.banco;
    Future<void>.delayed(const Duration(seconds: 2), () => GaleriaCamera.varrer(banco));
    // Devolve os avisos da fila a quem cuidava antes (o app mostra na tela do
    // item). Se outra câmera já assumiu, não mexe no que é dela.
    if (_fila.aoAvisar == _avisoDaFila) _fila.aoAvisar = _avisoDeAntes;
    if (_fila.aoTerminar == _aoTerminarFoto) _fila.aoTerminar = _terminoDeAntes;
    if (_fila.aoMudar == _redesenharPelaFila) _fila.aoMudar = _mudancaDeAntes;
    if (_fila.aoSairSemImagem == _refazerSePuder) _fila.aoSairSemImagem = null;
    // Fotos ainda sendo preparadas seguem por trás; avisa quem abriu quando acabarem.
    final aviso = widget.aoGuardarPendentes;
    if (_fila.ocupada && aviso != null) unawaited(_fila.aoEsvaziar().then((_) => aviso()));
    super.dispose();
  }

  /// Termina o que está em curso nesta câmera (foto a caminho, vídeo começando ou gravando) e só então solta.
  Future<void> _terminarESoltar(CameraController c) async {
    try {
      await _fotoEmCurso?.future.timeout(const Duration(seconds: 5));
    } catch (_) {}
    try {
      await _inicioEmCurso?.timeout(const Duration(seconds: 5));
      await _paradaVideo?.timeout(const Duration(seconds: 15));
      if (c.value.isRecordingVideo) await _pararVideo(c);
    } catch (_) {}
    await _soltarCamera(c);
  }

  /// A câmera foi solta porque o app saiu da tela: reabre na volta.
  bool _soltaPorSair = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Fora da tela o celular não precisa ler movimento (o serviço do expediente manteria os sensores ligados).
    if (estado == AppLifecycleState.hidden || estado == AppLifecycleState.paused) _desligarSensores();
    if (estado == AppLifecycleState.resumed && _sensores.isEmpty) _ligarSensores();
    final c = _controle;
    // Só perdeu o foco (barra de notificações, janela do sistema): a câmera fica aberta. Antes ela fechava e
    // reabria a cada vez. Com vídeo gravando, termina e guarda.
    if (estado == AppLifecycleState.inactive && c != null && c.value.isRecordingVideo) {
      unawaited(_pararVideo());
      return;
    }
    if ((estado == AppLifecycleState.hidden || estado == AppLifecycleState.paused) && c != null) {
      _controle = null;
      _soltaPorSair = true;
      if (mounted) setState(() {});
      unawaited(_vezDaCamera.fazer(() => _terminarESoltar(c)));
    } else if (estado == AppLifecycleState.resumed && _soltaPorSair && _principal != null) {
      _soltaPorSair = false;
      if (_controle == null && !_abrindo) unawaited(_abrir(_cameraDa(_lente), _lente));
    }
  }

  CameraDescription _cameraDa(OpcaoLente? lente) =>
      lente?.modo == ModoLente.cameraUltraWide && _ultraWide != null ? _ultraWide! : _principal!;

  /// Avisos da tela de baixo (o do app inteiro): uma foto tremida que só fica
  /// pronta depois de a câmera fechar ainda é avisada na tela do item.
  ScaffoldMessengerState? _mensageiro;

  /// Com outra tela por cima (ver as fotos, escolher a marcação) o celular pode estar apontado para qualquer lado.
  ModalRoute<Object?>? _rota;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mensageiro = ScaffoldMessenger.maybeOf(context);
    _rota = ModalRoute.of(context);
  }

  void _desligarSensores() {
    for (final s in _sensores) {
      s.cancel();
    }
    _sensores.clear();
    _telaSensor?.cancel();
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
      final chaveZoom = _chaveZoom('${_principal!.name}|${_ultraWide?.name ?? ''}');
      final medido = zoomGuardado(Preferencias.instancia.lerTexto(chaveZoom));
      if (medido != null) {
        final lembradas = opcoesDeLente(
          temUltraWideSeparada: _ultraWide != null,
          zoomMinimo: medido.minimo,
          zoomMaximo: medido.maximo,
          rotuloGrande: _ultraWide != null ? _grande.rotulo : rotuloFator(medido.minimo),
        );
        // Já sabe as lentes deste celular; abre direto na primeira (sem abrir a principal antes).
        _lentes = lembradas;
        if (widget.pedirGrandeAngular && !_temGrande(lembradas) && Platform.isAndroid) {
          if (mounted) Navigator.pop(context, 'celular');
          return;
        }
        final primeira = lembradas.first;
        await _abrir(_cameraDa(primeira), primeira);
        // Não abriu: mede de novo na próxima (a informação guardada pode estar velha).
        if (_erro != null) unawaited(Preferencias.instancia.remover(chaveZoom));
        _talvezAvisarSemGrande();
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
      if (zoomConhecido) Preferencias.instancia.gravarTexto(chaveZoom, zoomParaGuardar(zoomMinimo, zoomMaximo));
      // Quais modelos liberam a 0,5 para outros apps (uma vez por abertura do app e combinação de lentes).
      final previa = c.value.previewSize;
      Telemetria.instancia.anotar('camera_lentes', vistoria: widget.alvo.vistoriaId, extra: {
        'zoom_min': zoomMinimo,
        'zoom_max': zoomMaximo,
        'zoom_conhecido': zoomConhecido,
        'traseiras': traseiras.length,
        'ultra_separada': _ultraWide != null,
        'libera_05': temGrande,
        'grande_modo': _grande.modo.name,
        if (previa != null) 'previa': '${previa.width.round()}x${previa.height.round()}',
      });
      if (widget.pedirGrandeAngular && !temGrande && Platform.isAndroid) {
        // O aparelho disse que tinha, mas a câmera do app não alcança: daqui em
        // diante o 0,6× vai direto para a câmera do celular.
        await Aparelho.marcarSemGrandeAngular();
        if (mounted) Navigator.pop(context, 'celular');
        return;
      }
      // Padrão da apostila: ângulo aberto → começa na grande-angular quando existir.
      await _trocarLente(_lentes.first);
      _talvezAvisarSemGrande();
    } on CameraException catch (e) {
      // A lista guardada pode estar velha (câmera sumiu/trocou): consulta de novo na próxima.
      _camerasDaSessao.esquecer();
      if (mounted) setState(() => _erro = e.description ?? e.code);
    }
  }

  /// O aviso da 0,5 aparece uma vez por abertura do app (não a cada item).
  static bool _avisouSemGrande = false;

  /// Celular que não libera a 0,5 para outros apps: aviso claro e curto, com o caminho que funciona.
  void _talvezAvisarSemGrande() {
    if (!mounted || _avisouSemGrande || !_semGrande || _modoVideo) return;
    _avisouSemGrande = true;
    _avisar(avisoSemGrandeAngular, segundos: 7);
  }

  static bool _temGrande(List<OpcaoLente> lentes) =>
      lentes.isNotEmpty && (lentes.first.zoom < 1 || lentes.first.modo == ModoLente.cameraUltraWide);

  /// Foto: resolução alta, sem áudio. Vídeo: 720p já compactado (1 Mbps de
  /// vídeo + AAC 96 kbps, ~2,7 MB por 20 s), para não pesar na nuvem (egress,
  /// 30/10/2026); depois de gravar ganha faststart (ver [aplicarFaststart]).
  ///
  /// Uma abertura por vez no app inteiro. Se chegar outro pedido enquanto esta espera, esta desiste e vale o mais
  /// novo. O visor fica com a última imagem até a nova câmera aparecer, e o toque dado nesse meio-tempo não se
  /// perde: vira foto (ou vídeo) assim que ela abre.
  Future<void> _abrir(CameraDescription desc, OpcaoLente? lente) async {
    final pedido = ++_pedidoAbertura;
    final relogio = Stopwatch()..start();
    _aberturas++;
    _cameraPedida = desc;
    _lentePedida = lente;
    try {
      await _congelar();
      try {
        await _fotoEmCurso?.future.timeout(const Duration(seconds: 5));
      } catch (_) {}
      final antigo = _controle;
      _controle = null;
      if (mounted) setState(() {});
      await _vezDaCamera.fazer(() async {
        await _soltarCamera(antigo);
        if (!mounted || pedido != _pedidoAbertura) return;
        final c = await _montar(desc);
        if (!mounted || pedido != _pedidoAbertura) return _soltarCamera(c);
        if (c == null) return; // o motivo já está em _erro
        setState(() {
          _controle = c;
          _erro = null;
          if (_lentePedida != null) _lente = _lentePedida;
        });
        // A imagem parada fica POR BAIXO do visor até o primeiro quadro da câmera nova chegar.
        _fimCongelado?.cancel();
        _fimCongelado = Timer(const Duration(milliseconds: 700), _descongelar);
        unawaited(_ajustesFinos(c));
        Telemetria.instancia.anotar('camera_abriu', ms: relogio.elapsedMilliseconds, extra: {
          'lente': _lente?.rotulo ?? '1',
          'video': _modoVideo,
          'com_imagem': _congelado != null,
        });
      });
    } finally {
      _aberturas--;
    }
    if (!mounted || _abrindo) return;
    if (_controle == null) {
      // Não abriu: o erro está na tela; toque guardado não vira foto sozinho depois.
      _disparosGuardados = 0;
      _videoPedido = false;
      _descongelar();
      return;
    }
    if (_modoVideo && _videoPedido) {
      _videoPedido = false;
      unawaited(_gravarVideo());
    } else if (!_modoVideo && _disparosGuardados > 0) {
      _disparosGuardados--;
      unawaited(_disparar());
    }
  }

  /// Aberturas pedidas e ainda não terminadas; o número do último pedido (o que vale) e o que ele quer.
  int _aberturas = 0;
  int _pedidoAbertura = 0;
  CameraDescription? _cameraPedida;
  OpcaoLente? _lentePedida;
  bool get _abrindo => _aberturas > 0;

  /// Tocou em gravar enquanto a câmera abria: grava assim que ela abrir.
  bool _videoPedido = false;

  /// Cria e abre. Nulo = não abriu (motivo em [_erro]). Só espera o indispensável para a foto sair certa
  /// (orientação e zoom da lente); o resto vai em [_ajustesFinos].
  Future<CameraController?> _montar(CameraDescription desc) async {
    CameraController nova({required bool som}) => _modoVideo
        ? CameraController(desc, ResolutionPreset.high,
            enableAudio: som, videoBitrate: 1000000, audioBitrate: 96000, imageFormatGroup: ImageFormatGroup.jpeg)
        // Foto: sensor inteiro na maior resolução, proporção nativa 4:3 (ver presetCaptura), em toda lente e nível.
        : CameraController(desc, presetCaptura(), enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
    var c = nova(som: true);
    try {
      try {
        await c.initialize();
      } on CameraException catch (e) {
        // Microfone negado: o plugin recusa a câmera inteira. Grava sem som e avisa, em vez de não gravar.
        if (!_modoVideo || !e.code.startsWith('AudioAccessDenied')) rethrow;
        await _soltarCamera(c);
        c = nova(som: false);
        await c.initialize();
        _avisar('Microfone sem permissão: o vídeo sai sem som. Libere em Preparar o celular.', segundos: 5);
      }
      final lente = _lentePedida;
      _zoom = lente != null && lente.modo == ModoLente.zoom ? lente.zoom : 1;
      await Future.wait([
        // A captura fica sempre "em pé"; a rotação real vem do sensor (ver _disparar).
        c.lockCaptureOrientation(DeviceOrientation.portraitUp),
        if (_zoom != 1) c.setZoomLevel(_zoom),
        c.setFlashMode(_flash.paraCamera(video: _modoVideo)).catchError((_) {}),
      ]);
      return c;
    } catch (e) {
      await _soltarCamera(c);
      if (mounted) setState(() => _erro = e is CameraException ? (e.description ?? e.code) : 'A câmera não respondeu.');
      return null;
    }
  }

  /// O que não precisa segurar o visor nem o disparo. Câmera trocada no meio: ignora.
  Future<void> _ajustesFinos(CameraController c) async {
    // Foco e exposição contínuos: o disparo nunca espera "travar" o foco.
    unawaited(c.setFocusMode(FocusMode.auto).catchError((_) {}));
    unawaited(c.setExposureMode(ExposureMode.auto).catchError((_) {}));
    // Estabilização da prévia recorta as bordas: desligada nas fotos (o enquadramento do visor = o da foto).
    if (!_modoVideo) {
      unawaited(c.setVideoStabilizationMode(VideoStabilizationMode.off, allowFallback: true).catchError((_) {}));
    }
    var minimo = _zoom, maximo = _zoom;
    try {
      minimo = await c.getMinZoomLevel();
      maximo = math.min(await c.getMaxZoomLevel(), 10);
    } catch (_) {}
    if (_controle != c) return;
    _zoomMin = minimo;
    _zoomMax = maximo;
  }

  // ---------- Última imagem durante a troca ----------

  final _chaveVisor = GlobalKey();
  ui.Image? _congelado;
  double _proporcaoCongelado = 3 / 4;
  Timer? _fimCongelado;

  /// Guarda o que está no visor para a troca não piscar preto. Não deu em 150 ms: segue sem.
  Future<void> _congelar() async {
    final c = _controle;
    if (!mounted || c == null || !c.value.isInitialized) return;
    try {
      final caixa = _chaveVisor.currentContext?.findRenderObject();
      if (caixa is! RenderRepaintBoundary) return;
      final proporcao = proporcaoDoVisor(c.value.previewSize);
      var tarde = false;
      final imagem = await caixa.toImage(pixelRatio: 0.75).then<ui.Image?>((i) {
        if (!tarde) return i;
        i.dispose();
        return null;
      }).timeout(const Duration(milliseconds: 150), onTimeout: () {
        tarde = true;
        return null;
      });
      if (imagem == null) return;
      if (!mounted) return imagem.dispose();
      _fimCongelado?.cancel();
      _congelado?.dispose();
      _congelado = imagem;
      _proporcaoCongelado = proporcao;
    } catch (_) {}
  }

  void _descongelar() {
    if (_congelado == null || !mounted) return;
    final i = _congelado;
    setState(() => _congelado = null);
    // Só solta depois do quadro que tirou a imagem da tela.
    WidgetsBinding.instance.addPostFrameCallback((_) => i?.dispose());
  }

  Future<void> _trocarLente(OpcaoLente lente) async {
    if (_gravandoVideo || _inicioEmCurso != null || _principal == null) return;
    final precisa = _cameraDa(lente);
    // O botão responde na hora; a câmera vem logo atrás.
    if (mounted) setState(() => _lente = lente);
    if (_abrindo && _cameraPedida == precisa) {
      _lentePedida = lente; // a que está abrindo já é a certa: só muda o zoom
      return;
    }
    final c = _controle;
    if (c == null || _abrindo || c.description != precisa) {
      await _abrir(precisa, lente);
    } else if (lente.modo == ModoLente.zoom) {
      _zoom = lente.zoom;
      await c.setZoomLevel(lente.zoom).catchError((_) {});
    }
  }

  /// Ditado sendo pausado para o vídeo (o vídeo só começa depois).
  Future<void>? _pausaDoDitado;

  Future<void> _trocarModo(bool video) async {
    if (video == _modoVideo) return;
    await _esperarDisparos();
    if (_gravandoVideo) await _pararVideo();
    // Modo vídeo usa o microfone: o ditado pausa e volta ao voltar para foto.
    if (video) _pausaDoDitado = DitadoApp.instancia.pausarParaVideo();
    if (!video) unawaited(DitadoApp.instancia.retomarAposVideo());
    if (!mounted) return;
    setState(() => _modoVideo = video);
    _videoPedido = false;
    if (_principal != null) await _abrir(_cameraDa(_lente), _lente);
  }

  /// Foto a caminho e toques guardados terminam antes de fechar ou mudar de modo (no máximo 4 s).
  Future<void> _esperarDisparos() async {
    final fim = DateTime.now().add(const Duration(seconds: 4));
    while (mounted && (_fotoEmCurso != null || _disparosGuardados > 0) && DateTime.now().isBefore(fim)) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  // ---------- Foto ----------

  /// Toque no disparador.
  ///
  /// RAJADA (Tiago, 21/12/2026: "um clique atrás do outro sem parar"): a espera
  /// do estabilizador vale só para a PRIMEIRA foto. Dentro de [janelaRajada]
  /// depois de uma foto, o toque vira foto na hora — como na câmera do celular.
  /// Um segundo toque enquanto a tela espera firmar também dispara na hora:
  /// quem tocou duas vezes tem pressa, e nenhum toque é ignorado.
  void _tocarDisparador() {
    if (_modoVideo) {
      if (_abrindo) {
        HapticFeedback.selectionClick();
        _videoPedido = !_videoPedido; // grava assim que a câmera abrir (segundo toque desiste)
        return;
      }
      _gravandoVideo ? _pararVideo() : _gravarVideo();
      return;
    }
    final emRajada = !esperarFirmar(
        estabilizador: _estabilizador,
        desdeUltimaFoto: _ultimoDisparo == null ? null : DateTime.now().difference(_ultimoDisparo!));
    if (emRajada || _armadoEm != null) {
      _espera?.cancel();
      if (_armadoEm != null) setState(() => _armadoEm = null);
      _disparar();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _armadoEm = DateTime.now());
    _espera = Timer.periodic(const Duration(milliseconds: 40), (t) {
      final agora = DateTime.now();
      if (!mounted) {
        t.cancel();
        return;
      }
      final armado = _armadoEm;
      if (armado == null) {
        t.cancel();
        return;
      }
      if (deveDisparar(estavel: _detector.estavel(agora), esperando: agora.difference(armado))) {
        t.cancel();
        setState(() => _armadoEm = null);
        _disparar();
      }
    });
  }

  /// Aviso da fila enquanto esta tela está aberta (snack-bar da própria câmera).
  void _avisoDaFila(String aviso) => _avisar(aviso, segundos: 4);

  /// A fila mudou de tamanho: redesenha o contador "preparando…".
  void _redesenharPelaFila() {
    if (mounted) setState(() {});
  }

  /// Uma foto terminou o preparo (ou entrou crua): sai do contador e entra na
  /// grade. Chamado uma vez por foto. Fotos de OUTRO item (a câmera ficou
  /// aberta num item novo enquanto as anteriores terminavam) não mexem aqui.
  void _aoTerminarFoto(PedidoFoto pedido, FotoSalva? foto, FimDaFoto fim) {
    if (!mounted || pedido.itemId != widget.alvo.itemId) return;
    setState(() {
      if (_naFila > 0) _naFila--;
      if (foto != null && !foto.oculta) {
        // A refeita boa entra no lugar da que saiu sem imagem (o banco já escondeu a outra).
        final sai = fim == FimDaFoto.guardada ? pedido.refazId : null;
        _fotos = acrescentarFoto([for (final f in _fotos) if (f.id != sai) f], foto);
      }
      // A miniatura crua só sai quando a última foto da rajada chega pronta.
      if (_naFila == 0) _ultimaCrua = null;
    });
    if (_naFila == 0) _carregarFotos();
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

  /// Foto pedida à câmera e ainda não devolvida: ninguém solta a câmera antes disso (a foto se perderia).
  Completer<void>? _fotoEmCurso;

  /// Disparo livre (rajada): grava o arquivo cru e devolve o controle na hora.
  /// Tudo o que custa caro — girar, reduzir, miniatura, olhar se saiu
  /// preta/vazia/com mão, gravar no cofre, agrupar repetidas — vai para a
  /// [FilaFotos], que trabalha atrás sem segurar o visor.
  Future<void> _disparar() async {
    final c = _controle;
    if (_abrindo || c == null || !c.value.isInitialized) {
      // Trocando de lente ou abrindo: o toque fica guardado e vira foto assim que a câmera abrir.
      if (_abrindo && !_modoVideo && cabeMaisUmDisparo(_disparosGuardados)) _disparosGuardados++;
      return;
    }
    if (c.value.isTakingPicture) {
      // Toque enquanto a câmera devolve a foto anterior: guarda e vira foto
      // assim que ela devolver. Nenhum toque da rajada se perde.
      if (cabeMaisUmDisparo(_disparosGuardados)) _disparosGuardados++;
      return;
    }
    final toque = Stopwatch()..start();
    HapticFeedback.lightImpact();
    // Ditando: a foto dá mais 5 s para falar do que fotografou. Parado, só volta com o toque (Tiago, 24/12/2026).
    DitadoApp.instancia.fotoTirada(religar: false);
    final marcacao = _marcacao;
    final lente = _lente?.rotulo ?? '1';
    final graus = _graus;
    final quando = DateTime.now();
    _ultimoDisparo = quando;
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
    final emCurso = _fotoEmCurso = Completer<void>();
    try {
      final arquivo = await c.takePicture();
      // Aqui o botão já está livre: a câmera aceita o próximo disparo.
      final msLivre = toque.elapsedMilliseconds;
      // Miniatura na hora, direto do arquivo cru (a definitiva chega da fila).
      if (mounted) setState(() => _ultimaCrua = arquivo.path);
      unawaited(_enfileirar(
          caminhoDaCamera: arquivo.path,
          graus: graus,
          marcacao: marcacao,
          lente: lente,
          quando: quando,
          movimento: movimento,
          msLivre: msLivre));
    } catch (e, pilha) {
      if (e is! CameraException) RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
      if (mounted) {
        setState(() {
          if (_marcacoes.isNotEmpty) _marcacoes.removeLast();
          if (_naFila > 0) _naFila--;
        });
      }
      _avisar('Foto não tirada: ${e is CameraException ? (e.description ?? e.code) : 'a câmera não respondeu'}');
    } finally {
      if (identical(_fotoEmCurso, emCurso)) _fotoEmCurso = null;
      emCurso.complete();
    }
    _soltarToqueGuardado();
  }

  /// O toque dado enquanto a câmera devolvia a foto anterior vira foto agora, uma vez só.
  void _soltarToqueGuardado() {
    if (_disparosGuardados > 0 && mounted) {
      _disparosGuardados--;
      unawaited(_disparar());
    }
  }

  // ---------- Foto sem imagem: tira outra sozinho (24/12/2026) ----------

  bool _podeRefazer(PedidoFoto p) => deveRefazer(
        tentativasFeitas: p.tentativa,
        desdeOToque: DateTime.now().difference(p.capturadaEm),
        cameraAberta: mounted && (_controle?.value.isInitialized ?? false) && (_rota?.isCurrent ?? true),
        mesmoItem: p.itemId == widget.alvo.itemId,
        mesmaLente: p.lente == (_lente?.rotulo ?? '1'),
        modoVideo: _modoVideo,
        trocandoDeLente: _abrindo,
      );

  /// A fila avisou que a foto saiu toda de uma cor só. Responde na hora se vai tirar outra.
  bool _refazerSePuder(PedidoFoto p) {
    if (!_podeRefazer(p)) return false;
    unawaited(_refazer(p));
    return true;
  }

  /// Tira outra no lugar de [p], sem clarão, sem contar foto nova e sem mexer na marcação sugerida. O disparador
  /// segue livre: toque dado durante esta captura fica guardado, como na rajada, e vira foto logo depois.
  Future<void> _refazer(PedidoFoto p) async {
    bool ocupada() =>
        _fotoEmCurso != null || _disparosGuardados > 0 || (_controle?.value.isTakingPicture ?? false);
    var vez = false;
    do {
      vez = await esperarVezDeRefazer(pode: () => _podeRefazer(p), ocupada: ocupada);
    } while (vez && ocupada()); // duas vazias esperando juntas: uma de cada vez
    final c = _controle;
    if (!vez || c == null) return _fila.desistirDeRefazer(p);
    final graus = _graus;
    final quando = DateTime.now();
    final movimento = Future<MovimentoDisparo?>.delayed(depoisDoDisparo, () => _movimento.noDisparo(quando));
    final emCurso = _fotoEmCurso = Completer<void>();
    try {
      final arquivo = await c.takePicture();
      if (mounted) setState(() => _naFila++);
      unawaited(_enfileirar(
          caminhoDaCamera: arquivo.path,
          graus: graus,
          marcacao: p.marcacao,
          lente: p.lente,
          // A hora é a do toque: a foto ocupa o lugar da que saiu sem imagem na ordem do item.
          quando: p.capturadaEm,
          movimento: movimento,
          refaz: p));
    } catch (e, pilha) {
      if (e is! CameraException) RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
      _fila.desistirDeRefazer(p);
    } finally {
      if (identical(_fotoEmCurso, emCurso)) _fotoEmCurso = null;
      emCurso.complete();
    }
    _soltarToqueGuardado();
  }

  /// Põe o arquivo cru na fila (um `rename` para a pasta do app + o bilhete).
  /// Nunca lança: se nem o cru der para guardar, avisa e registra.
  Future<void> _enfileirar({
    required String caminhoDaCamera,
    required int graus,
    required String? marcacao,
    required String lente,
    required DateTime quando,
    required Future<MovimentoDisparo?> movimento,
    int? msLivre,
    PedidoFoto? refaz,
  }) async {
    try {
      final pedido = await _fila.entrar(
        caminhoDaCamera: caminhoDaCamera,
        vistoriaId: widget.alvo.vistoriaId,
        ambiente: widget.alvo.ambienteNome,
        item: widget.alvo.itemNome,
        itemId: widget.alvo.itemId,
        lente: lente,
        graus: graus,
        capturadaEm: quando,
        marcacao: marcacao,
        movimento: movimento,
        msLivre: msLivre,
        refazId: refaz == null ? null : refaz.refazId ?? refaz.id,
        tentativa: refaz == null ? 0 : refaz.tentativa + 1,
      );
      // O cru mudou de pasta (fica guardado até a foto final estar conferida no
      // cofre): a miniatura instantânea passa a apontar para lá.
      if (mounted && _ultimaCrua == caminhoDaCamera) setState(() => _ultimaCrua = pedido.caminho);
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
      // Na nova tentativa a primeira foto continua guardada: vale o aviso dela.
      if (refaz == null) {
        _avisar('O celular não conseguiu guardar esta foto. Tire de novo.');
      } else {
        _fila.desistirDeRefazer(refaz);
      }
      if (mounted) {
        setState(() {
          if (_naFila > 0) _naFila--;
          if (_ultimaCrua == caminhoDaCamera) _ultimaCrua = null;
        });
      }
    }
  }

  // Foto direta (Tiago, 20/12/2026: "foto direta sempre, sem perguntar se tá OK"): toda foto tirada é guardada.
  // Não existe tela, diálogo nem etapa de aprovação depois do disparo. Foto que parece preta, vazia, com mão na
  // frente ou tremida entra assim mesmo, com um aviso curto que não trava a câmera, e fica sinalizada ao revisor
  // (rv_app_desempenho, tipo 'foto_alerta'). Nunca perde uma foto. Quem faz isso é a FilaFotos
  // (lib/dados/fila_fotos.dart), fora desta tela, para o disparo não esperar nada.

  /// Toque no visor: foco e exposição naquele ponto, sem esperar a câmera.
  void _focarEm(Offset local, Size area) {
    final c = _controle;
    if (c == null || !c.value.isInitialized || _modoVideo && _gravandoVideo) return;
    final ponto = pontoNoVisor(local, area, proporcaoDoVisor(c.value.previewSize));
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
    await DitadoApp.garantirDestino(widget.servicos.banco, widget.alvo.itemId);
    if (!DitadoApp.instancia.ouvindo && DitadoApp.instancia.chaveAtual != widget.alvo.itemId) {
      _avisar('Este item não tem descrição para ditar.');
      return;
    }
    await DitadoApp.instancia.tocar();
  }

  // ---------- Vídeo ----------

  DeviceOrientation get _orientacaoAparelho => switch (_graus) {
        90 => DeviceOrientation.landscapeRight,
        180 => DeviceOrientation.portraitDown,
        270 => DeviceOrientation.landscapeLeft,
        _ => DeviceOrientation.portraitUp,
      };

  /// Vídeo começando (a câmera ainda não confirmou): fechar ou sair espera isto antes de soltar a câmera.
  Future<void>? _inicioEmCurso;

  Future<void> _gravarVideo() =>
      _inicioEmCurso ??= _comecarVideo().whenComplete(() => _inicioEmCurso = null);

  Future<void> _comecarVideo() async {
    final c = _controle;
    if (c == null || !c.value.isInitialized || c.value.isRecordingVideo) return;
    if (_videos >= maxVideosPorItem) {
      _avisar('Limite de $maxVideosPorItem vídeos por item. Exclua um para gravar outro.');
      return;
    }
    try {
      // O vídeo grava o som: o ditado solta o microfone antes e volta quando o vídeo termina.
      await _pausaDoDitado;
      await DitadoApp.instancia.pausarParaVideo();
      await c.lockCaptureOrientation(_orientacaoAparelho);
      await c.startVideoRecording();
      HapticFeedback.mediumImpact();
      final agora = DateTime.now();
      _gravandoVideo = true;
      _pausadoVideo = false;
      _inicioVideo = agora;
      _acumuladoVideo = Duration.zero;
      _retomadoEm = agora;
      // A tela fechou enquanto o vídeo começava: quem solta a câmera termina e guarda (ver _terminarESoltar).
      if (!mounted) return;
      setState(() {});
      _limiteVideo?.cancel();
      _limiteVideo = Timer.periodic(const Duration(milliseconds: 250), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_decorridoVideo >= duracaoMaxVideo) {
          t.cancel();
          _pararVideo();
        } else {
          setState(() {});
        }
      });
    } catch (e, pilha) {
      if (e is! CameraException) RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
      _avisar('Vídeo não iniciado: ${e is CameraException ? (e.description ?? e.code) : 'tente de novo'}');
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
    if (_principal != null && mounted) await _abrir(_cameraDa(_lente), _lente);
  }

  /// Próximo item, Pronto, Fechar ou Foto durante a gravação: termina e guarda o vídeo na hora e segue.
  Future<void> _terminarEDepois(VoidCallback seguir) async {
    _videoPedido = false;
    await _esperarDisparos();
    await _inicioEmCurso;
    if (_gravandoVideo) await _pararVideo();
    if (mounted) seguir();
  }

  /// Parada em curso: um segundo pedido (sair do app no meio) espera a mesma, em vez de parar duas vezes.
  Future<void>? _paradaVideo;

  Future<void> _pararVideo([CameraController? controle]) =>
      _paradaVideo ??= _encerrarVideo(controle).whenComplete(() => _paradaVideo = null);

  Future<void> _encerrarVideo(CameraController? controle) async {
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
      if (!_modoVideo) unawaited(DitadoApp.instancia.retomarAposVideo());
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

  void _avisar(String msg, {int segundos = 2}) {
    // Câmera já fechada (a foto terminou de gravar depois): o aviso aparece na tela do item.
    final m = mounted ? ScaffoldMessenger.of(context) : _mensageiro;
    m
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: Duration(seconds: segundos)));
  }

  Future<void> _escolherMarcacao() async {
    final escolha = await escolherMarcacao(context,
        texto: widget.alvo.texto, exigeCantos: widget.alvo.exigeCantos, atual: _marcacao);
    if (escolha != null && mounted) setState(() => _marcacao = escolha.valor);
  }

  void _verFotos() {
    Navigator.push(context, MaterialPageRoute(
            builder: (_) => VisualizadorFotosPage(servicos: widget.servicos, fotos: _fotos, inicial: _fotos.length - 1)))
        .then((_) => _carregarFotos());
  }

  /// Foto da entrada por cima da prévia (saída): qual delas e se está à mostra.
  int _ref = 0;
  bool _fantasma = true;

  /// Visor = exatamente o enquadramento da foto (Tiago, 20/12/2026, Samsung A17): a prévia aparece inteira, na
  /// proporção real da câmera (4:3 nas fotos), com faixas pretas onde sobra tela. Nada de "cover", que cortava
  /// em cima e embaixo e fazia o 1× parecer zoom. Na saída, a foto da ENTRADA do item vai por cima, meio
  /// transparente, no mesmo quadro, para repetir o mesmo ângulo (toque: próxima; segurar: esconde).
  Widget? _previa() {
    final c = _controle;
    final parada = _congelado;
    final imagemParada = parada == null
        ? null
        : Center(child: AspectRatio(aspectRatio: _proporcaoCongelado, child: RawImage(image: parada, fit: BoxFit.cover)));
    if (c == null || !c.value.isInitialized) return imagemParada;
    final refs = widget.alvo.referencias;
    final i = refs.isEmpty ? 0 : _ref % refs.length;
    final previa = Center(
      child: AspectRatio(
        aspectRatio: proporcaoDoVisor(c.value.previewSize),
        child: RepaintBoundary(
          key: _chaveVisor,
          child: CameraPreview(
            c,
            child: refs.isNotEmpty && _fantasma
                ? IgnorePointer(
                    child: Opacity(opacity: 0.38, child: Image.file(File(refs[i]), fit: BoxFit.cover, gaplessPlayback: true)),
                  )
                : null,
          ),
        ),
      ),
    );
    if (refs.isEmpty && imagemParada == null) return previa;
    return Stack(fit: StackFit.expand, children: [
      ?imagemParada,
      previa,
      if (refs.isNotEmpty) _botaoEntrada(refs, i),
    ]);
  }

  Widget _botaoEntrada(List<String> refs, int i) => Align(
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
      );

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
        ditando: _ditando,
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
