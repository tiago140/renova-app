part of 'camera_sequencia_page.dart';

/// Flash da câmera, na ordem em que o botão alterna (como na câmera do celular).
enum ModoFlash { desligado, automatico, ligado }

extension on ModoFlash {
  IconData get icone => switch (this) {
        ModoFlash.automatico => Icons.flash_auto_rounded,
        ModoFlash.ligado => Icons.flash_on_rounded,
        ModoFlash.desligado => Icons.flash_off_rounded,
      };

  String get rotulo => switch (this) {
        ModoFlash.automatico => 'Flash automático',
        ModoFlash.ligado => 'Flash ligado',
        ModoFlash.desligado => 'Flash desligado',
      };

  ModoFlash get proximo => ModoFlash.values[(index + 1) % ModoFlash.values.length];

  /// No vídeo, "ligado" acende a lanterna; automático não existe.
  FlashMode paraCamera({required bool video}) => switch (this) {
        ModoFlash.automatico => video ? FlashMode.off : FlashMode.auto,
        ModoFlash.ligado => video ? FlashMode.torch : FlashMode.always,
        ModoFlash.desligado => FlashMode.off,
      };
}

/// "1,4×"
String rotuloZoom(double z) => '${z.toStringAsFixed(1).replaceAll('.', ',')}×';

/// A tela da câmera em si (sem plugin): visor de ponta a ponta, disparador
/// branco grande embaixo, última foto à esquerda e "Pronto (N)" à direita.
/// O [visor] vem pronto (a prévia da câmera, ou uma imagem nos testes/prints).
/// Nada aqui fala com a câmera: só desenha e devolve os toques.
class TelaCamera extends StatelessWidget {
  /// Prévia da câmera já preenchendo a área (nulo = abrindo).
  final Widget? visor;
  final bool falhou;
  final VoidCallback? aoTentarDeNovo;

  final String itemNome;

  /// Dica curta abaixo do nome (ex.: "Fotos em X: 2/4").
  final String? dica;

  /// O que a próxima foto vai mostrar (toque troca) e o que ainda falta.
  final String? proximaFoto;
  final String? faltas;

  final bool modoVideo;
  final bool gravandoVideo;
  final Duration? tempoVideo;
  final bool pausado;
  final VoidCallback? aoPausar;
  final VoidCallback? aoDescartar;
  final Duration duracaoMaxima;
  final bool temProximo;

  /// Estabilizador armado esperando o celular firmar (0..1 = firmeza).
  final bool armado;
  final double firmeza;
  final bool estabilizador;
  final bool grade;

  /// Ditado por voz na câmera (03/12/2026): nulo = sem o botão (sem item para escrever).
  final bool? ditando;
  final String ditadoTexto;
  final VoidCallback? aoDitar;
  final ModoFlash flash;

  /// Fotos em X: quais cantos (1–4) já foram feitos; nulo = item sem cantos.
  final Set<int>? cantosFeitos;

  final List<OpcaoLente> lentes;
  final OpcaoLente? lente;

  /// Aparelho que esconde a grande-angular dos apps: mostra 0,6× da câmera do celular.
  final bool grandePeloCelular;

  /// Zoom enquanto a pessoa faz pinça (mostra o número grande no meio).
  final double? zoomAoVivo;

  final int fotos;
  final Widget? miniatura;
  final bool processando;

  final Offset? pontoFoco;
  final bool clarao;

  /// Rotação do celular (0/90/180/270): os ícones giram junto.
  final int graus;

  final VoidCallback aoFechar;
  final VoidCallback aoPronto;
  final VoidCallback? aoProximo;
  final VoidCallback aoDisparar;
  final VoidCallback aoFlash;
  final VoidCallback aoGrade;
  final VoidCallback aoEstabilizador;
  final ValueChanged<bool> aoTrocarModo;
  final ValueChanged<OpcaoLente> aoLente;
  final VoidCallback? aoGrandePeloCelular;
  final VoidCallback? aoMiniatura;
  final VoidCallback? aoMarcacao;
  final void Function(Offset ponto, Size area)? aoTocarVisor;
  final VoidCallback? aoPincaInicio;
  final void Function(double escala, int dedos)? aoPinca;
  final VoidCallback? aoPincaFim;

