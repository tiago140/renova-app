import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart' show AssetEntity;

import '../dados/escolha_camera.dart';
import '../dados/cofre_fotos.dart';
import '../dados/desfazer.dart';
import '../dados/ditado_app.dart';
import '../dados/galeria_camera.dart';
import '../dados/importador_galeria.dart';
import '../dados/preferencias.dart';
import '../dados/relatorio_erros.dart';
import '../dados/retorno_camera.dart';
import '../dados/telemetria.dart';
import '../dominio/acesso_fotos.dart';
import '../dominio/conferencia.dart';
import '../dominio/galeria_camera.dart' show ResultadoVarredura, deveOferecerGerenciarMidia, folgaTelemetria;
import '../dominio/tremida.dart';
import '../main.dart';
import '../tema.dart';
import 'camera_sequencia_page.dart';
import 'editor_foto_page.dart';
import 'marcacao_sheet.dart';
import 'nuvem_widgets.dart';
import 'ui.dart';
import 'visualizador_fotos_page.dart';

/// De quem são as fotos: um item de ambiente ou um medidor.
class AlvoFotos {
  final String vistoriaId;
  final String ambienteNome;
  final String itemId;
  final String itemNome;

  /// Descrição do item, para conferir fotos × texto.
  final String texto;
  final bool exigeCantos;

  /// Saída: fotos da ENTRADA deste item (arquivos no celular). A câmera mostra a foto da entrada por cima, meio
  /// transparente, para o vistoriador repetir o mesmo ângulo (Tiago, 26/11/2026).
  final List<String> referencias;

  const AlvoFotos({
    required this.vistoriaId,
    required this.ambienteNome,
    required this.itemId,
    required this.itemNome,
    this.texto = '',
    this.exigeCantos = false,
    this.referencias = const [],
  });
}

/// Tela de fotos do item: grade (repetidas agrupadas na mais nítida), vídeos,
/// câmera em sequência, grande-angular 0,6× e "Próximo item ›".
/// O 0,6× usa a grande-angular dentro da câmera do app quando o aparelho libera;
/// senão abre a câmera do celular e, na volta, as fotos vão aparecendo na grade
/// enquanto são preparadas por trás (a tela nunca trava esperando).
/// Devolve 'proximo' quando o vistoriador pede o próximo item.
class FotosItemPage extends StatefulWidget {
  final Servicos servicos;
  final AlvoFotos alvo;
  final bool temProximo;

  /// "Fotografar" no item: abre a câmera direto e, ao fechar, volta para o item
  /// (a grade só aparece se o vistoriador foi pela câmera do celular, para importar).
  /// Prefira [abrirCameraDireto] (uma rota só, sem esta tela por baixo).
  final bool diretoNaCamera;

  /// Abre já indo para a câmera do próprio celular (a câmera do app devolveu
  /// 'celular' em [abrirCameraDireto]); na volta, importa as fotos aqui.
  final bool abrirCameraDoCelular;

  /// Veio do "Fotografar" do item: com as fotos já guardadas, fecha sozinha e volta ao item.
  final bool voltarAoItem;

  /// Foto que terminou de entrar depois de esta tela fechar: o item atualiza as miniaturas.
  final VoidCallback? aoGuardarPendentes;

  const FotosItemPage(
      {super.key,
      required this.servicos,
      required this.alvo,
      this.temProximo = false,
      this.diretoNaCamera = false,
      this.abrirCameraDoCelular = false,
      this.voltarAoItem = false,
      this.aoGuardarPendentes});

  @override
  State<FotosItemPage> createState() => _FotosItemPageState();
}

class _FotosItemPageState extends State<FotosItemPage> with WidgetsBindingObserver {
  List<FotoSalva> _fotos = const [];
  bool _carregou = false;

  /// Tamanho do grupo de repetidas por grupoId (calculado uma vez por carga).
  Map<String, int> _grupos = const {};
  late final _importador = ImportadorGaleria(widget.servicos.banco, widget.servicos.cofre);

  /// Hora em que o vistoriador saiu para a câmera do celular (nulo = não saiu).
  DateTime? _saidaParaCamera;

  /// A oferta da bolha "Voltar ao Renova" já apareceu NESTA abertura do app (regra de 21/12/2026: no
  /// máximo uma por abertura, nunca uma por tela — o diálogo voltava a cada item).
  static bool _bolhaJaOferecida = false;

  bool _semFolga = false;

  /// Foi para as configurações pela bolha: na volta ao app, a câmera do celular abre sozinha (o 0,6×
  /// nunca pode terminar sem abrir a câmera).
  bool _abrirCameraAoVoltar = false;

  /// Como ficou o acesso às fotos na última ida à câmera do celular (para o aviso e a telemetria).
  AcessoFotos? _acessoFotos;

  /// O seletor do sistema ("Selecionar fotos") já abriu SOZINHO nesta ida à câmera do celular. No máximo um
  /// por ida: voltar da folha do sistema faz o app reimportar (`didChangeAppLifecycleState`), e sem esta
  /// trava, cancelar a folha abriria a folha de novo, e de novo — o laço de telas que a 340 acabou de tirar.
  /// O botão "Importar da galeria" do aviso fixo continua valendo quantas vezes ele quiser.
  bool _seletorAutomaticoJaAberto = false;

  /// Aviso FIXO no item (não some como o snackbar): só quando a câmera do celular voltou sem nenhuma
  /// foto nova E o acesso é parcial/negado.
  String? _avisoFotos;

  /// Procurando as fotos novas na galeria (só a lista, rápido).
  bool _procurando = false;

  /// Fotos da câmera do celular ainda sendo preparadas (aparecem como "chegando").
  int _aImportar = 0;
  int _loteTotal = 0;
  final List<StreamSubscription<FotoSalva>> _importacoes = [];

