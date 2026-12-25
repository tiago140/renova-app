import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../dados/agenda_remota.dart' show SeloEntrada;
import '../dados/pdf_entrada.dart';
import '../dados/relatorio_erros.dart';
import '../dados/trava_app.dart';
import '../dominio/pagina_do_item.dart';
import '../main.dart' show navegadorRenova;
import '../tema.dart';
import 'ui.dart';

/// PDF da vistoria inicial junto com a vistoria (Tiago, 24/12/2026: "não pode atrapalhar ele"). Meia tela em cima, com o
/// item funcionando embaixo; minimizado, vira um botão e volta na mesma página; tela cheia para ler com calma. Fica na
/// raiz do app: trocar de item não fecha nem recarrega, e o PDF vai sozinho ao item novo. Igual ao iPhone
/// (iphone-ios/src/VisorPdf.tsx).
enum ModoPdf { meia, cheia, min }

class PdfAberto {
  final String agendaId;
  final String titulo;
  final String nomeArquivo;
  final String ambiente;
  final String item;
  final ModoPdf modo;

  const PdfAberto(
      {required this.agendaId,
      required this.titulo,
      required this.nomeArquivo,
      this.ambiente = '',
      this.item = '',
      this.modo = ModoPdf.meia});

  PdfAberto com({ModoPdf? modo, String? ambiente, String? item}) => PdfAberto(
      agendaId: agendaId,
      titulo: titulo,
      nomeArquivo: nomeArquivo,
      ambiente: ambiente ?? this.ambiente,
      item: item ?? this.item,
      modo: modo ?? this.modo);
}

class VisorPdf {
  VisorPdf._();

  static final aberto = ValueNotifier<PdfAberto?>(null);

  /// Câmera do app, editor de foto e afins usam a tela toda: enquanto estão abertos, o PDF sai da frente e volta depois.
  static final telasCheias = ValueNotifier<int>(0);
  static void entrouTelaCheia() => WidgetsBinding.instance.addPostFrameCallback((_) => telasCheias.value++);
  static void saiuTelaCheia() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => telasCheias.value = math.max(0, telasCheias.value - 1));

  static Route<void>? _rotaCheia;

  static void abrir(PdfAberto x) {
    FocusManager.instance.primaryFocus?.unfocus();
    _mudar(x);
  }

  static void trocar(ModoPdf m) {
    final x = aberto.value;
    if (x != null) _mudar(x.com(modo: m));
  }

  static void fechar() => _mudar(null);

  /// O item na tela mudou: se o PDF desta vistoria está aberto (ou minimizado), ele acompanha.
  static void acompanhar(String? agendaId, String ambiente, String item) {
    final x = aberto.value;
    if (x == null || x.agendaId != agendaId || (x.ambiente == ambiente && x.item == item)) return;
    // Pode vir de dentro de um desenho da tela: muda no quadro seguinte.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final y = aberto.value;
      if (y != null && y.agendaId == agendaId) aberto.value = y.com(ambiente: ambiente, item: item);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  static void _mudar(PdfAberto? x) {
    aberto.value = x;
    final cheia = x?.modo == ModoPdf.cheia;
    final nav = navegadorRenova.currentState;
    // Em tela cheia, o "voltar" do Android fecha o PDF, e não a tela que está por baixo dele.
    if (cheia && _rotaCheia == null && nav != null) {
      final r = PageRouteBuilder<void>(
          opaque: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const SizedBox.expand());
      _rotaCheia = r;
      unawaited(nav.push(r).then((_) {
        if (_rotaCheia != r) return;
        _rotaCheia = null;
        final y = aberto.value;
        if (y?.modo != ModoPdf.cheia) return;
        // Aberto pelo cartão da agenda (sem item): fecha. Dentro da vistoria: volta à meia tela.
        aberto.value = y!.ambiente.isEmpty ? null : y.com(modo: ModoPdf.meia);
      }));
    } else if (!cheia && _rotaCheia != null) {
      final r = _rotaCheia!;
      _rotaCheia = null;
      if (r.isActive) nav?.removeRoute(r);
    }
  }
}

/// Colocado uma vez só, na raiz do app, em volta de todas as telas.
class ComPdfDaVistoria extends StatelessWidget {
  final Widget child;

  /// Para os testes: troca o miolo (o leitor precisa da biblioteca nativa).
  @visibleForTesting
  final Widget Function(PdfAberto x, bool escondido)? miolo;

