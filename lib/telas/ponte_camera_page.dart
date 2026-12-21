import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../dados/camera_sistema.dart';
import '../dados/cofre_fotos.dart';
import '../dados/escolha_camera.dart';
import '../dados/processador_foto.dart';
import '../dados/telemetria.dart';
import '../dominio/alerta_foto.dart';
import '../dominio/conferencia.dart';
import '../dominio/tremida.dart';
import '../main.dart';
import '../tema.dart';
import 'fotos_item_page.dart';
import 'marcacao_sheet.dart';

/// Ponte da câmera do celular: abre a câmera do próprio celular e, a cada
/// foto, volta para esta tela leve (escura, como a câmera) com o nome do item,
/// o contador azul de fotos e os botões grandes "Tirar outra" / "Pronto".
/// Com "abrir de novo sozinha" ligado, a câmera reabre logo depois de cada
/// foto (laço rápido); voltar da câmera sem foto para aqui.
///
/// As fotos vêm para a pasta privada do app (nunca para a galeria) e são
/// preparadas e guardadas por trás, numa fila, com a mesma marcação/cantos da
/// câmera do app. Se a câmera do celular não abre (sem app de câmera, erro,
/// volta vazia na hora várias vezes), devolve 'app' e a tela de fotos abre a
/// câmera do app no lugar. Devolve 'proximo' no "Próximo item".
class PonteCameraPage extends StatefulWidget {
  final Servicos servicos;
  final AlvoFotos alvo;
  final bool temProximo;

  /// Veio pelo 0,6×: lembra de tocar na grande-angular da câmera do celular.
  final bool grandeAngular;

  const PonteCameraPage(
      {super.key, required this.servicos, required this.alvo, this.temProximo = false, this.grandeAngular = false});

  @override
  State<PonteCameraPage> createState() => _PonteCameraPageState();
}

class _PonteCameraPageState extends State<PonteCameraPage> {
  final _uuid = const Uuid();
  final _escolha = EscolhaCamera.instancia;

  List<FotoSalva> _fotos = const [];
  final List<String?> _marcacoes = [];
  String? _marcacao;

  /// Câmera do celular aberta agora (a tela fica atrás dela).
  bool _naCamera = false;

  /// Fotos recebidas e ainda sendo preparadas/guardadas.
  int _naFila = 0;
  Future<void> _fila = Future.value();
  Future<void> _agrupamento = Future.value();

  /// Voltas vazias "na hora" seguidas nesta ponte (a câmera nem abriu).
  int _vaziasRapidas = 0;