  /// Miniaturas que não deu para gerar (não tentar em laço).
  static final _miniaturasFalharam = <String>{};
  bool _gerandoMiniaturas = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _carregar();
    // Ditado do app inteiro: sem a tela do item por baixo, grava direto no item.
    unawaited(DitadoApp.garantirDestino(widget.servicos.banco, widget.alvo.itemId));
    // Já deixa pronta a resposta "este celular libera a grande-angular?".
    Aparelho.grandeAngular();
    if (widget.diretoNaCamera) {
      _soCamera = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _abrirCamera(voltarAoItem: true));
    } else if (widget.abrirCameraDoCelular) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _abrirCameraDoCelular();
      });
    }
  }

  /// Enquanto abre direto na câmera, a grade nem aparece.
  bool _soCamera = false;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // A importação segue em segundo plano e termina sozinha (inclusive tirando da galeria); as chamadas de
    // tela dela conferem "mounted".
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado != AppLifecycleState.resumed) return;
    // Voltou da tela de configurações da bolha: abre a câmera do celular sem o vistoriador tocar de novo.
    if (_abrirCameraAoVoltar) {
      _abrirCameraAoVoltar = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _abrirCameraDoCelular();
      });
      return;
    }
    // A saída fica no disco: mesmo que a memória da tela tenha se perdido, as fotos entram neste item.
    final pendente = GaleriaCamera.saidaPendente;
    if (_saidaParaCamera == null && pendente?.itemId == widget.alvo.itemId) _saidaParaCamera = pendente!.em;
    if (_saidaParaCamera != null) {
      RetornoCamera.parar();
      // O plano B do ditado (Renova gravando com a câmera do celular na frente) passa o microfone de volta.
      unawaited(DitadoApp.instancia.voltouDaCameraDoCelular());
      _importar();
    }
  }

  Future<void> _carregar() async {
    final fotos = await widget.servicos.banco.fotosDoItem(widget.alvo.itemId);
    if (!mounted) return;
    final grupos = <String, int>{};
    for (final f in fotos) {
      if (f.grupoId != null) grupos[f.grupoId!] = (grupos[f.grupoId!] ?? 0) + 1;
    }
    setState(() {
      _fotos = fotos;
      _grupos = grupos;
      _carregou = true;
    });
    _gerarMiniaturasFaltando();
  }

  /// Fotos antigas (de antes das miniaturas): gera uma por vez, por trás.
  Future<void> _gerarMiniaturasFaltando() async {
    if (_gerandoMiniaturas) return;
    _gerandoMiniaturas = true;
    try {
      final faltando = _fotos
          .where((f) => !f.ehVideo && !_miniaturasFalharam.contains(f.caminho) && !f.temMiniatura)
          .toList();
      for (final f in faltando) {
        if (!mounted) return;
        final ok = await CofreFotos.gerarMiniatura(f.caminho);
        if (!ok) _miniaturasFalharam.add(f.caminho);
        if (ok && mounted) setState(() {});
      }
    } finally {
      _gerandoMiniaturas = false;
    }
  }

  /// O que aparece na grade: vídeos, fotos soltas e a representante de cada grupo.
  List<FotoSalva> get _visiveis => _fotos.where((f) => !f.repetidaEscondida).toList();

  int _tamanhoGrupo(FotoSalva f) => f.grupoId == null ? 0 : (_grupos[f.grupoId] ?? 0);

  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _abrirCamera({bool video = false, bool grande = false, bool voltarAoItem = false}) async {
    // Onde o celular permite, abre direto a câmera dele (Perfil › Câmera).
    if (!video && !grande && await EscolhaCamera.instancia.decidir() == CameraEscolhida.celular) {
      if (!mounted) return;
      if (_soCamera) setState(() => _soCamera = false);
      return _abrirCameraDoCelular();
    }
    if (!mounted) return;
    // Como na versão 23: sempre a câmera do app, que já abre na grande-angular
    // (0,5/0,6×) quando o aparelho tem, sem tela intermediária nem aprovação da
    // foto. Ao fechar, volta direto para o item.
    final r = await _abrirCameraDoApp(video: video, grande: grande);
    if (!mounted) return;
    if (voltarAoItem && r != 'celular') {
      // Veio do "Fotografar": fechou a câmera, volta direto para o item.
      Navigator.pop(context, r);
      return;
    }
    if (_soCamera) setState(() => _soCamera = false);
    if (r == 'proximo') {
      Navigator.pop(context, 'proximo');
    } else if (r == 'celular') {
      // Câmera do app sem grande-angular: segue pela câmera do celular.
      await _carregar();
      await _abrirCameraDoCelular();
    } else {
      _carregar();
    }
  }

  Future<String?> _abrirCameraDoApp({required bool video, required bool grande}) async {
    // Abre e fecha na hora, como a câmera do celular (sem animação de tela).
    return Navigator.push<String>(context, PageRouteBuilder(
        opaque: true,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => CameraSequenciaPage(
            servicos: widget.servicos,
            alvo: widget.alvo,
            temProximo: widget.temProximo,
            comecarEmVideo: video,
            pedirGrandeAngular: grande,
            aoGuardarPendentes: () {
              if (mounted) _carregar();
            })));
  }

  /// Botão 0,6×: grande-angular na câmera do app quando o aparelho libera;
  /// senão a câmera do próprio celular com a volta rápida.
  Future<void> _abrirGrandeAngular() async {
    final g = await Aparelho.grandeAngular();
    if (!mounted) return;
    if (g.exposta) {
      await _abrirCamera(grande: true);
    } else {
      await _abrirCameraDoCelular();
    }
  }

  /// 0,6× quando a câmera do app não alcança a grande-angular (ex.: Xiaomi/Redmi,
  /// que escondem a ultra-wide dos apps): como na versão 23, abre a câmera
  /// COMPLETA do celular (que tem o botão 0,5/0,6) e, na volta, importa as
  /// fotos tiradas desde a saída. A câmera simplificada (pedido de foto de outro
  /// app) não serve: no Xiaomi ela não tem a grande-angular.
  Future<void> _abrirCameraDoCelular() async {
    if (!Platform.isAndroid) return;
    // Cada ida à câmera do celular pode abrir o seletor do sistema uma vez (ver [_seletorAutomaticoJaAberto]).
    _seletorAutomaticoJaAberto = false;
    // Regra de 21/12/2026 (produção parada com a 339): daqui para baixo NADA pode impedir a câmera do
    // celular de abrir, e NADA abre configurações no caminho. O aviso, quando é preciso, aparece fixo na
    // volta (ver [_importar]). Antes, "parcial"/"negado" mandavam direto para "Informações do app".
    // Tudo o que vem antes da câmera é "se der": qualquer erro aqui não pode impedir a abertura.
    var leitura = const LeituraFotos();
    var foiParaConfiguracoes = false;
    try {
      leitura = await ImportadorGaleria.conferirAcesso();
      // Só quando os dois lados dizem que não há permissão nenhuma: pede UMA vez. Mesmo recusada, abre.
      if (pedePermissaoAntes(leitura.acesso)) leitura = await ImportadorGaleria.pedirPermissaoUmaVez();
      if (mounted) {
        setState(() {
          _acessoFotos = leitura.acesso;
          _avisoFotos = null; // o aviso velho some: esta ida pode resolver
        });
      }
      // O ditado abre sempre com a câmera do celular na frente: sem a permissão o Android não deixa, então pede antes.
      await _liberarMicrofone();
      // Oferta da bolha "Voltar ao Renova". Nunca impede a câmera de abrir (ver [_oferecerBolha]).
      foiParaConfiguracoes = await _oferecerBolha(leitura);
    } catch (e, p) {
      RelatorioErros.instancia.registrar(e, p, origem: 'acesso_fotos');
    }
    if (foiParaConfiguracoes) return; // a volta ao app abre a câmera sozinha
    if (!mounted) return;
    _saidaParaCamera = DateTime.now();
    // Veio de outro item há pouco e as últimas fotos dele ainda podem estar chegando à galeria: sem a folga de 60 s
    // para trás, para nenhuma foto do item anterior entrar neste.
    final anterior = GaleriaCamera.saidaPendente;
    _semFolga = anterior != null && anterior.itemId != widget.alvo.itemId;
    // Grava a saída no disco antes de abrir a câmera: se o celular fechar o Renova por trás, a próxima
    // abertura ainda importa as fotos para este item e tira da galeria.
    await GaleriaCamera.marcarSaida(SaidaParaCamera(
        em: _saidaParaCamera!,
        vistoriaId: widget.alvo.vistoriaId,
        ambiente: widget.alvo.ambienteNome,
        itemId: widget.alvo.itemId,
        item: widget.alvo.itemNome));
    GaleriaCamera.telaImportando(widget.alvo.itemId, true);
    try {
      // Microfone com a câmera do celular na frente (abre sempre): o Renova grava e transcreve no celular (Android 13+).
      await _importador.abrirCameraDoCelular(
          antesDeAbrir: () => DitadoApp.instancia.entrandoNaCameraDoCelular(widget.alvo.itemId));
    } catch (_) {
      _saidaParaCamera = null;
      await GaleriaCamera.concluirSaida();
      GaleriaCamera.telaImportando(widget.alvo.itemId, false);
      await DitadoApp.instancia.voltouDaCameraDoCelular();
      await RetornoCamera.parar();
      // Nunca fica sem câmera: a do app abre no lugar, e as próximas vão direto nela até ele escolher de novo.
      EscolhaCamera.instancia.marcarIndisponivel();
      _avisar('A câmera do celular não abriu. Usando a do Renova.');
      if (mounted) unawaited(_abrirCamera(voltarAoItem: widget.voltarAoItem));
    }
  }

  static bool _microfoneAvisado = false;

  /// Pede o microfone se faltar. Recusado: a câmera abre do mesmo jeito, só sem ditado. Bloqueado nas
  /// configurações: avisa uma vez por abertura do app (o Android não mostra mais a pergunta).
  Future<void> _liberarMicrofone() async {
    await DitadoApp.garantirDestino(widget.servicos.banco, widget.alvo.itemId);
    if (DitadoApp.instancia.chaveAtual != widget.alvo.itemId) return; // medidor, chaves: não há o que ditar
    if ((await Aparelho.estadoLiberacoes())['microfone'] != false) return;
    final r = await Aparelho.pedirLiberacao('microfone');
    Telemetria.instancia.anotar('microfone_pedido', extra: {'resposta': r});
    if (r == 'bloqueada' && !_microfoneAvisado) {
      _microfoneAvisado = true;
      _avisar('Microfone bloqueado neste celular: o ditado não abre com a câmera. Libere em Preparar o celular.');
    }
  }

  /// Convite para ligar "Gerenciar mídia" (o Renova apaga da galeria sem perguntar). Uma vez por abertura do app,
  /// só na volta da câmera e só com foto para apagar. Devolve se ele foi para a tela do sistema.
  Future<bool> _oferecerGerenciarMidia(int esperando) async {
    final gerenciar = (await Aparelho.estadoLiberacoes())['gerenciarMidia'];
    if (!mounted ||
        !deveOferecerGerenciarMidia(
            gerenciarMidia: gerenciar, esperando: esperando, jaOfereceu: GaleriaCamera.jaOfereceuGerenciar)) {
      return false;
    }
    GaleriaCamera.jaOfereceuGerenciar = true;
    final liberar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar da galeria sem perguntar'),
        content: const Text('As fotos já estão guardadas no Renova. Ligue a chave "Renova Vistoria" na próxima tela e '
            'elas saem da galeria sozinhas, sempre.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Agora não')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ligar')),
        ],
      ),
    );
    Telemetria.instancia.anotar('gerenciar_midia_convite', extra: {'resposta': liberar == true ? 'ligar' : 'agora_nao'});
    if (liberar != true) return false;
    GaleriaCamera.voltandoDaLiberacao = true;
    final r = await Aparelho.pedirLiberacao('gerenciarMidia');
    if (r != 'aberta') GaleriaCamera.voltandoDaLiberacao = false;
    return r == 'aberta';
  }

  /// Oferta da bolha "Voltar ao Renova" por cima da câmera (sem ela, vale a notificação).
  /// Devolve true só quando o vistoriador foi para a tela de configurações: aí a câmera do celular abre
  /// sozinha na volta ao app (antes de 21/12/2026 o `return` aqui engolia o toque no 0,6× e, no MIUI, o
  /// diálogo voltava para sempre — "ele abre toda hora essa tela").
  ///
  /// Nunca oferece: quando a sobreposição já está liberada, quando o vistoriador já recusou uma vez
  /// (guardado em `preferencias.json`, não mais por tela), depois da primeira oferta desta abertura do
  /// app, e em Xiaomi/Redmi/POCO — no MIUI/HyperOS `Settings.canDrawOverlays` costuma continuar falso
  /// mesmo com as "janelas flutuantes" ligadas na interface da Xiaomi (é permissão própria do MIUI), então
  /// a pergunta nunca se dava por satisfeita. Nesses aparelhos vale a notificação "Voltar ao Renova".
  Future<bool> _oferecerBolha(LeituraFotos leitura) async {
    final podeSobrepor = await RetornoCamera.temPermissao();
    final xiaomi = await Aparelho.ehXiaomi();
    final recusou = Preferencias.instancia.lerBool(RetornoCamera.chaveBolhaRecusada);
    if (podeSobrepor || xiaomi || recusou || _bolhaJaOferecida) {
      unawaited(_anotarAcessoFotos(leitura, momento: 'abertura', podeSobrepor: podeSobrepor));
      return false;
    }
    if (!mounted) return false;
    _bolhaJaOferecida = true;
    final liberar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.bubble_chart_rounded, color: CoresRenova.laranja, size: 40),
        title: const Text('Voltar rápido da câmera'),
        content: const Text('Para aparecer o botão "Voltar ao Renova" por cima da câmera do celular, '
            'libere "Mostrar sobre outros apps" para o Renova na próxima tela. '
            'A câmera abre sozinha quando você voltar.\n\n'
            'Sem isso, use a notificação "Voltar ao Renova" (puxe a barra de cima).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Usar sem a bolha')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Liberar')),
        ],
      ),
    );
    unawaited(_anotarAcessoFotos(leitura,
        momento: 'abertura',
        podeSobrepor: podeSobrepor,
        ofereceu: true,
        escolha: liberar == null ? 'fechou' : (liberar ? 'liberar' : 'sem_bolha')));
    if (liberar == true) {
      // Vai para as configurações e a câmera abre na volta (didChangeAppLifecycleState).
      _abrirCameraAoVoltar = true;
      await RetornoCamera.pedirPermissao();
      return true;
    }
    // Recusou de propósito: não pergunta nunca mais (até pedir em "Preparar o celular").
    // Fechou o diálogo sem escolher: não guarda nada, mas a câmera abre assim mesmo.
    if (liberar == false) await Preferencias.instancia.gravarAgora(RetornoCamera.chaveBolhaRecusada, true);
    return false;
  }

  /// Telemetria do acesso às fotos (rv_app_desempenho, tipo `acesso_fotos`): o que o Android e o plugin
  /// responderam DE VERDADE neste aparelho, na ida e na volta da câmera do celular. Sem dado de cliente.
  Future<void> _anotarAcessoFotos(
    LeituraFotos leitura, {
    required String momento,
    int? importadas,
    bool? podeSobrepor,
    bool ofereceu = false,
    String? escolha,
  }) async {
    // Guardado antes do await: a tela pode fechar no meio.
    final vistoria = widget.alvo.vistoriaId;
    Map<String, Object?>? info;
    try {
      info = await Aparelho.info();
    } catch (_) {
      info = null;
    }
    Telemetria.instancia.anotar('acesso_fotos', vistoria: vistoria, extra: {
      ...leitura.paraTelemetria(importadas: importadas, momento: momento),
      'android_sdk': ?info?['sdk'],
      'modelo': '${info?['fabricante'] ?? ''} ${info?['modelo'] ?? ''}'.trim(),
      'pode_sobrepor': ?podeSobrepor,
      'ofereceu': ofereceu,
      'escolha': ?escolha,
    });
  }

  /// Na volta da câmera do celular: a tela já está aqui; as fotos chegam aos poucos.
  /// Três passadas (na volta, 3 s e 10 s depois): a foto que o app de câmera ainda estava gravando
  /// (IS_PENDING) na primeira passada entra na seguinte. Só depois da última a saída sai do disco.
  Future<void> _importar() async {
    final saida = _saidaParaCamera!;
    _saidaParaCamera = null;
    final desde = _semFolga
        ? saida.subtract(const Duration(seconds: 2))
        : GaleriaCamera.janelaDe(GaleriaCamera.saidaPendente ??
            SaidaParaCamera(em: saida, vistoriaId: widget.alvo.vistoriaId, ambiente: '', itemId: '', item: ''));
    var total = await _passadaImportacao(desde, primeira: true);
    // Apaga logo na volta, com ele ainda nesta tela. Antes só no fim (10 s ou mais depois), quando muitas vezes já
    // estava na câmera de novo e o pedido do sistema não podia aparecer.
    await _esperarImportacoes();
    final naPrimeira = total;
    ResultadoVarredura? r;
    if (total > 0 && _saidaParaCamera == null) {
      if (await _oferecerGerenciarMidia(total)) {
        r = const ResultadoVarredura(); // foi ligar a chave: a volta ao app apaga
      } else {
        r = await GaleriaCamera.varrer(widget.servicos.banco, podePedirConfirmacao: true, voltaDaCamera: true);
      }
    }
    // Saiu de novo para a câmera (nesta tela ou em outro item, já com esta fechada)? Então a saída gravada é outra.
    SaidaParaCamera? outraSaida() {
      final p = GaleriaCamera.saidaPendente;
      return p != null && p.em.difference(saida).abs() > const Duration(milliseconds: 5) ? p : null;
    }

    if (widget.voltarAoItem &&
        total > 0 &&
        mounted &&
        _saidaParaCamera == null &&
        _avisoFotos == null &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      GaleriaCamera.telaImportando(widget.alvo.itemId, false);
      Navigator.pop(context);
    }
    DateTime? ate;
    for (final espera in const [Duration(seconds: 3), Duration(seconds: 7)]) {
      await Future<void>.delayed(espera);
      if (_saidaParaCamera != null) return; // saiu de novo para a câmera: a próxima volta continua
      ate ??= outraSaida()?.em;
      // As fotos tiradas depois da outra saída são do outro item: aqui só entram as de antes dela.
      final novas = await _passadaImportacao(desde, primeira: false, ate: ate);
      total += novas;
      if (!mounted && novas > 0) {
        await _esperarImportacoes();
        widget.aoGuardarPendentes?.call();
      }
    }
    if (ate != null || outraSaida() != null) {
      // Quem conclui a saída agora é o outro item.
      if (GaleriaCamera.saidaPendente?.itemId != widget.alvo.itemId) GaleriaCamera.telaImportando(widget.alvo.itemId, false);
      return;
    }
    await _conferirDepoisDaCamera(total);
    await _esperarImportacoes();
    if (outraSaida() != null) return;
    await GaleriaCamera.concluirSaida();
    GaleriaCamera.telaImportando(widget.alvo.itemId, false);
    // O que ainda ficou na galeria (desta e de vistorias antigas): tenta de novo agora.
    // Quem acabou de recusar não é perguntado de novo por nada: só se chegou foto nova depois.
    if (r == null || r.gerenciarMidia == true || total > naPrimeira) {
      r = await GaleriaCamera.varrer(widget.servicos.banco, podePedirConfirmacao: true, voltaDaCamera: true);
    }
    GaleriaCamera.registrarTelemetria('volta_camera', 'listadas=$total $folgaTelemetria ${r.resumo}');
    if (r.sobraram > 0) {
      _avisar('As fotos já estão no Renova, mas ${r.sobraram} ainda ${r.sobraram == 1 ? 'ficou' : 'ficaram'} na galeria. '
          'Libere "Gerenciar mídia" em Preparar o celular para o Renova apagar sem perguntar; '
          'o app tenta de novo sozinho a cada abertura.');
    }
  }

  /// Na volta da câmera do celular, o único momento em que vale avisar: [novas] é quantas fotos novas a
  /// galeria entregou. Se entraram fotos, não avisa nada. Se não entrou nenhuma E o acesso é parcial ou
  /// negado, o aviso fica FIXO no item (com "Abrir permissões" e "Importar da galeria"), porque é aí que
  /// o vistoriador precisa decidir — e não antes, barrando a câmera.
  Future<void> _conferirDepoisDaCamera(int novas) async {
    final leitura = await ImportadorGaleria.conferirAcesso();
    unawaited(_anotarAcessoFotos(leitura, momento: 'volta', importadas: novas));
    final aviso = avisoDepoisDaCamera(acesso: leitura.acesso, novas: novas);
    if (!mounted) return;
    setState(() {
      _acessoFotos = leitura.acesso;
      _avisoFotos = aviso;
    });
    // Em "Selecionar fotos" e sem nenhuma foto nova (o caso do Xiaomi do Tiago na 340): não deixa o
    // vistoriador na mão nem espera ele achar o botão — abre DIRETO o seletor do sistema para ele marcar as
    // fotos que acabou de tirar. O aviso fixo, com os dois botões, continua na tela do mesmo jeito.
    if (!_seletorAutomaticoJaAberto && abrirSeletorNaVolta(acesso: leitura.acesso, importadas: novas)) {
      _seletorAutomaticoJaAberto = true;
      await _importarDaGaleria();
      return;
    }
    // Sem problema de permissão e sem foto: pode ter sido só uma saída sem tirar foto.
    if (aviso == null && novas == 0) _avisar('Nenhuma foto nova da câmera do celular.');
  }

  /// Botão "Importar da galeria" do aviso fixo: no Android 14+ em "Selecionar fotos", o vistoriador
  /// entrega ao Renova as fotos que acabou de tirar e elas entram por uma nova passada de importação.
  Future<void> _importarDaGaleria() async {
    await ImportadorGaleria.escolherFotosDoSistema();
    if (!mounted) return;
    final desde = GaleriaCamera.janelaDe(GaleriaCamera.saidaPendente ??
        SaidaParaCamera(
            em: DateTime.now().subtract(const Duration(hours: 12)),
            vistoriaId: widget.alvo.vistoriaId,
            ambiente: '',
            itemId: '',
            item: ''));
    final novas = await _passadaImportacao(desde, primeira: true);
    if (!mounted) return;
    if (novas > 0) {
      setState(() => _avisoFotos = null);
    } else {
      _avisar('Nenhuma foto nova entrou. Toque em "Abrir permissões" e siga: $caminhoPermitirTudo.');
    }
  }

  Future<void> _esperarImportacoes() async {
    final limite = DateTime.now().add(const Duration(minutes: 3));
    while (_importacoesEmCurso > 0 && DateTime.now().isBefore(limite)) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
  }

  int _importacoesEmCurso = 0;

  /// Uma passada: lista o que é novo e importa. Devolve quantas mídias achou.
  Future<int> _passadaImportacao(DateTime desde, {required bool primeira, DateTime? ate}) async {
    if (primeira && mounted) setState(() => _procurando = true);
    final List<AssetEntity> novas;
    try {
      final todas = await _importador.fotosNovasDesde(desde, vistoriaId: widget.alvo.vistoriaId);
      novas = ate == null ? todas : [for (final a in todas) if (a.createDateTime.isBefore(ate)) a];
    } catch (e) {
      if (mounted) setState(() => _procurando = false);
      if (primeira) _avisar('Falha ao ler a galeria: $e');
      return 0;
    }
    if (mounted && primeira) setState(() => _procurando = false);
    // Galeria vazia por falta de permissão: quem avisa é [_conferirDepoisDaCamera], com o aviso fixo
    // (antes saía um snackbar aqui, que sumia antes de o vistoriador ler).
    if (novas.isEmpty) return 0;
    if (mounted) {
      setState(() {
        if (_aImportar == 0) _loteTotal = 0;
        _aImportar += novas.length;
        _loteTotal += novas.length;
      });
    }
    _importacoesEmCurso++;
    var prontas = 0;
    var falhas = 0;
    var escondidas = 0;
    // Fotos da câmera do celular: sem o movimento do disparo (o Renova estava
    // por trás), pouca nitidez pode ser parede lisa. Não recusa: avisa no fim.
    var talvezTremidas = 0;
    late final StreamSubscription<FotoSalva> inscricao;
    inscricao = _importador
        .importar(novas,
            vistoriaId: widget.alvo.vistoriaId,
            ambiente: widget.alvo.ambienteNome,
            item: widget.alvo.itemNome,
            itemId: widget.alvo.itemId)
        .listen(
      (foto) {
        if (foto.oculta) {
          // Preta ou com mão: guardada escondida (fora da vistoria) só para sair da galeria.
          escondidas++;
          if (mounted) setState(() => _aImportar--);
          return;
        }
        prontas++;
        if (!foto.ehVideo && fotoTalvezTremida(foto.nitidez ?? 0)) talvezTremidas++;
        if (!mounted) return;
        // Entra na grade na hora, sem reler o banco; os grupos de repetidas
        // chegam no fim (onDone relê uma vez).
        setState(() {
          _aImportar--;
          _fotos = acrescentarFoto(_fotos, foto);
        });
      },
      onError: (Object e, StackTrace p) {
        falhas++;
        RelatorioErros.instancia.registrar(e, p, origem: 'galeria');
        if (mounted) setState(() => _aImportar--);
      },
      onDone: () async {
        _importacoes.remove(inscricao);
        // Foto de vistoria não fica na galeria: já está na pasta do app (SHA-256 conferido), então tira de lá.
        await GaleriaCamera.varrer(widget.servicos.banco);
        _importacoesEmCurso--;
        GaleriaCamera.registrarTelemetria(
            'importacao', 'prontas=$prontas escondidas=$escondidas falhas=$falhas');
        if (!mounted) return;
        _carregar();
        final tremidas = talvezTremidas == 0
            ? ''
            : ' ${talvezTremidas == 1 ? '1 pode ter saído tremida' : '$talvezTremidas podem ter saído tremidas'}: '
                'confira e, se precisar, tire de novo com o celular parado.';
        final recusadas = escondidas == 0
            ? ''
            : ' ${escondidas == 1 ? '1 saiu preta ou com a mão na frente e ficou guardada fora da vistoria' : '$escondidas saíram pretas ou com a mão na frente e ficaram guardadas fora da vistoria'}.';
        final base = '$prontas ${prontas == 1 ? 'foto importada' : 'fotos importadas'}';
        _avisar(falhas > 0
            ? '$base; $falhas não deu para importar agora (o app tenta de novo).$recusadas$tremidas'
            : (tremidas.isNotEmpty || recusadas.isNotEmpty)
                ? '$base.$recusadas$tremidas'
                : '$base. Toque e segure para marcar o que cada uma mostra.');
      },
    );
    _importacoes.add(inscricao);
    return novas.length;
  }

  Future<void> _opcoesFoto(FotoSalva foto) async {
    final grupo = _tamanhoGrupo(foto);
    final acao = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!foto.ehVideo)
            ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('Editar (riscar, circular, marcar defeito)'),
                onTap: () => Navigator.pop(ctx, 'editar')),
          if (!foto.ehVideo)
            ListTile(leading: const Icon(Icons.sell_rounded), title: const Text('Marcar o que a foto mostra'),
                onTap: () => Navigator.pop(ctx, 'marcar')),
          if (grupo > 1)
            ListTile(leading: const Icon(Icons.burst_mode_rounded), title: Text('Ver as $grupo iguais / separar'),
                onTap: () => Navigator.pop(ctx, 'grupo')),
          ListTile(leading: const Icon(Icons.delete_outline_rounded), title: const Text('Excluir'),
              onTap: () => Navigator.pop(ctx, 'excluir')),
        ]),
      ),
    );
    if (!mounted) return;
    switch (acao) {
      case 'editar':
        await _editar(foto);
      case 'marcar':
        final e = await escolherMarcacao(context,
            texto: widget.alvo.texto, exigeCantos: widget.alvo.exigeCantos, atual: foto.marcacao);
        if (e != null) {
          await widget.servicos.banco.marcarFoto(foto.id, e.valor);
          _carregar();
        }
      case 'grupo':
        await _verGrupo(foto);
      case 'excluir':
        // Dá para desfazer (botão Desfazer da vistoria, últimas 3 ações): o arquivo fica até lá.
        await Desfazer.excluirFoto(widget.servicos.banco, foto, 'Excluir ${foto.ehVideo ? 'vídeo' : 'foto'} de ${foto.item}');
        if (foto.grupoId == foto.id) await widget.servicos.banco.desagrupar(foto.id);
        _carregar();
    }
  }

  /// Editor em 1 toque: fecha na hora ao salvar e grava por trás.
  Future<void> _editar(FotoSalva foto) async {
    final nova = await editarFoto(context, widget.servicos, foto);
    if (nova != null && mounted) _carregar();
  }

  Future<void> _verGrupo(FotoSalva rep) async {
    final membros = _fotos.where((f) => f.grupoId == rep.grupoId).toList();
    final separar = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${membros.length} fotos iguais', style: Theme.of(ctx).textTheme.titleMedium),
            Text('A vistoria usa a mais nítida (marcada). As outras ficam guardadas.',
                style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
            const SizedBox(height: 12),
            SizedBox(
              height: 110,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: membros.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(children: [
                    Image.file(File(membros[i].miniatura),
                        height: 110,
                        fit: BoxFit.fitHeight,
                        cacheHeight: 300,
                        errorBuilder: (_, _, _) => ImagemFoto(membros[i], miniatura: true, width: 110, height: 110)),
                    if (membros[i].id == rep.grupoId)
                      Positioned(top: 6, left: 6, child: Selo('MAIS NÍTIDA', cor: Colors.white, fundo: CoresRenova.okForte)),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.call_split_rounded),
                label: const Text('Não são iguais: separar'),
              ),
            ),
          ]),
        ),
      ),
    );
    if (separar == true) {
      await widget.servicos.banco.desagrupar(rep.grupoId!);
      _carregar();
    }
  }

  void _verFoto(FotoSalva f, List<FotoSalva> visiveis) => Navigator.push(context, MaterialPageRoute(
          builder: (_) => VisualizadorFotosPage(servicos: widget.servicos, fotos: visiveis, inicial: visiveis.indexOf(f))))
      .then((_) => _carregar());

  @override
  Widget build(BuildContext context) {
    final fotos = _fotos.where((f) => !f.ehVideo).toList();
    final conf = conferir(
        texto: widget.alvo.texto, marcacoes: [for (final f in fotos) f.marcacao], exigeCantos: widget.alvo.exigeCantos);
    final visiveis = _visiveis;
    final videos = _fotos.length - fotos.length;
    // Miniatura decodificada no tamanho da célula (3 colunas), nunca a foto inteira.
    final larguraCelula = (MediaQuery.sizeOf(context).width - 48) / 3;
    final cache = (larguraCelula * MediaQuery.devicePixelRatioOf(context)).round().clamp(120, 480);
    final itens = visiveis.length + _aImportar;
    if (_soCamera) return const Scaffold(backgroundColor: Colors.black);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Cabecalho(
              titulo: widget.alvo.itemNome,
              subtitulo: '${widget.alvo.ambienteNome} · ${fotos.length} fotos · $videos vídeos',
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _procurando || _aImportar > 0
                  ? _ProgressoImportacao(procurando: _procurando, faltam: _aImportar, total: _loteTotal)
                  : const SizedBox(width: double.infinity),
            ),
            if (_avisoFotos != null)
              _AvisoAcessoFotos(
                texto: _avisoFotos!,
                mostrarImportar: _acessoFotos == AcessoFotos.parcial,
                aoAbrirPermissoes: ImportadorGaleria.abrirPermissoes,
                aoImportar: _importarDaGaleria,
              ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: PainelConferencia(conferencia: conf)),
            Expanded(
              child: !_carregou
                  ? const Center(child: CircularProgressIndicator(color: CoresRenova.laranja))
                  : itens == 0
                      ? const _SemFotos()
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
                          itemCount: itens,
                          itemBuilder: (_, i) {
                            if (i >= visiveis.length) return const _FotoChegando();
                            final f = visiveis[i];
                            return _Miniatura(
                              key: ValueKey(f.id),
                              foto: f,
                              grupo: _tamanhoGrupo(f),
                              cacheLargura: cache,
                              aoTocar: () => _verFoto(f, visiveis),
                              aoOpcoes: () => _opcoesFoto(f),
                              aoGrupo: () => _verGrupo(f),
                              aoEditar: f.ehVideo ? null : () => _editar(f),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (widget.temProximo)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(backgroundColor: CoresRenova.painel),
                onPressed: () => Navigator.pop(context, 'proximo'),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Próximo item'),
              ),
            ),
          ),
        BarraFlutuante(children: [
          if (Platform.isAndroid)
            AcaoBarra(Icons.photo_camera_back_rounded, '0,6×', _procurando ? null : _abrirGrandeAngular),
          AcaoBarra(Icons.videocam_rounded, 'Vídeo', () => _abrirCamera(video: true)),
          AcaoBarra(Icons.camera_alt_rounded, 'Câmera', _abrirCamera, destaque: true, flex: 2),
        ]),
      ]),
    );
  }
}