  const TelaCamera({
    super.key,
    required this.visor,
    this.falhou = false,
    this.aoTentarDeNovo,
    required this.itemNome,
    this.dica,
    this.proximaFoto,
    this.faltas,
    this.modoVideo = false,
    this.gravandoVideo = false,
    this.tempoVideo,
    this.pausado = false,
    this.aoPausar,
    this.aoDescartar,
    this.duracaoMaxima = const Duration(seconds: 15),
    this.temProximo = false,
    this.armado = false,
    this.firmeza = 1,
    this.estabilizador = true,
    this.grade = false,
    this.flash = ModoFlash.desligado,
    this.cantosFeitos,
    this.lentes = const [],
    this.lente,
    this.grandePeloCelular = false,
    this.zoomAoVivo,
    this.fotos = 0,
    this.miniatura,
    this.processando = false,
    this.pontoFoco,
    this.clarao = false,
    this.graus = 0,
    required this.aoFechar,
    required this.aoPronto,
    this.aoProximo,
    required this.aoDisparar,
    required this.aoFlash,
    required this.aoGrade,
    this.ditando,
    this.ditadoTexto = '',
    this.aoDitar,
    required this.aoEstabilizador,
    required this.aoTrocarModo,
    required this.aoLente,
    this.aoGrandePeloCelular,
    this.aoMiniatura,
    this.aoMarcacao,
    this.aoTocarVisor,
    this.aoPincaInicio,
    this.aoPinca,
    this.aoPincaFim,
  });

  static const _vidro = Color(0x66000000);
  static const _vermelho = Color(0xFFE53935);

  /// Ícones e textos curtos giram junto com o celular (a tela fica em pé).
  Widget _gira(Widget w) => AnimatedRotation(
        turns: -graus / 360,
        duration: const Duration(milliseconds: 250),
        child: w,
      );

