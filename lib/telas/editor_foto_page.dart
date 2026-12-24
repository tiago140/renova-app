import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

import '../dados/cofre_fotos.dart';
import '../dados/sincronizacao.dart';
import '../dominio/conferencia.dart';
import '../main.dart';
import '../tema.dart';
import 'visor_pdf.dart';

part 'editor_foto_modelo.dart';
part 'editor_foto_salvar.dart';
part 'editor_foto_gestos.dart';
part 'editor_foto_barras.dart';
part 'editor_foto_pintor.dart';

// ============================================================================
// Entrada principal: abrir o editor e guardar em segundo plano.
// ============================================================================

/// Edições que ainda estão sendo gravadas, por id da foto original. Serve para
/// as telas mostrarem a prévia ([PreviaEdicao]) e um indicador discreto.
final edicoesEmAndamento = ValueNotifier<Map<String, Edicao>>({});

/// Abre o editor para [foto]. Ao tocar ✓ o editor fecha na hora e a gravação
/// segue em segundo plano (sem depender de nenhuma tela): a editada vira uma
/// foto nova no mesmo item (origem 'edicao', origemId = original) e a original
/// fica oculta, guardada como prova. Devolve a foto nova quando estiver gravada
/// (ou null se cancelou / não deu para salvar — o aviso já aparece sozinho).
Future<FotoSalva?> editarFoto(BuildContext context, Servicos servicos, FotoSalva foto) async {
  final avisos = ScaffoldMessenger.maybeOf(context);
  // A foto grande pode já ter sido liberada do celular (confirmada na nuvem): baixa de volta.
  final arquivo = await Sincronizacao.instancia.garantirArquivo(foto);
  if (arquivo == null) {
    avisos?.showSnackBar(const SnackBar(content: Text('A foto não está no celular. Conecte à internet para editar.')));
    return null;
  }
  if (!context.mounted) return null;
  final edicao = await Navigator.push<Edicao>(
      context, MaterialPageRoute(builder: (_) => EditorFotoPage(caminho: arquivo.path)));
  if (edicao == null) return null;
  return salvarEdicao(servicos, foto, edicao, avisos: avisos);
}

// ============================================================================
// Tela do editor.
// ============================================================================

/// Editor de foto estilo WhatsApp: o vistoriador marca o defeito com caneta,
/// círculo, seta, retângulo, texto ou atalhos ("Mancha", "Trinca"…). Ao tocar ✓
/// devolve a [Edicao] na hora (quem grava é [salvarEdicao]); null se cancelou.
class EditorFotoPage extends StatefulWidget {
  final String caminho; // JPEG no disco, já na orientação correta

  const EditorFotoPage({super.key, required this.caminho});

  @override
  State<EditorFotoPage> createState() => _EditorFotoPageState();
}

/// Marcações em edição: só a camada de desenho escuta (repaint), a página não.
class _Desenho extends ChangeNotifier {
  List<Marca> marcas = [];
  Marca? emAndamento;
  int? selecionada;

  void avisar() => notifyListeners();
}

/// Estado guardado para o "desfazer".
class _Passo {
  final List<Marca> marcas;
  final int giro;
  const _Passo(this.marcas, this.giro);
}

enum _Arrasto { nada, desenhar, mover, redimensionar }

class _EditorFotoPageState extends State<EditorFotoPage> {
  Uint8List? _bytes;
  Size? _tamanhoOriginal; // largura x altura do arquivo, sem giro
  String? _erro;

  final _desenho = _Desenho();
  final List<_Passo> _historico = [];
  int _giro = 0; // quartos de volta no sentido horário

  Ferramenta _ferramenta = Ferramenta.caneta;
  Ferramenta _ultimaLivre = Ferramenta.caneta; // volta a ela ao soltar o atalho
  String? _defeito; // atalho ativo ("Mancha"…)
  Color _cor = _cores.first.$1;
  int _nivel = 1;

  _Arrasto _arrasto = _Arrasto.nada;
  double _escala = 1;