/// Aviso FIXO (não some como o snackbar) quando a câmera do celular voltou sem nenhuma foto nova por falta
/// de acesso às fotos. Só aparece DEPOIS da câmera, nunca antes: o 0,6× nunca barra o vistoriador.
class _AvisoAcessoFotos extends StatelessWidget {
  final String texto;
  final bool mostrarImportar;
  final Future<void> Function() aoAbrirPermissoes;
  final Future<void> Function() aoImportar;

  const _AvisoAcessoFotos({
    required this.texto,
    required this.mostrarImportar,
    required this.aoAbrirPermissoes,
    required this.aoImportar,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(color: CoresRenova.laranjaSuave, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.photo_library_outlined, size: 18, color: CoresRenova.laranja),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: CoresRenova.laranjaEscuro),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              TextButton.icon(
                onPressed: aoAbrirPermissoes,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Abrir permissões'),
              ),
              if (mostrarImportar)
                TextButton.icon(
                  onPressed: aoImportar,
                  icon: const Icon(Icons.collections_rounded, size: 18),
                  label: const Text('Importar da galeria'),
                ),
            ]),
          ]),
        ),
      );
}

/// Faixa "Trazendo fotos da câmera" com o progresso do lote.
class _ProgressoImportacao extends StatelessWidget {
  final bool procurando;
  final int faltam;
  final int total;

