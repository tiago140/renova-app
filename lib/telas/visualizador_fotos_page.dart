import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../dados/cofre_fotos.dart';
import '../dados/desfazer.dart';
import '../main.dart';
import '../tema.dart';
import 'editor_foto_page.dart';
import 'nuvem_widgets.dart';
import 'visor_pdf.dart';

/// Visualizador: foto grande, zoom com os dedos e deslizar entre as fotos do
/// item; vídeos tocam aqui mesmo. Caneta no topo abre o editor (círculo, seta,
/// texto, girar) — a original fica guardada como prova.
class VisualizadorFotosPage extends StatefulWidget {
  final Servicos servicos;
  final List<FotoSalva> fotos;
  final int inicial;

  const VisualizadorFotosPage({super.key, required this.servicos, required this.fotos, this.inicial = 0});

  @override
  State<VisualizadorFotosPage> createState() => _VisualizadorFotosPageState();
}

class _VisualizadorFotosPageState extends State<VisualizadorFotosPage> {
  late final PageController _paginas = PageController(initialPage: widget.inicial);
  late final List<FotoSalva> _fotos = [...widget.fotos];
  late int _atual = widget.inicial.clamp(0, widget.fotos.length - 1);
  final _zoom = TransformationController();

  @override
  void initState() {
    super.initState();
    VisorPdf.entrouTelaCheia();
  }

  @override
  void dispose() {
    VisorPdf.saiuTelaCheia();
    _paginas.dispose();
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _excluir() async {
    final foto = _fotos[_atual];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(foto.ehVideo ? 'Excluir este vídeo?' : 'Excluir esta foto?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true) return;
    await Desfazer.excluirFoto(widget.servicos.banco, foto, 'Excluir ${foto.ehVideo ? 'vídeo' : 'foto'} de ${foto.item}');
    if (foto.grupoId == foto.id) await widget.servicos.banco.desagrupar(foto.id);
    _remover();
  }

  void _remover() {
    if (!mounted) return;
    setState(() {
      _fotos.removeAt(_atual);
      if (_atual >= _fotos.length) _atual = _fotos.length - 1;
    });
    if (_fotos.isEmpty) Navigator.pop(context);
  }

  /// Editada vira uma foto nova no mesmo item (mesma marcação e hora);
  /// a original fica oculta, guardada com o hash dela. O editor fecha na hora:
  /// enquanto grava, aparece a prévia e um indicador pequeno no botão.
  Future<void> _editar() async {
    final original = _fotos[_atual];
    final nova = await editarFoto(context, widget.servicos, original);
    if (nova == null || !mounted) return;
    // Procura pelo id: pode ter deslizado para outra foto enquanto gravava.
    final i = _fotos.indexWhere((f) => f.id == original.id);
    if (i >= 0) setState(() => _fotos[i] = nova);
  }

  @override
  Widget build(BuildContext context) {
    if (_fotos.isEmpty) return const Scaffold(backgroundColor: Colors.black);
    final foto = _fotos[_atual];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _paginas,
          itemCount: _fotos.length,
          onPageChanged: (i) => setState(() {
            _atual = i;
            _zoom.value = Matrix4.identity();
          }),
          itemBuilder: (_, i) => _fotos[i].ehVideo
              ? _Video(key: ValueKey(_fotos[i].id), caminho: _fotos[i].caminho)
              : InteractiveViewer(
                  transformationController: i == _atual ? _zoom : null,
                  minScale: 1,
                  maxScale: 6,
                  child: ValueListenableBuilder(
                    valueListenable: edicoesEmAndamento,
                    builder: (_, edicoes, _) {
                      final previa = edicoes[_fotos[i].id];
                      return previa != null
                          ? PreviaEdicao(edicao: previa)
                          : Center(
                              child: Image.file(File(_fotos[i].caminho),
                                  fit: BoxFit.contain,
                                  // Foto grande já liberada do celular: baixa da nuvem.
                                  errorBuilder: (_, _, _) => ImagemFoto(_fotos[i], fit: BoxFit.contain)));
                    },
                  ),
                ),
        ),
        // Barra de cima flutuante: voltar, info, caneta (editar) e excluir.
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Row(children: [
              _redondo(Icons.arrow_back_rounded, 'Voltar', () => Navigator.pop(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                  // min: senão a barra estica até o fim da tela (Stack dá altura livre).
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_atual + 1} de ${_fotos.length}${foto.marcacao == null ? '' : ' · ${foto.marcacao}'}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    Text(
                        '${foto.item} · ${formatarDataHora(foto.capturadaEm)}'
                        '${foto.origem == 'galeria' || foto.origem == 'celular' ? ' · câmera do celular' : ''}'
                        '${foto.origem == 'edicao' ? ' · editada' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.white70)),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              if (!foto.ehVideo)
                ValueListenableBuilder(
                  valueListenable: edicoesEmAndamento,
                  builder: (_, edicoes, _) => edicoes.containsKey(foto.id)
                      ? const Tooltip(
                          message: 'Salvando edição…',
                          child: SizedBox(width: 44, height: 44, child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
                        )
                      : _redondo(Icons.edit_rounded, 'Editar (caneta, círculo, seta, defeitos)', _editar, destaque: true),
                ),
              const SizedBox(width: 8),
              _redondo(Icons.delete_outline_rounded, 'Excluir', _excluir),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _redondo(IconData icone, String rotulo, VoidCallback aoTocar, {bool destaque = false}) => Tooltip(
        message: rotulo,
        child: Material(
          color: destaque ? CoresRenova.laranja : Colors.black54,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: aoTocar,
            child: SizedBox(width: 44, height: 44, child: Icon(icone, color: Colors.white)),
          ),
        ),
      );
}

class _Video extends StatefulWidget {
  final String caminho;

  const _Video({super.key, required this.caminho});

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  late final VideoPlayerController _c = VideoPlayerController.file(File(widget.caminho));

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (mounted) setState(() {});
      _c.play();
    });
    _c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_c.value.isInitialized) return const Center(child: CircularProgressIndicator(color: Colors.white));
    return GestureDetector(
      onTap: () => _c.value.isPlaying ? _c.pause() : _c.play(),
      child: Stack(alignment: Alignment.center, children: [
        Center(child: AspectRatio(aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c))),
        if (!_c.value.isPlaying)
          const CircleAvatar(radius: 32, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40)),
        Positioned(
          left: 16,
          right: 16,
          bottom: 32,
          child: VideoProgressIndicator(_c, allowScrubbing: true,
              colors: const VideoProgressColors(playedColor: CoresRenova.laranja)),
        ),
      ]),
    );
  }
}