  /// Reabertura automática agendada (cancelada se o vistoriador tocar em algo).
  Timer? _reabrir;
  bool _saindo = false;
  String? _avisoFoto;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    _reabrir?.cancel();
    super.dispose();
  }

  Future<void> _iniciar() async {
    await _carregar(sugerir: true);
    // O Android pode ter fechado o app enquanto a câmera estava aberta: a foto
    // ficou guardada e entra agora, antes de abrir a câmera de novo.
    final perdida = await CameraSistema.recuperarPerdida();
    if (perdida != null) _receber(perdida);
    if (mounted) unawaited(_abrirCamera());
  }

  Future<void> _carregar({bool sugerir = false}) async {
    final fotos = await widget.servicos.banco.fotosDoItem(widget.alvo.itemId);
    if (!mounted) return;
    setState(() {
      _fotos = fotos;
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

  /// Abre a câmera do celular e espera a foto (ou a volta sem foto).
  Future<void> _abrirCamera() async {
    _reabrir?.cancel();
    if (_naCamera || _saindo || !mounted) return;
    setState(() {
      _naCamera = true;
      _avisoFoto = null;
    });
    final inicio = DateTime.now();
    String? caminho;
    try {
      caminho = await CameraSistema.tirar();
    } on CameraSistemaIndisponivel {
      _escolha.marcarIndisponivel();
      if (mounted) setState(() => _naCamera = false);
      _irParaCameraDoApp('A câmera do celular não abriu. Usando a câmera do app.');
      return;
    }
    if (!mounted) return;
    setState(() => _naCamera = false);
    final demorou = DateTime.now().difference(inicio);
    if (caminho == null) {
      if (voltaContaComoFalha(veioFoto: false, demorou: demorou)) {
        _vaziasRapidas++;
        _escolha.registrarFalha();
        if (_vaziasRapidas >= 2) {
          _irParaCameraDoApp('A câmera do celular voltou sem foto. Usando a câmera do app.');
        }
      }
      // Voltou sem foto: fica aqui (o vistoriador decide o que fazer).
      return;
    }
    _vaziasRapidas = 0;
    _escolha.registrarSucesso();
    _receber(caminho);
    if (_escolha.reabrirSozinha) {
      // Um instante para ver o contador subir; qualquer toque cancela.
      _reabrir = Timer(const Duration(milliseconds: 700), _abrirCamera);
    }
  }

  void _irParaCameraDoApp(String aviso) {
    if (!mounted || _saindo) return;
    _saindo = true;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aviso)));
    Navigator.pop(context, 'app');
  }

  /// Foto chegou: conta na hora e guarda por trás (fila, uma por vez).
  void _receber(String caminho) {
    HapticFeedback.lightImpact();
    final marcacao = _marcacao;
    final quando = DateTime.now();
    setState(() {
      _naFila++;
      _marcacoes.add(marcacao);
      _marcacao = proximaMarcacao(_conferencia(), _marcacoes);
    });
    _fila = _fila.then((_) => _guardar(caminho, marcacao, quando));
  }

  Future<void> _guardar(String caminho, String? marcacao, DateTime quando) async {
    try {
      // De pé pelo EXIF, em 1600 px sem corte como as do app, miniatura e assinatura juntas.
      final proc = await processarFoto(caminho, medir: false);
      // Foto direta (20/12/2026): preta ou com mão na frente também é guardada; só avisa e sinaliza ao revisor.
      final alerta = alertaDaFoto(recusa: proc.recusa);
      final id = _uuid.v4();
      final foto = await widget.servicos.cofre.guardar(
        dados: proc.bytes,
        miniatura: proc.miniatura,
        hashPronto: proc.sha256,
        id: id,
        vistoriaId: widget.alvo.vistoriaId,
        ambiente: widget.alvo.ambienteNome,
        item: widget.alvo.itemNome,
        itemId: widget.alvo.itemId,
        lente: 'celular',
        capturadaEm: quando,
        origemFoto: 'celular',
        marcacao: marcacao,
        assinatura: proc.hash == 0 || proc.preta || proc.vazia ? null : proc.hash,
        nitidez: proc.nitidez,
      );
      // O temporário da câmera (pasta privada do app) só sai depois de guardado.
      File(caminho).delete().ignore();
      // Foto tremida: aqui só avisa. Quem dispara é o app de câmera do celular,
      // com o Renova por trás, e o Android não manda giroscópio/acelerômetro a
      // app em segundo plano: sem o movimento do disparo, pouca nitidez pode ser
      // só uma parede lisa. O alerta de tremida fica na câmera do app, que mede o movimento.
      final decisao = decidirTremida(nitidez: proc.nitidez);
      if (alerta != null) {
        Telemetria.instancia.anotar('foto_alerta',
            vistoria: widget.alvo.vistoriaId,
            extra: {'foto': id, 'item': widget.alvo.itemId, 'motivo': alerta.codigo, 'via': 'celular'});
      }
      if (mounted) {
        setState(() {
          _fotos = acrescentarFoto(_fotos, foto);
          if (alerta != null) {
            _avisoFoto = alerta.aviso;
          } else if (decisao == DecisaoTremida.avisar) {
            _avisoFoto = 'A última foto pode ter saído tremida. Se quiser, tire outra.';
          }
        });
      }
      _agrupamento = _agrupamento
          .then((_) => widget.servicos.banco.agruparRepetida(foto))
          .then((_) {}, onError: (_) {});
    } catch (e) {
      // A foto crua continua na pasta temporária do app; avisa sem travar.
      if (mounted) {
        setState(() => _marcacoes.remove(marcacao));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao guardar a foto: $e')));
      }
    } finally {
      if (mounted) setState(() => _naFila--);
    }
  }

  Future<void> _sair([String? resultado]) async {
    _reabrir?.cancel();
    _saindo = true;
    // Espera a fila: nenhuma foto fica para trás ao fechar.
    await _fila;
    await _agrupamento;
    if (mounted) Navigator.pop(context, resultado);
  }

  Future<void> _escolherMarcacao() async {
    _reabrir?.cancel();
    final e = await escolherMarcacao(context,
        texto: widget.alvo.texto, exigeCantos: widget.alvo.exigeCantos, atual: _marcacao);
    if (e != null && mounted) setState(() => _marcacao = e.valor);
  }

  @override
  Widget build(BuildContext context) {
    final conf = _conferencia();
    final ultima = _fotos.where((f) => !f.ehVideo).lastOrNull;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (feito, _) {
        if (!feito) _sair();
      },
      child: TelaPonte(
        itemNome: widget.alvo.itemNome,
        ambiente: widget.alvo.ambienteNome,
        fotos: _marcacoes.length,
        guardando: _naFila,
        dica: widget.alvo.exigeCantos ? 'Fotos em X: ${conf.cantosFeitos}/$cantosPorItem' : null,
        proximaFoto: _marcacao ?? 'detalhe / extra',
        faltas: conf.faltamFotos.map((f) => 'falta: $f').join(' · '),
        miniatura: ultima == null
            ? null
            : Image.file(File(ultima.miniatura), fit: BoxFit.cover, cacheWidth: 240, gaplessPlayback: true),
        aviso: _avisoFoto ?? (widget.grandeAngular ? 'Na câmera do celular, toque no 0,5× / 0,6× para o ângulo aberto.' : null),
        abrindo: _naCamera || _reabrir?.isActive == true,
        reabrirSozinha: _escolha.reabrirSozinha,
        temProximo: widget.temProximo,
        aoTirarOutra: _abrirCamera,
        aoPronto: () => _sair(),
        aoProximo: () => _sair('proximo'),
        aoMarcacao: _escolherMarcacao,
        aoReabrirSozinha: (v) {
          _reabrir?.cancel();
          setState(() => _escolha.reabrirSozinha = v);
        },
        aoCameraDoApp: () => _sair('app'),
      ),
    );
  }
}