  const ComPdfDaVistoria({super.key, required this.child, this.miolo});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([VisorPdf.aberto, VisorPdf.telasCheias]),
        builder: (context, _) {
          final x = VisorPdf.aberto.value;
          final mq = MediaQuery.of(context);
          final teclado = mq.viewInsets.bottom > 0;
          final coberto = VisorPdf.telasCheias.value > 0;
          // Com o teclado aberto o PDF sai da frente; ao terminar de digitar, volta sozinho.
          final escondido = x == null || x.modo == ModoPdf.min || coberto || (x.modo == ModoPdf.meia && teclado);
          final altura = x?.modo == ModoPdf.cheia ? mq.size.height : (mq.size.height * 0.5).roundToDouble();
          final empurra = escondido || x.modo == ModoPdf.cheia ? 0.0 : altura;
          return Stack(textDirection: TextDirection.ltr, children: [
            // Sempre o primeiro e sempre com a mesma forma: abrir e fechar o PDF não recria a tela da vistoria.
            Positioned(
              key: const ValueKey('telas'),
              top: empurra,
              left: 0,
              right: 0,
              bottom: 0,
              child: MediaQuery(
                data: empurra == 0
                    ? mq
                    : mq.copyWith(
                        size: Size(mq.size.width, mq.size.height - empurra),
                        padding: mq.padding.copyWith(top: 0),
                        viewPadding: mq.viewPadding.copyWith(top: 0)),
                child: child,
              ),
            ),
            if (x != null)
              Positioned(
                key: ValueKey('pdf ${x.agendaId}'),
                top: 0,
                left: 0,
                right: 0,
                height: altura,
                child: Offstage(
                  offstage: escondido,
                  child: miolo?.call(x, escondido) ?? _Visor(x: x, escondido: escondido),
                ),
              ),
            if (x != null && x.modo == ModoPdf.min && !coberto && !teclado)
              Positioned(
                key: const ValueKey('bolha'),
                right: 14,
                bottom: mq.padding.bottom + 96,
                child: _Bolha(aoTocar: () => VisorPdf.trocar(ModoPdf.meia)),
              ),
          ]);
        },
      );
}

final _pagina = ValueNotifier<int>(1);

class _Bolha extends StatelessWidget {
  final VoidCallback aoTocar;
  const _Bolha({required this.aoTocar});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Voltar ao PDF',
        child: Material(
          color: const Color(0xFF31436F),
          elevation: 6,
          shape: const StadiumBorder(side: BorderSide(color: Color(0xFF5F82DC))),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: aoTocar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.description_rounded, size: 20, color: Colors.white),
                const SizedBox(width: 7),
                ValueListenableBuilder(
                  valueListenable: _pagina,
                  builder: (_, n, _) => Text('PDF · pág. $n',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _Visor extends StatefulWidget {
  final PdfAberto x;
  final bool escondido;
  const _Visor({required this.x, required this.escondido});

  @override
  State<_Visor> createState() => _VisorState();
}

class _VisorState extends State<_Visor> {
  final _controle = PdfViewerController();
  File? _arquivo;
  String _erro = '';
  String _aviso = '';
  Timer? _fimDoAviso;
  int _paginas = 0;
  List<LinhaPdf>? _linhas;
  List<String> _textos = const [];
  bool _jaFoi = false;

  @override
  void initState() {
    super.initState();
    _pagina.value = 1;
    _abrir();
  }

  @override
  void didUpdateWidget(_Visor antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.x.ambiente != widget.x.ambiente || antigo.x.item != widget.x.item) {
      // Depois deste desenho: o leitor também se redesenha ao andar.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _irAoItem();
      });
    }
  }

  @override
  void dispose() {
    _fimDoAviso?.cancel();
    if (_paginas > 0) _controle.removeListener(_aoMexerNoZoom);
    _zoom100.dispose();
    super.dispose();
  }

  final _zoom100 = ValueNotifier<int>(100);
  void _aoMexerNoZoom() => _zoom100.value = _zoomAtual;

  Future<void> _abrir() async {
    final f = await PdfEntrada.pegar(widget.x.agendaId);
    if (!mounted) return;
    setState(() {
      _arquivo = f;
      _erro = f == null
          ? 'Não foi possível abrir o PDF agora. Ele ainda não foi baixado para este celular: tente de novo com internet '
              'ou avise o escritório.'
          : '';
    });
  }