  const _ProgressoImportacao({required this.procurando, required this.faltam, required this.total});

  @override
  Widget build(BuildContext context) {
    final prontas = total - faltam;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(color: CoresRenova.laranjaSuave, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SizedBox(
                width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: CoresRenova.laranja)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                procurando ? 'Procurando as fotos novas…' : 'Trazendo fotos da câmera · $prontas de $total',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: CoresRenova.laranjaEscuro),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: procurando || total == 0 ? null : prontas / total,
              minHeight: 5,
              color: CoresRenova.laranja,
              backgroundColor: CoresRenova.painel,
            ),
          ),
        ]),
      ),
    );
  }
}

class _SemFotos extends StatelessWidget {
  const _SemFotos();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.photo_library_outlined, size: 52, color: CoresRenova.azul),
            SizedBox(height: 10),
            Text('Nenhuma foto ainda', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            SizedBox(height: 4),
            Text('Toque em Câmera para fotografar em sequência\nou em 0,6× para o ângulo bem aberto.',
                textAlign: TextAlign.center, style: TextStyle(color: CoresRenova.apagado)),
          ]),
        ),
      );
}

/// Lugar de uma foto da câmera do celular que ainda está sendo preparada.
class _FotoChegando extends StatelessWidget {
  const _FotoChegando();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [CoresRenova.azulSuave, CoresRenova.laranjaSuave]),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: CoresRenova.laranja)),
          SizedBox(height: 8),
          Text('Preparando', style: TextStyle(fontSize: 11, color: CoresRenova.apagado, fontWeight: FontWeight.w500)),
        ]),
      );
}