  /// setState para as extensões nos arquivos `part` (setState é protegido).
  void _atualizar(VoidCallback mudanca) => setState(mudanca);

  @override
  void initState() {
    super.initState();
    VisorPdf.entrouTelaCheia();
    _carregar();
  }

  @override
  void dispose() {
    VisorPdf.saiuTelaCheia();
    _desenho.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final bytes = await File(widget.caminho).readAsBytes();
      // Só lê o cabeçalho para saber o tamanho, sem decodificar a foto inteira.
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descritor = await ui.ImageDescriptor.encoded(buffer);
      final tamanho = Size(descritor.width.toDouble(), descritor.height.toDouble());
      descritor.dispose();
      buffer.dispose();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _tamanhoOriginal = tamanho;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = 'Não foi possível abrir a foto.');
    }
  }

  Size get _tamanhoGirado {
    final t = _tamanhoOriginal!;
    return _giro.isOdd ? t.flipped : t;
  }

  double get _ladoMaior => _tamanhoOriginal!.longestSide;

  double get _espessuraAtual => _ladoMaior * _espessuras[_nivel].$1;

  // Alvo de toque de ~22 px na tela, convertido para pixels da imagem.
  double get _tolerancia => 22 / _escala;

  bool get _temAlteracoes => _historico.isNotEmpty;

  /// ✓: fecha na hora. A gravação acontece depois, fora desta tela.
  void _concluir() {
    if (_bytes == null || _tamanhoOriginal == null) return;
    if (_desenho.marcas.isEmpty && _giro == 0) {
      Navigator.pop(context); // nada mudou: nada a gravar
      return;
    }
    Navigator.pop(
      context,
      Edicao(bytes: _bytes!, tamanhoOriginal: _tamanhoOriginal!, giro: _giro, marcas: List.unmodifiable(_desenho.marcas)),
    );
  }

  Future<void> _confirmarSaida() async {
    final sair = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Descartar as marcações?'),
        content: const Text('A foto continua como estava.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continuar editando')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descartar')),
        ],
      ),
    );
    if (sair == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_temAlteracoes,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _confirmarSaida();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Column(
          children: [
            SafeArea(bottom: false, child: _barraSuperior()),
            Expanded(child: _area()),
            _barraInferior(),
          ],
        ),
      ),
    );
  }

  Widget _area() {
    if (_erro != null) {
      return Center(child: Text(_erro!, style: const TextStyle(color: Colors.white70)));
    }
    if (_bytes == null || _tamanhoOriginal == null) {
      return const Center(child: CircularProgressIndicator(color: CoresRenova.laranja));
    }
    final girado = _tamanhoGirado;
    return LayoutBuilder(builder: (context, limites) {
      // BoxFit.contain feito à mão: precisamos da escala para converter toque -> pixel da imagem.
      final area = Size(limites.maxWidth - 16, limites.maxHeight - 16);
      _escala = math.min(area.width / girado.width, area.height / girado.height);
      final escala = _escala;
      Offset ponto(Offset local) => toqueParaImagem(local, escala, girado);
      return Stack(
        children: [
          Center(
            child: SizedBox(
              width: girado.width * escala,
              height: girado.height * escala,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => _inicioArrasto(ponto(d.localPosition)),
                onPanUpdate: (d) => _moverArrasto(ponto(d.localPosition), d.delta / escala),
                onPanEnd: (_) => _fimArrasto(),
                onPanCancel: _fimArrasto,
                onTapUp: (d) => _toque(ponto(d.localPosition)),
                child: _CamadasFoto(
                  bytes: _bytes!,
                  original: _tamanhoOriginal!,
                  giro: _giro,
                  escala: escala,
                  desenho: _desenho,
                ),
              ),
            ),
          ),
          if (_defeito != null)
            Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: _Dica('Toque na foto onde está: ${_defeito!.toLowerCase()} · arraste para o tamanho'),
                ),
              ),
            ),
        ],
      );
    });
  }
}