  /// Lê o texto por trás, página por página, para achar o ambiente e o item.
  Future<void> _lerTexto(PdfDocument doc) async {
    try {
      final linhas = <LinhaPdf>[];
      final textos = <String>[];
      for (final p in doc.pages) {
        if (!mounted) return;
        final t = await p.loadStructuredText(ensureLoaded: true);
        final l = juntarLinhas(p.pageNumber, p.height, [
          for (final f in t.fragments)
            if (f.bounds.toRect(page: p) case final r) (x: r.left, y: r.top, t: f.text),
        ]);
        linhas.addAll(l);
        textos.add(l.map((x) => x.t).join(' '));
      }
      if (!mounted) return;
      _linhas = linhas;
      _textos = textos;
      _irAoItem();
    } catch (e, pilha) {
      // Sem o texto, o PDF continua abrindo e rolando: só não vai sozinho ao item.
      RelatorioErros.instancia.registrar(e, pilha, origem: 'texto do pdf da entrada');
    }
  }

  void _irAoItem() {
    final linhas = _linhas;
    final amb = widget.x.ambiente, item = widget.x.item;
    if (linhas == null || amb.isEmpty || !_controle.isReady) return;
    final ponto = acharPonto(linhas, amb, item);
    final a = ponto == null ? acharPagina(_textos, amb, item) : (pagina: ponto.pagina, exato: ponto.exato);
    if (a == null) {
      _mostrarAviso(_textos.every((t) => t.trim().length < 20)
          ? 'Este PDF é uma imagem: procure pelas páginas.'
          : '"$amb" não aparece com este nome no PDF.');
      return;
    }
    final p = _controle.pages[a.pagina - 1];
    // A linha fica um pouco abaixo do topo, com o título do ambiente à vista quando couber.
    final topo = math.max(0.0, (ponto?.y ?? 0) * p.height - 56);
    unawaited(_controle.goToRectInsidePage(
        pageNumber: a.pagina,
        rect: PdfRect(0, p.height - topo, p.width, 0),
        anchor: PdfPageAnchor.top,
        duration: _jaFoi && !widget.escondido ? const Duration(milliseconds: 200) : Duration.zero));
    _jaFoi = true;
    _mostrarAviso('$amb${a.exato && item.isNotEmpty ? ' › $item' : ''}: página ${a.pagina}');
  }

  /// 100% = a página na largura da tela, como no iPhone. Os botões andam de 50 em 50, de 100% a 400%.
  int get _zoomAtual => _controle.isReady ? (_controle.currentZoom / _controle.coverScale * 100).round() : 100;

  void _mudarZoom(int passo) {
    if (!_controle.isReady) return;
    final alvo = ((_zoomAtual / 50).round() * 50 + passo).clamp(100, 400) / 100;
    unawaited(_controle.setZoom(_controle.centerPosition, _controle.coverScale * alvo));
  }