/// Uma célula da grade: miniatura pronta (~240 px), selo de repetidas e "…".
class _Miniatura extends StatelessWidget {
  final FotoSalva foto;
  final int grupo;
  final int cacheLargura;
  final VoidCallback aoTocar;
  final VoidCallback aoOpcoes;
  final VoidCallback aoGrupo;
  final VoidCallback? aoEditar;

  const _Miniatura({
    super.key,
    required this.foto,
    required this.grupo,
    required this.cacheLargura,
    required this.aoTocar,
    required this.aoOpcoes,
    required this.aoGrupo,
    this.aoEditar,
  });

  @override
  Widget build(BuildContext context) {
    final f = foto;
    return GestureDetector(
      onTap: aoTocar,
      onLongPress: aoOpcoes,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(fit: StackFit.expand, children: [
          if (f.ehVideo)
            Container(
              color: CoresRenova.marinho,
              child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 40),
            )
          else ...[
            // Foto inteira dentro do quadrado (sem corte), sobre um fundo neutro.
            ColoredBox(color: CoresRenova.linha),
            Image.file(
              File(f.miniatura),
              fit: BoxFit.contain,
              cacheWidth: cacheLargura,
              gaplessPlayback: true,
              filterQuality: FilterQuality.low,
              // Fundo suave enquanto decodifica; depois entra com um leve fade.
              frameBuilder: (_, filho, quadro, sincrono) => sincrono
                  ? filho
                  : AnimatedOpacity(
                      opacity: quadro == null ? 0 : 1,
                      duration: const Duration(milliseconds: 180),
                      child: filho,
                    ),
              // Arquivo não está mais no celular (liberado após confirmado na
              // nuvem, ou vistoria de outro celular): baixa a miniatura do servidor.
              errorBuilder: (_, _, _) => ImagemFoto(f, miniatura: true),
            ),
          ],
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(6, 3, aoEditar != null ? 36 : 6, 3),
              decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87])),
              child: Text(
                  f.ehVideo
                      ? 'Vídeo · ${((f.duracaoMs ?? 0) / 1000).round()}s'
                      : (f.marcacao ?? formatarHora(f.capturadaEm)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
            ),
          ),
          if (grupo > 1)
            Positioned(
              top: 6,
              left: 6,
              child: GestureDetector(
                onTap: aoGrupo,
                child: Selo('+${grupo - 1}', cor: Colors.white, fundo: CoresRenova.azulForte, icone: Icons.burst_mode_rounded),
              ),
            ),
          if (aoEditar != null)
            Positioned(
              bottom: 4,
              right: 4,
              child: ValueListenableBuilder(
                valueListenable: edicoesEmAndamento,
                builder: (_, edicoes, _) => GestureDetector(
                  onTap: edicoes.containsKey(f.id) ? null : aoEditar,
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: CoresRenova.laranja,
                    child: edicoes.containsKey(f.id)
                        ? const SizedBox(
                            width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.edit_rounded, size: 15, color: Colors.white),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: aoOpcoes,
              child: const CircleAvatar(
                  radius: 14, backgroundColor: Colors.black45, child: Icon(Icons.more_horiz, size: 16, color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Quadro "fotos × texto": cantos em X, o que o texto cita sem foto e foto sem texto.
class PainelConferencia extends StatelessWidget {
  final Conferencia conferencia;

  const PainelConferencia({super.key, required this.conferencia});

  @override
  Widget build(BuildContext context) {
    final c = conferencia;
    final linhas = <(IconData, Color, String)>[
      if (c.exigeCantos)
        c.cantosCompletos
            ? (Icons.check_circle_rounded, CoresRenova.ok, 'Fotos em X: 4 cantos ✓ (pode tirar mais)')
            : (Icons.crop_free_rounded, CoresRenova.aviso, 'Fotos em X: ${c.cantosFeitos} de $cantosPorItem cantos'),
      for (final f in c.faltamFotos) (Icons.photo_camera_rounded, CoresRenova.pendente, 'O texto cita "${nomeCitado(f)}": falta foto'),
      for (final f in c.faltaNoTexto) (Icons.edit_note_rounded, CoresRenova.pendente, 'Foto de "${nomeCitado(f)}": descreva no texto'),
      if (c.totalFotos > 0 && c.bate && c.cantosCompletos)
        (Icons.verified_rounded, CoresRenova.ok, 'Fotos e texto batem'),
    ];
    if (linhas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Cartao(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          children: [
            for (final (icone, cor, texto) in linhas)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(icone, size: 18, color: cor),
                  const SizedBox(width: 8),
                  Expanded(child: Text(texto, style: const TextStyle(fontSize: 13))),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