/// Selo do contador de fotos: ícone de câmera e o número, em azul.
class ContadorFotos extends StatelessWidget {
  final int fotos;
  final double tamanho;

  const ContadorFotos(this.fotos, {super.key, this.tamanho = 1});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$fotos ${fotos == 1 ? 'foto' : 'fotos'}',
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14 * tamanho, vertical: 7 * tamanho),
          decoration: BoxDecoration(
            color: CoresRenova.contador,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color(0x662F6BEA), blurRadius: 16, offset: Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.photo_camera_rounded, color: Colors.white, size: 22 * tamanho),
            SizedBox(width: 7 * tamanho),
            Text('$fotos',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20 * tamanho,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      );
}

/// A tela da ponte, só desenho (a lógica fica em [PonteCameraPage]).
class TelaPonte extends StatelessWidget {
  final String itemNome;
  final String ambiente;
  final int fotos;
  final int guardando;
  final String? dica;
  final String proximaFoto;
  final String faltas;
  final Widget? miniatura;
  final String? aviso;
  final bool abrindo;
  final bool reabrirSozinha;
  final bool temProximo;
  final VoidCallback aoTirarOutra;
  final VoidCallback aoPronto;
  final VoidCallback aoProximo;
  final VoidCallback aoMarcacao;
  final ValueChanged<bool> aoReabrirSozinha;
  final VoidCallback aoCameraDoApp;

  const TelaPonte({
    super.key,
    required this.itemNome,
    this.ambiente = '',
    required this.fotos,
    this.guardando = 0,
    this.dica,
    required this.proximaFoto,
    this.faltas = '',
    this.miniatura,
    this.aviso,
    this.abrindo = false,
    this.reabrirSozinha = true,
    this.temProximo = false,
    required this.aoTirarOutra,
    required this.aoPronto,
    required this.aoProximo,
    required this.aoMarcacao,
    required this.aoReabrirSozinha,
    required this.aoCameraDoApp,
  });