  void _mostrarAviso(String t) {
    _fimDoAviso?.cancel();
    setState(() => _aviso = t);
    _fimDoAviso = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _aviso = '');
    });
  }

  Future<void> _baixar() async {
    final f = _arquivo;
    if (f == null) return;
    TravaApp.instancia.saindoParaOutroApp();
    try {
      final nome = widget.x.nomeArquivo.replaceAll(RegExp(r'[^\p{L}\p{N} ._-]+', unicode: true), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      await FilePicker.saveFile(
          fileName: '${nome.isEmpty ? 'Vistoria de entrada' : nome.substring(0, math.min(90, nome.length))}.pdf',
          bytes: await f.readAsBytes(),
          mimeType: 'application/pdf');
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'baixar pdf da entrada');
      if (mounted) _mostrarAviso('Não foi possível salvar o PDF agora.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final cheia = widget.x.modo == ModoPdf.cheia;
    final f = _arquivo;
    // Fora do Navigator não há Overlay: o leitor ganha o seu. A letra das barras não cresce com a do app (não cabe).
    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.noScaling, viewInsets: EdgeInsets.zero),
      child: Overlay.wrap(
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          // A barra do PDF é escura nos dois temas: relógio e bateria em branco.
          value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              systemNavigationBarColor: Color(0xFF0E1320),
              systemNavigationBarIconBrightness: Brightness.light),
          child: Material(
          color: const Color(0xFF2A2F3A),
          child: Column(children: [
            BarraDoPdf(
              titulo: _aviso.isNotEmpty ? _aviso : widget.x.titulo,
              paginas: _paginas,
              abrindo: f == null && _erro.isEmpty,
              cheia: cheia,
              topo: mq.padding.top,
              aoBaixar: cheia && f != null ? _baixar : null,
            ),
            if (_erro.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text(_erro, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35)),
                  const SizedBox(height: 10),
                  FilledButton(
                      onPressed: () {
                        setState(() => _erro = '');
                        _abrir();
                      },
                      child: const Text('Tentar de novo')),
                ]),
              ),
            Expanded(
              child: f == null
                  ? const SizedBox.expand()
                  : PdfViewer.file(
                      f.path,
                      key: ValueKey(f.path),
                      controller: _controle,
                      params: PdfViewerParams(
                        isVisible: !widget.escondido,
                        backgroundColor: const Color(0xFF2A2F3A),
                        pageDropShadow: null,
                        // Celular simples: metade da memória que o leitor usaria por padrão.
                        maxImageBytesCachedOnMemory: 48 * 1024 * 1024,
                        textSelectionParams: const PdfTextSelectionParams(enabled: false),
                        onViewerReady: (doc, _) {
                          if (!mounted) return;
                          setState(() => _paginas = doc.pages.length);
                          _controle.addListener(_aoMexerNoZoom);
                          unawaited(_lerTexto(doc));
                        },
                        onPageChanged: (n) {
                          if (n != null) _pagina.value = n;
                        },
                        errorBannerBuilder: (_, _, _, _) => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('Não foi possível mostrar este PDF aqui. Em tela cheia, use Baixar para abrir em outro aplicativo.',
                                textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 14)),
                          ),
                        ),
                      ),
                    ),
            ),
            if (_paginas > 0)
              Container(
                color: const Color(0xFF0E1320),
                padding: EdgeInsets.fromLTRB(8, 3, 8, cheia ? 6 + mq.padding.bottom : 3),
                child: ValueListenableBuilder(
                  valueListenable: _zoom100,
                  builder: (_, z, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _zoom(Icons.remove_rounded, 'Diminuir', z > 100 ? () => _mudarZoom(-50) : null),
                    SizedBox(
                      width: 66,
                      child: Text('$z%',
                          textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFC9D0EA), fontSize: 13)),
                    ),
                    _zoom(Icons.add_rounded, 'Aumentar', z < 400 ? () => _mudarZoom(50) : null),
                  ]),
                ),
              ),
          ]),
        )),
      ),
    );
  }

  Widget _zoom(IconData i, String rotulo, VoidCallback? aoTocar) => Opacity(
      opacity: aoTocar == null ? 0.45 : 1,
      child: Semantics(
        button: true,
        label: rotulo,
        child: Material(
          color: const Color(0xFF232D45),
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: aoTocar,
            child: SizedBox(width: 48, height: 36, child: Icon(i, color: Colors.white, size: 20)),
          ),
        ),
      ));
}

/// Barra de cima do PDF (separada para os testes e os prints).
class BarraDoPdf extends StatelessWidget {
  final String titulo;
  final int paginas;
  final bool abrindo;
  final bool cheia;
  final double topo;
  final VoidCallback? aoBaixar;

  const BarraDoPdf(
      {super.key,
      required this.titulo,
      required this.paginas,
      this.abrindo = false,
      this.cheia = false,
      this.topo = 0,
      this.aoBaixar});

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF0E1320),
        padding: EdgeInsets.fromLTRB(8, topo + 5, 8, 5),
        child: Row(children: [
          _botao(Icons.minimize_rounded, 'Minimizar o PDF', () => VisorPdf.trocar(ModoPdf.min)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
              ValueListenableBuilder(
                valueListenable: _pagina,
                builder: (_, n, _) => Text(paginas > 0 ? 'página $n de $paginas' : (abrindo ? 'Abrindo o PDF…' : ''),
                    maxLines: 1, style: const TextStyle(color: Color(0xFFC9D0EA), fontSize: 12)),
              ),
            ]),
          ),
          if (aoBaixar != null) ...[
            const SizedBox(width: 6),
            _botao(Icons.download_rounded, 'Baixar o PDF', aoBaixar!, cor: CoresRenova.laranja),
          ],
          const SizedBox(width: 6),
          _botao(cheia ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, cheia ? 'Meia tela' : 'Tela cheia',
              () => VisorPdf.trocar(cheia ? ModoPdf.meia : ModoPdf.cheia)),
          const SizedBox(width: 6),
          _botao(Icons.close_rounded, 'Fechar o PDF', VisorPdf.fechar),
        ]),
      );

  Widget _botao(IconData i, String rotulo, VoidCallback aoTocar, {Color cor = const Color(0xFF232D45)}) => Semantics(
        button: true,
        label: rotulo,
        child: Material(
          color: cor,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: aoTocar,
            child: SizedBox.square(dimension: 42, child: Icon(i, color: Colors.white, size: 22)),
          ),
        ),
      );
}