  @override
  Widget build(BuildContext context) {
    final deitado = MediaQuery.sizeOf(context).aspectRatio > 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: Colors.black,
        child: Stack(fit: StackFit.expand, children: [
          _camadaVisor(),
          // Clarão do disparo: aparece no toque e some rápido (só opacidade, leve).
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: clarao ? 0.85 : 0,
              duration: Duration(milliseconds: clarao ? 0 : 160),
              child: const ColoredBox(color: Colors.white),
            ),
          ),
          if (falhou) _falha() else deitado ? _controlesDeitado(context) : _controlesEmPe(context),
        ]),
      ),
    );
  }

  // ---------- Visor ----------

  Widget _camadaVisor() => LayoutBuilder(
        builder: (_, area) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: aoTocarVisor == null ? null : (d) => aoTocarVisor!(d.localPosition, area.biggest),
          onScaleStart: aoPinca == null ? null : (_) => aoPincaInicio?.call(),
          onScaleUpdate: aoPinca == null ? null : (d) => aoPinca!(d.scale, d.pointerCount),
          onScaleEnd: aoPinca == null ? null : (_) => aoPincaFim?.call(),
          child: Stack(fit: StackFit.expand, children: [
            ClipRect(child: visor ?? const SizedBox.shrink()),
            if (grade) const IgnorePointer(child: CustomPaint(painter: _PintorGrade())),
            if (pontoFoco case final p?)
              Positioned(
                left: p.dx - 36,
                top: p.dy - 36,
                child: const IgnorePointer(child: _AnelFoco()),
              ),
          ]),
        ),
      );

  Widget _falha() => SafeArea(
        child: Stack(children: [
          Positioned(top: 8, left: 8, child: _redondo(Icons.close_rounded, 'Fechar', aoFechar)),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.no_photography_rounded, color: Colors.white70, size: 56),
                const SizedBox(height: 16),
                const Text('Não foi possível abrir a câmera.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('Feche outros apps que usam a câmera e tente de novo.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 20),
                if (aoTentarDeNovo != null)
                  FilledButton(
                    onPressed: aoTentarDeNovo,
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(180, 56)),
                    child: const Text('Tentar de novo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
          ),
        ]),
      );

  // ---------- Controles ----------

  Widget _controlesEmPe(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Column(children: [
      _barraTopo(pad.top),
      Expanded(child: _meio()),
      _painelBaixo(pad.bottom),
    ]);
  }

  /// Celular deitado (tablet ou tela que gira): controles numa coluna à direita.
  Widget _controlesDeitado(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Row(children: [
      Expanded(
        child: Column(children: [
          _barraTopo(pad.top),
          Expanded(child: _meio()),
          Padding(
            padding: EdgeInsets.only(bottom: pad.bottom + 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [_lentesEGuia(), _abasModo()]),
          ),
        ]),
      ),
      Container(
        width: 132 + pad.right,
        padding: EdgeInsets.fromLTRB(8, pad.top + 12, pad.right + 8, pad.bottom + 12),
        color: _vidro,
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _botaoPronto(),
          _Disparador(modoVideo: modoVideo, gravando: gravandoVideo, armado: armado, aoTocar: aoDisparar),
          _miniatura(),
        ]),
      ),
    ]);
  }

  Widget _barraTopo(double topo) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000)]),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, topo + 6, 8, 14),
          child: Row(children: [
            _redondo(Icons.close_rounded, 'Fechar', aoFechar),
            const SizedBox(width: 8),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(itemNome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                if (dica != null)
                  Text(dica!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
              ]),
            ),
            const SizedBox(width: 8),
            _redondo(flash.icone, flash.rotulo, aoFlash, destaque: flash != ModoFlash.desligado),
          ]),
        ),
      );

  /// Faixa do meio (sobre o visor): cantos em X, botões laterais e avisos.
  /// Só os botões recebem toque; o resto deixa passar para o foco/pinça.
  Widget _meio() => Stack(children: [
        if (cantosFeitos case final feitos? when !modoVideo) ..._cantos(feitos),
        Positioned(
          top: 4,
          right: 8,
          child: Column(children: [
            _redondo(grade ? Icons.grid_on_rounded : Icons.grid_off_rounded, grade ? 'Esconder grade' : 'Mostrar grade',
                aoGrade,
                destaque: grade),
            if (ditando case final d?) ...[
              const SizedBox(height: 10),
              _redondo(d ? Icons.mic_rounded : Icons.mic_none_rounded, d ? 'Parar o ditado' : 'Ditar enquanto fotografa',
                  modoVideo ? null : aoDitar,
                  destaque: d),
            ],
            if (!modoVideo) ...[
              const SizedBox(height: 10),
              _redondo(estabilizador ? Icons.back_hand_rounded : Icons.do_not_touch_rounded,
                  estabilizador ? 'Esperar firmar: ligado' : 'Esperar firmar: desligado', aoEstabilizador,
                  destaque: estabilizador),
            ],
          ]),
        ),
        if (ditando == true && !modoVideo)
          Positioned(left: 12, right: 76, bottom: 8, child: IgnorePointer(child: _faixaDitado())),
        if (gravandoVideo)
          Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                _contadorVideo(),
                const SizedBox(height: 8),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  _pilulaVideo(pausado ? Icons.play_arrow_rounded : Icons.pause_rounded, pausado ? 'Continuar' : 'Pausar', aoPausar),
                  const SizedBox(width: 10),
                  _pilulaVideo(Icons.delete_outline_rounded, 'Descartar', aoDescartar),
                ]),
              ]))),
        if (armado && !modoVideo)
          Positioned(top: 8, left: 0, right: 0, child: IgnorePointer(child: Center(child: _gira(_pilulaFirme())))),
        if (zoomAoVivo case final z?)
          Center(
            child: IgnorePointer(
              child: _gira(Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(color: _vidro, borderRadius: BorderRadius.circular(999)),
                child: Text(rotuloZoom(z),
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              )),
            ),
          ),
      ]);

  Widget _painelBaixo(double baixo) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x8C000000), Color(0xB3000000)],
              stops: [0, 0.35, 1]),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, baixo + 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _lentesEGuia(),
            _abasModo(),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: _miniatura())),
              const SizedBox(width: 12),
              _Disparador(modoVideo: modoVideo, gravando: gravandoVideo, armado: armado, aoTocar: aoDisparar),
              const SizedBox(width: 12),
              Expanded(child: Align(alignment: Alignment.centerRight, child: _botaoPronto())),
            ]),
          ]),
        ),
      );

  Widget _lentesEGuia() => Column(mainAxisSize: MainAxisSize.min, children: [
        if (lentes.length > 1 || grandePeloCelular) ...[_seletorLentes(), const SizedBox(height: 10)],
        if (!modoVideo && proximaFoto != null) ...[_pilulaMarcacao(), const SizedBox(height: 6)],
      ]);

  Widget _abasModo() => Row(children: [
        const Expanded(child: SizedBox()),
        for (final (video, rotulo) in [(false, 'FOTO'), (true, 'VÍDEO')])
          Semantics(
            button: true,
            selected: modoVideo == video,
            label: video ? 'Modo vídeo' : 'Modo foto',
            child: InkResponse(
              onTap: () => aoTrocarModo(video),
              radius: 36,
              child: Container(
                constraints: const BoxConstraints(minWidth: 72, minHeight: 48),
                alignment: Alignment.center,
                child: Text(rotulo,
                    style: TextStyle(
                        color: modoVideo == video ? const Color(0xFFFFD60A) : Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        letterSpacing: 1.2,
                        shadows: const [Shadow(color: Colors.black54, blurRadius: 4)])),
              ),
            ),
          ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: temProximo && aoProximo != null
                ? TextButton(
                    onPressed: aoProximo,
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(56, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 6)),
                    child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Próximo item ›',
                            maxLines: 1,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                shadows: [Shadow(color: Colors.black54, blurRadius: 4)]))),
                  )
                : const SizedBox(),
          ),
        ),
      ]);

  Widget _miniatura() => Semantics(
        button: true,
        label: 'Ver as fotos',
        child: GestureDetector(
          onTap: gravandoVideo ? null : aoMiniatura,
          child: _gira(Container(
            width: 60,
            height: 60,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              border: Border.all(color: Colors.white, width: 2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(fit: StackFit.expand, children: [
              miniatura ?? const Icon(Icons.photo_rounded, color: Colors.white38),
              if (processando)
                const Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: EdgeInsets.all(4),
                    child: SizedBox.square(
                        dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  ),
                ),
            ]),
          )),
        ),
      );

  Widget _botaoPronto() => Semantics(
        button: true,
        label: 'Pronto, $fotos fotos',
        child: Material(
          color: Colors.white,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: aoPronto,
            child: Container(
              constraints: const BoxConstraints(minWidth: 88, minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(fotos > 0 ? 'Pronto ($fotos)' : 'Pronto',
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
          ),
        ),
      );

  Widget _pilulaMarcacao() => Semantics(
        button: true,
        label: 'Trocar o que a próxima foto mostra',
        child: Material(
          color: _vidro,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: aoMarcacao,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.sell_rounded, size: 16, color: Color(0xFFFFD60A)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('Próxima foto: $proximaFoto',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                  ),
                  const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 20),
                ]),
                if (faltas case final f? when f.isNotEmpty)
                  Text(f,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ),
          ),
        ),
      );

  Widget _seletorLentes() => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: _vidro, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (grandePeloCelular)
            // Celular que não libera a 0,5 para o app: abre a câmera do próprio celular (fotos voltam sozinhas).
            _chipLente('Celular', selecionada: false, aoTocar: gravandoVideo ? null : aoGrandePeloCelular, externa: true),
          for (final l in lentes)
            _chipLente(l.rotulo, selecionada: l == lente, aoTocar: () => aoLente(l)),
        ]),
      );

  Widget _chipLente(String rotulo, {required bool selecionada, VoidCallback? aoTocar, bool externa = false}) =>
      Semantics(
        button: true,
        selected: selecionada,
        label: externa ? 'Grande-angular pela câmera do celular' : 'Lente $rotulo×',
        child: GestureDetector(
          onTap: aoTocar,
          child: Container(
            width: 52,
            height: 52,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selecionada ? const Color(0x33FFFFFF) : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: _gira(Text(selecionada ? '$rotulo×' : rotulo,
                style: TextStyle(
                    color: selecionada ? const Color(0xFFFFD60A) : Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: selecionada ? 15 : (externa ? 10.5 : 13.5)))),
          ),
        ),
      );

  Widget _pilulaFirme() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: _vidro, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle, size: 12, color: Color.lerp(CoresRenova.defeito, CoresRenova.okClaro, firmeza)),
          const SizedBox(width: 8),
          const Text('Segure firme…', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _pilulaVideo(IconData icone, String rotulo, VoidCallback? aoTocar) => Semantics(
        button: true,
        label: rotulo,
        child: Material(
          color: _vidro,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: aoTocar,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icone, color: Colors.white, size: 22),
                const SizedBox(width: 6),
                Text(rotulo, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
              ]),
            ),
          ),
        ),
      );

  Widget _contadorVideo() {
    final passou = tempoVideo ?? Duration.zero;
    final resta = math.max(0, duracaoMaxima.inSeconds - passou.inSeconds);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: _vermelho, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.fiber_manual_record, color: Colors.white, size: 14),
        const SizedBox(width: 6),
        Text(pausado ? 'PAUSADO 0:${passou.inSeconds.toString().padLeft(2, '0')} · faltam ${resta}s' : '0:${passou.inSeconds.toString().padLeft(2, '0')} · faltam ${resta}s',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
      ]),
    );
  }

  /// Os 4 cantos acendem (verde) conforme as fotos em X são tiradas.
  List<Widget> _cantos(Set<int> feitos) {
    Widget canto(int n, {required bool topo, required bool esquerda}) {
      final cor = feitos.contains(n) ? CoresRenova.okClaro : Colors.white70;
      final lado = BorderSide(color: cor, width: 4);
      return Positioned(
        // Afastados das laterais para não brigar com os botões da direita.
        top: topo ? 12 : null,
        bottom: topo ? null : 16,
        left: esquerda ? 76 : null,
        right: esquerda ? null : 76,
        child: IgnorePointer(
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              border: Border(
                top: topo ? lado : BorderSide.none,
                bottom: topo ? BorderSide.none : lado,
                left: esquerda ? lado : BorderSide.none,
                right: esquerda ? BorderSide.none : lado,
              ),
            ),
          ),
        ),
      );
    }

    return [
      canto(1, topo: true, esquerda: true),
      canto(2, topo: true, esquerda: false),
      canto(3, topo: false, esquerda: true),
      canto(4, topo: false, esquerda: false),
    ];
  }

  /// Botão redondo de 56 px (fácil com luva e no sol).
  /// O fim do texto do item enquanto o vistoriador dita (só as últimas linhas, para não cobrir o visor).
  Widget _faixaDitado() {
    final t = ditadoTexto.trim();
    final fim = t.length > 140 ? '…${t.substring(t.length - 140)}' : t;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: _vidro, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 2, right: 6),
          child: Icon(Icons.mic_rounded, size: 16, color: Color(0xFFFF453A)),
        ),
        Expanded(
          child: Text(fim.isEmpty ? 'Ouvindo… fale tipo, forma, material, cor e estado' : fim,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w500)),
        ),
      ]),
    );
  }

  Widget _redondo(IconData icone, String rotulo, VoidCallback? aoTocar, {bool destaque = false}) => Semantics(
        button: true,
        label: rotulo,
        child: Tooltip(
          message: rotulo,
          child: Material(
            color: _vidro,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: aoTocar,
              child: SizedBox.square(
                dimension: 56,
                child: _gira(Icon(icone,
                    size: 28, color: aoTocar == null ? Colors.white38 : (destaque ? const Color(0xFFFFD60A) : Colors.white))),
              ),
            ),
          ),
        ),
      );
}