  @override
  Widget build(BuildContext context) {
    const branco = Colors.white;
    return Scaffold(
      backgroundColor: CoresRenova.fundoEscuro,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconButton(
                onPressed: aoPronto,
                tooltip: 'Fechar',
                icon: const Icon(Icons.close_rounded, color: branco, size: 28),
              ),
              const Spacer(),
              ContadorFotos(fotos),
            ]),
            const SizedBox(height: 18),
            if (ambiente.isNotEmpty)
              Text(ambiente.toUpperCase(),
                  style: const TextStyle(
                      color: CoresRenova.textoSecundario, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
            Text(itemNome,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: branco, fontSize: 30, fontWeight: FontWeight.w800, height: 1.15)),
            const SizedBox(height: 6),
            Text(
              guardando > 0
                  ? 'Guardando ${guardando == 1 ? '1 foto' : '$guardando fotos'}…'
                  : (fotos == 0 ? 'Nenhuma foto ainda' : '${fotos == 1 ? '1 foto' : '$fotos fotos'} neste item'),
              style: const TextStyle(color: CoresRenova.textoSecundario, fontSize: 14),
            ),
            const SizedBox(height: 18),
            // Próxima foto (marcação) e o que falta, como na câmera do app.
            Material(
              color: CoresRenova.cartaoEscuro,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: aoMarcacao,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    if (miniatura != null) ...[
                      ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(width: 64, height: 64, child: miniatura)),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (dica != null)
                          Text(dica!, style: const TextStyle(color: CoresRenova.okClaro, fontSize: 13, fontWeight: FontWeight.w600)),
                        Text.rich(TextSpan(children: [
                          const TextSpan(text: 'Próxima foto: ', style: TextStyle(color: CoresRenova.textoSecundario)),
                          TextSpan(text: proximaFoto, style: const TextStyle(color: CoresRenova.destaque, fontWeight: FontWeight.w700)),
                        ]), style: const TextStyle(fontSize: 15)),
                        if (faltas.isNotEmpty)
                          Text(faltas,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: CoresRenova.textoSecundario, fontSize: 12.5)),
                      ]),
                    ),
                    const Icon(Icons.sell_rounded, color: CoresRenova.textoSecundario, size: 20),
                  ]),
                ),
              ),
            ),
            if (aviso != null) ...[
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.blur_on_rounded, color: CoresRenova.destaque, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(aviso!, style: const TextStyle(color: CoresRenova.destaque, fontSize: 13))),
              ]),
            ],
            const Spacer(),
            SizedBox(
              height: 76,
              child: FilledButton.icon(
                onPressed: abrindo ? null : aoTirarOutra,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor: CoresRenova.laranja.withValues(alpha: 0.55),
                  disabledForegroundColor: branco,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 20, fontWeight: FontWeight.w700),
                ),
                icon: abrindo
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: branco))
                    : const Icon(Icons.photo_camera_rounded, size: 30),
                label: Text(abrindo ? 'Abrindo a câmera…' : (fotos == 0 ? 'Tirar foto' : 'Tirar outra')),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: SizedBox(
                  height: 64,
                  child: OutlinedButton.icon(
                    onPressed: aoPronto,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: branco,
                      side: const BorderSide(color: CoresRenova.bordaEscura, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 26),
                    label: const Text('Pronto'),
                  ),
                ),
              ),
              if (temProximo) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: OutlinedButton(
                      onPressed: aoProximo,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: branco,
                        side: const BorderSide(color: CoresRenova.bordaEscura, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      child: const Text('Próximo item ›'),
                    ),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: reabrirSozinha,
              onChanged: aoReabrirSozinha,
              activeThumbColor: branco,
              activeTrackColor: CoresRenova.laranja,
              title: const Text('Abrir a câmera de novo sozinha', style: TextStyle(color: branco, fontSize: 14)),
              subtitle: const Text('Depois de cada foto', style: TextStyle(color: CoresRenova.textoSecundario, fontSize: 12)),
            ),
            TextButton.icon(
              onPressed: aoCameraDoApp,
              style: TextButton.styleFrom(foregroundColor: CoresRenova.textoSecundario),
              icon: const Icon(Icons.camera_rounded, size: 18),
              label: const Text('Usar a câmera do app'),
            ),
          ]),
        ),
      ),
    );
  }
}