String _nomeDe({required bool revistoria}) => revistoria ? 'saída' : 'entrada';

/// Abre o PDF na hora. No cartão da agenda, em tela cheia; dentro da vistoria, em meia tela, com a vistoria embaixo.
void abrirPdfInicial(
        {required String agendaId,
        required bool revistoria,
        required String endereco,
        String ambiente = '',
        String item = '',
        bool cheia = false}) =>
    VisorPdf.abrir(PdfAberto(
        agendaId: agendaId,
        titulo: 'PDF da ${_nomeDe(revistoria: revistoria)}',
        nomeArquivo: 'Vistoria de ${_nomeDe(revistoria: revistoria)} - $endereco',
        ambiente: ambiente,
        item: item,
        modo: cheia ? ModoPdf.cheia : ModoPdf.meia));

/// Selo de uma linha no cartão: vistoria inicial feita pela Renova ou PDF de outra empresa.
class SeloDaEntrada extends StatelessWidget {
  final SeloEntrada selo;
  const SeloDaEntrada(this.selo, {super.key});

  @override
  Widget build(BuildContext context) => selo == SeloEntrada.renova
      ? Selo('RENOVA', cor: CoresRenova.ok, icone: Icons.verified_user_rounded, quebra: true)
      : Selo('PDF de terceiros', cor: CoresRenova.aviso, icone: Icons.picture_as_pdf_rounded, quebra: true);
}

/// Na tela da vistoria: a entrada é de terceiros (ou ainda não foi lida), então não há itens para comparar; o PDF fica à
/// mão.
class CartaoPdfInicial extends StatefulWidget {
  final String agendaId;
  final bool revistoria;
  final String endereco;
  const CartaoPdfInicial({super.key, required this.agendaId, required this.revistoria, required this.endereco});

  @override
  State<CartaoPdfInicial> createState() => _CartaoPdfInicialState();
}

class _CartaoPdfInicialState extends State<CartaoPdfInicial> {
  SituacaoPdf? _s;

  @override
  void initState() {
    super.initState();
    PdfEntrada.versao.addListener(_ler);
    _ler();
  }

  @override
  void dispose() {
    PdfEntrada.versao.removeListener(_ler);
    super.dispose();
  }

  Future<void> _ler() async {
    try {
      final s = await situacaoDoPdf(widget.agendaId);
      if (mounted) setState(() => _s = s);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null || !s.tem || s.selo == SeloEntrada.renova) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CartaoPdfVisual(
          titulo: 'Vistoria de ${_nomeDe(revistoria: widget.revistoria)}'
              '${s.selo == SeloEntrada.terceiros ? ': PDF de terceiros' : ' em PDF'}',
          noCelular: s.noCelular,
          aoAbrir: () =>
              abrirPdfInicial(agendaId: widget.agendaId, revistoria: widget.revistoria, endereco: widget.endereco)),
    );
  }
}

class CartaoPdfVisual extends StatelessWidget {
  final String titulo;
  final bool noCelular;
  final VoidCallback aoAbrir;
  const CartaoPdfVisual({super.key, required this.titulo, required this.noCelular, required this.aoAbrir});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        // Divide a linha com o botão: a letra cresce até o "extra" do app, não mais.
        maxScaleFactor: 1.25,
        child: Cartao(
        cor: CoresRenova.avisoSuave,
        aoTocar: aoAbrir,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          Icon(Icons.description_rounded, color: CoresRenova.aviso),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3)),
              Text(noCelular ? '✓ No celular: abre sem internet' : 'Baixa ao abrir, com internet',
                  style: TextStyle(fontSize: 12.5, color: noCelular ? CoresRenova.ok : CoresRenova.apagado)),
            ]),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
              onPressed: aoAbrir,
              style: OutlinedButton.styleFrom(
                  backgroundColor: CoresRenova.painel,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(48, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: const Text('Abrir', textScaler: TextScaler.noScaling)),
        ]),
      ));
}