/// Disparador branco grande; afunda no toque. Vídeo: miolo vermelho (quadrado gravando).
class _Disparador extends StatefulWidget {
  final bool modoVideo;
  final bool gravando;
  final bool armado;
  final VoidCallback aoTocar;

  const _Disparador({required this.modoVideo, required this.gravando, required this.armado, required this.aoTocar});

  @override
  State<_Disparador> createState() => _DisparadorState();
}

class _DisparadorState extends State<_Disparador> {
  bool _apertado = false;

  void _apertar(bool v) {
    if (_apertado != v) setState(() => _apertado = v);
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.modoVideo;
    final miolo = video ? const Color(0xFFE53935) : (widget.armado ? const Color(0xFFDDDDDD) : Colors.white);
    final tamanhoMiolo = video && widget.gravando ? 34.0 : 66.0;
    return Semantics(
      button: true,
      label: video ? (widget.gravando ? 'Parar vídeo' : 'Gravar vídeo') : 'Tirar foto',
      child: GestureDetector(
        onTapDown: (_) => _apertar(true),
        onTapUp: (_) => _apertar(false),
        onTapCancel: () => _apertar(false),
        onTap: widget.aoTocar,
        child: AnimatedScale(
          scale: _apertado ? 0.88 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5)),
            alignment: Alignment.center,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: tamanhoMiolo,
              height: tamanhoMiolo,
              decoration: BoxDecoration(
                color: miolo,
                borderRadius: BorderRadius.circular(video && widget.gravando ? 8 : 40),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Anel de foco amarelo no ponto tocado.
class _AnelFoco extends StatelessWidget {
  const _AnelFoco();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 1.3, end: 1),
        duration: const Duration(milliseconds: 200),
        builder: (_, escala, filho) => Transform.scale(scale: escala, child: filho),
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD60A), width: 2),
          ),
        ),
      );
}

/// Regra dos terços: duas linhas em cada sentido, finas e claras.
class _PintorGrade extends CustomPainter {
  const _PintorGrade();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x8CFFFFFF)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_PintorGrade old) => false;
}
