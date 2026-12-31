import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/agenda_remota.dart';
import '../dados/alerta_fornecimento.dart';
import '../dados/assinatura.dart';
import '../dados/camera_sistema.dart';
import '../dados/cofre_fotos.dart' show FotoSalva;
import '../dados/copiloto_regras.dart';
import '../dados/desfazer.dart';
import '../dados/entrada_zip.dart';
import '../dados/estrutura_entrada.dart';
import '../dados/entrada_saida.dart';
import '../dados/equipe_vistoria.dart';
import '../dados/fila_envio.dart';
import '../dados/ia_remota.dart';
import '../dados/itens_novos.dart';
import '../dados/laudo_para_saida.dart';
import '../dados/laudo_renova.dart';
import '../dados/leitor_laudo.dart';
import '../dados/localizacao.dart';
import '../dados/mapa.dart';
import '../dados/painel_remoto.dart';
import '../dados/pdf_entrada.dart';
import '../dados/preferencias.dart';
import '../dados/rastreio.dart';
import '../dados/registro_copiloto.dart';
import '../dados/relatorio_erros.dart';
import '../dados/revisao_padrao.dart';
import '../dados/sessao.dart';
import '../dados/sincronizacao.dart';
import '../dados/snapshot_vistoria.dart' show exportarVistoria, hashSnapshot;
import '../dados/trava_app.dart';
import '../dominio/catalogo.dart';
import '../dominio/coerencia.dart';
import '../dominio/conferencia.dart';
import '../dominio/cronometro.dart';
import '../dominio/divisao.dart';
import '../dominio/fechamento.dart';
import '../dominio/trava_conclusao.dart';
import '../dominio/geofence.dart';
import '../dominio/informativo.dart';
import '../dominio/termo.dart';
import 'trava_anterior.dart';
import 'trava_inicio.dart';
import '../dominio/modelos.dart';
import '../dominio/modelos_painel.dart' show ModeloAmbiente;
import '../dominio/organizacao.dart';
import '../dominio/reparos.dart';
import '../dominio/resumo_envio.dart';
import '../dominio/revisao.dart';
import '../main.dart';
import '../tema.dart';
import 'assinatura_page.dart';
import 'adicionar_ambiente_sheet.dart';
import 'ambiente_item_page.dart';
import 'chaves_sheet.dart';
import 'descrever_lote.dart';
import 'equipe_ambientes.dart';
import 'escolher_subitens.dart';
import 'fala_ambiente_sheet.dart';
import 'fotos_item_page.dart';
import 'entrada_ambiente_page.dart';
import 'envio_page.dart';
import 'frustrada_sheet.dart';
import 'historico_imovel.dart';
import 'nuvem_widgets.dart';
import 'preparar_celular_page.dart';
import 'reparos_page.dart';
import 'termo_page.dart';
import 'revisao_geral_page.dart';
import 'localizacao_expediente_page.dart';
import 'ui.dart';
import 'visor_pdf.dart';

part 'vistoria_geral.dart';
part 'vistoria_ambientes.dart';
part 'vistoria_concluir.dart';
part 'vistoria_organizar.dart';
part 'vistoria_ajuste.dart';
part 'vistoria_equipe.dart';
part 'vistoria_topo.dart';

/// Vistoria, com Geral (dados + medidores) e Ambientes (cartões por ambiente,
/// itens com subitens pendurados, status de texto e fotos). Menus escondidos:
/// as ações ficam na barra flutuante.
class VistoriaPage extends StatefulWidget {
  final Servicos servicos;
  final String vistoriaId;

  const VistoriaPage({super.key, required this.servicos, required this.vistoriaId});

  @override
  State<VistoriaPage> createState() => _VistoriaPageState();
}

enum _Aba { vistoria, imovel, envio }

class _VistoriaPageState extends State<VistoriaPage> {
  Vistoria? _vistoria;
  List<Ambiente> _ambientes = const [];
  Map<String, List<Item>> _itens = const {};
  bool _ligandoZip = false;
  Map<String, List<String?>> _marcacoes = const {};
  List<Medidor> _medidores = const [];
  final _abertos = <String>{};

  /// Item com texto aberto na própria lista (um por vez) e as fotos dele.
  String? _itemAberto;
  Future<List<FotoSalva>>? _fotosDoAberto;

  /// Para reconhecer dois toques rápidos sem atrasar o primeiro.
  Offset _ondeTocou = Offset.zero;
  DateTime _entrouEm = DateTime(2000);
  ({Ambiente ambiente, Item item, DateTime em, Offset onde})? _ultimoToque, _segundoToque;
  String _busca = '';
  bool _buscando = false;
  bool _concluindo = false;
  bool _revisandoPadrao = false;

  /// Em ajuste: pedidos de refazer reabertos e os itens liberados (id → motivo).
  List<PedidoRefazer> _pedidosAjuste = const [];
  Map<String, String> _liberados = const {};

  /// Saída: o que veio da entrada (chaves, medidores, origem). Nulo = ainda não montada.
  ResumoEntrada? _resumo;

  /// Termo de comparecimento assinado na tela.
  Termo? _termo;

  /// Saída livre (entrada de terceiros): o vistoriador faz do zero, sem marcar item nem comparar (Tiago, 27/12/2026).
  bool _livre = false;

  /// Saída ou revistoria, de qualquer tipo de entrada (PDF da entrada, faxina, termo, rótulo SAÍDA).
  bool get _saidaRaw => _vistoria?.tipo == TipoVistoria.saida || _vistoria?.tipo == TipoVistoria.revistoria;

  /// Saída e revistoria: itens comparados com a vistoria anterior. A saída livre não compara: age como entrada.
  bool get _saida => _saidaRaw && !_livre;

  /// Três telas (Tiago, 24/12/2026, igual ao iPhone): Vistoria (ambientes, chaves e finalizar), Imóvel (medidores e
  /// dados) e Envio.
  _Aba _aba = _Aba.vistoria;
  bool get _abaGeral => _aba == _Aba.imovel;
  set _abaGeral(bool sim) => _aba = sim ? _Aba.imovel : _Aba.vistoria;

  /// Fotos de cada item: quantas existem e quantas o servidor já confirmou.
  Map<String, ({int total, int ok})> _fotosSistema = const {};
  ValueListenable<EstadoNuvem>? _envio;
  bool _jaAbriu = false;

  /// Saída nova com a origem indicada pelo servidor: monta sozinha uma vez ao abrir (Tiago 05/11/2026).
  bool _autoOrigem = false;

  /// Entrada em PDF anexada na rescisão (servidor já leu): oferecida ao abrir a saída vazia.
  EntradaPdf? _entradaPdf;
  Timer? _relogio;

  /// Aba Geral: rolagem e a chave de cada medidor (uma pendência leva até ele).
  final _rolagemGeral = ScrollController();
  final _chavesMedidor = {for (final t in TipoMedidor.values) t: GlobalKey()};

  /// Medidor aberto na aba Geral (18/12/2026): os três viram botões e só o escolhido fica aberto.
  /// Nulo = o primeiro que ainda falta.
  TipoMedidor? _medAberto;

  /// Mostra o que falta nos campos dos medidores (tentou concluir sem eles).
  bool _destacarMedidores = false;

  /// "Dados do imóvel" aberto na tela Imóvel.
  bool _verDados = false;
  final _chaveDados = GlobalKey();

  /// Vistoria em equipe (null = um vistoriador só). Ver vistoria_equipe.dart.
  EquipeLocal? _equipe;
  bool _equipeOnline = true;
  Timer? _relogioEquipe;

  /// PDF em meia tela: o topo deixa de ficar preso e rola junto com a lista, como no iPhone (sobra tela para a vistoria).
  bool _topoSolto = false;
  void _aoMudarPdf() {
    final solto = VisorPdf.aberto.value?.modo == ModoPdf.meia && VisorPdf.telasCheias.value == 0;
    if (mounted && solto != _topoSolto) setState(() => _topoSolto = solto);
  }

  /// setState para as extensões nos arquivos `part` (setState é protegido).
  void _atualizar(VoidCallback mudanca) => setState(mudanca);

  @override
  void initState() {
    super.initState();
    _iniciar();
    _iniciarEquipe();
    // A cada foto confirmada no servidor, os ambientes prontos mostram "N fotos no sistema".
    _envio = Sincronizacao.instancia.estadoDa(widget.vistoriaId)..addListener(_lerFotosNoSistema);
    VisorPdf.aberto.addListener(_aoMudarPdf);
    VisorPdf.telasCheias.addListener(_aoMudarPdf);
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      // Só com esta tela à vista: por baixo da câmera ou do item, redesenhar a cada segundo só gasta bateria.
      // O tempo só aparece na tela Imóvel, com os dados abertos.
      if (!mounted || _aba != _Aba.imovel || !_verDados || _vistoria?.status != StatusVistoria.emAndamento) return;
      if (ModalRoute.of(context)?.isCurrent ?? true) setState(() {});
    });
  }

  @override
  void dispose() {
    _envio?.removeListener(_lerFotosNoSistema);
    VisorPdf.aberto.removeListener(_aoMudarPdf);
    VisorPdf.telasCheias.removeListener(_aoMudarPdf);
    _relogio?.cancel();
    _relogioEquipe?.cancel();
    _rolagemGeral.dispose();
    super.dispose();
  }

  Future<void> _iniciar() async {
    final v = await widget.servicos.banco.vistoria(widget.vistoriaId);
    // Só começa a próxima com a anterior finalizada (22/12/2026).
    if (!mounted) return;
    final proxima = await podeComecarProxima(context, widget.servicos, v);
    if (!mounted) return;
    if (!proxima.pode) {
      final anterior = proxima.abrir;
      if (anterior == null) {
        Navigator.of(context).maybePop();
      } else {
        await Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => VistoriaPage(servicos: widget.servicos, vistoriaId: anterior)));
      }
      return;
    }
    // Trava de GPS ao iniciar (17/12/2026): quem a equipe marcou só inicia a até 150 m do endereço.
    if (v.status == StatusVistoria.agendada && mounted && !await podeIniciarNoEndereco(context, v)) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    // O cronômetro começa quando a vistoria é aberta pela primeira vez.
    if (v.status == StatusVistoria.agendada) {
      final iniciada = await widget.servicos.banco.iniciar(v.id);
      // Check-in de início (onde começou), sem travar a abertura da vistoria.
      unawaited(() async {
        Posicao? p;
        try {
          p = await posicaoAtual();
        } catch (_) {}
        await Rastreio.instancia.checkin(iniciada, 'inicio', posicao: p);
        // Primeiro expediente: explica e pede "Permitir o tempo todo" (uma vez só).
        if (mounted) await mostrarExplicacaoSePreciso(context, widget.servicos.banco);
      }());
    } else if (v.status == StatusVistoria.emAndamento) {
      // Vistoria já aberta (ou criada sem agendamento): garante a localização ligada
      // para o mapa do painel (pede a permissão se ainda não foi dada) e envia já.
      unawaited(() async {
        try {
          await posicaoAtual();
        } catch (_) {}
        if (mounted) await mostrarExplicacaoSePreciso(context, widget.servicos.banco);
        await Rastreio.instancia.tique();
      }());
    }
    await _carregar();
    _ligarEntradaZip();
    if (_saidaRaw) unawaited(_baixarPdfDaEntrada());
    // Equipe: traz a estrutura combinada e quem está com cada ambiente.
    if (_equipe != null) unawaited(_sincronizarEquipe(avisar: false));
  }

  /// O PDF da vistoria inicial vem junto com a vistoria, para abrir no imóvel mesmo sem sinal (Tiago, 24/12/2026).
  Future<void> _baixarPdfDaEntrada() async {
    final agenda = await AgendaRemota.lerCache();
    await PdfEntrada.preparar(widget.servicos.banco, agenda?.itens ?? const []);
  }

  /// Toda vistoria confere de novo se alguma liberação do celular foi desligada.
  Future<void> _conferirLiberacoes() async {
    final faltam = await liberacoesFaltando();
    if (faltam.isEmpty || !mounted) return;
    final navegador = Navigator.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text('Falta liberar: ${faltam.join(', ')}.'),
      // O aviso continua na tela depois que a vistoria fecha: o botão usa o navegador, não esta tela.
      action: SnackBarAction(
          label: 'Liberar',
          onPressed: () {
            if (navegador.mounted) abrirPrepararCelular(navegador.context);
          }),
    ));
  }

  Future<void> _lerFotosNoSistema() async {
    try {
      final l = await widget.servicos.banco.db.rawQuery(
          'SELECT item_id, COUNT(*) AS total, SUM(CASE WHEN enviada_em IS NULL THEN 0 ELSE 1 END) AS ok '
          'FROM foto WHERE vistoria_id = ? AND oculta = 0 GROUP BY item_id',
          [widget.vistoriaId]);
      if (!mounted) return;
      final novo = {
        for (final m in l) m['item_id'] as String: (total: m['total'] as int, ok: (m['ok'] as num?)?.toInt() ?? 0),
      };
      if (!mapEquals(novo, _fotosSistema)) setState(() => _fotosSistema = novo);
    } catch (_) {
      // Só um número na tela: na próxima foto confirmada lê de novo.
    }
  }

  Future<void> _carregar() async {
    unawaited(_lerFotosNoSistema());
    final b = widget.servicos.banco;
    final v = await b.vistoria(widget.vistoriaId);
    final livre = await b.saidaLivre(v.id);
    final ambientes = await b.ambientes(v.id);
    final itens = {for (final a in ambientes) a.id: await b.itens(a.id)};
    final marcacoes = await b.marcacoesPorItem(v.id);
    final medidores = await b.medidores(v.id);
    final resumo = await b.resumoEntrada(v.id);
    final termo = await b.termo(v.id);
    final ajuste = concluidaNoApp(v) ? await b.pedidosEmAjuste(v.id) : const <PedidoRefazer>[];
    final equipe = await EquipeVistoria.daVistoria(b, v.id);
    if (!mounted) return;
    setState(() {
      _equipe = equipe;
      _pedidosAjuste = ajuste;
      _liberados = itensLiberados(ajuste, itens);
      _vistoria = v;
      _livre = livre;
      _ambientes = ambientes;
      _itens = itens;
      _registros = {
        for (final a in ambientes)
          for (final i in itens[a.id] ?? const <Item>[])
            if (registroDoItem(a.nome, i.nome, i.situacao) != null) i.id,
      };
      _marcacoes = marcacoes;
      _medidores = medidores;
      _resumo = resumo;
      _termo = termo;
      // Abre direto nos medidores enquanto faltarem as fotos deles (etapa obrigatória).
      if (!_jaAbriu) {
        _jaAbriu = true;
        _abaGeral = medidoresNoInicio() && !_medidoresOk && ajuste.isEmpty;
        _conferirLiberacoes();
      }
      if (_etapaMedidores && _aba == _Aba.vistoria) _abaGeral = true;
      // Em ajuste: os ambientes com itens pedidos ficam abertos.
      if (ajuste.isNotEmpty && _abertos.isEmpty) {
        _abertos.addAll({for (final p in ajuste) p.ambienteId});
      }
      // Primeiro ambiente com pendência fica aberto.
      if (_abertos.isEmpty) {
        final a = ambientes.where((a) => !_completo(a)).firstOrNull ?? ambientes.firstOrNull;
        if (a != null) _abertos.add(a.id);
      }
    });
    // Saída (ou revistoria) ainda vazia e o servidor achou a entrada do mesmo imóvel: já monta, sem o vistoriador procurar.
    // Quem tocou em "Começar sem entrada" e ainda não criou nenhum ambiente também recebe o PDF que chegou depois.
    if (!_autoOrigem && _saida && ambientes.isEmpty && (resumo == null || resumo.origem == 'nenhuma') &&
        (v.status == StatusVistoria.agendada || v.status == StatusVistoria.emAndamento)) {
      _autoOrigem = true;
      final o = _origemIndicada(v);
      if (o != null && resumo == null) {
        unawaited(v.tipo == TipoVistoria.revistoria ? _montarComSaidaRemota(o.id) : _montarComEntradaRemota(o.id));
      } else if (v.agendaId != null) {
        // Sem a origem no sistema: veio o PDF da vistoria inicial (entrada para a saída, saída para a revistoria),
        // anexado no agendamento ou na rescisão? Oferece montar ou abrir. Tiago 08/11/2026.
        unawaited(AgendaRemota.entradaPdf(v.agendaId!).then((e) {
          if (e == null || !mounted) return;
          setState(() => _entradaPdf = e);
          // Já começou sem entrada: só monta sozinho se a leitura do PDF estiver pronta (não reabre a pergunta).
          if (resumo != null && e.laudo == null) return;
          _escolherEntradaPdf(automatico: true);
        }));
      }
    }
  }

  /// Itens só de registro (Observação e Termo): prontos com texto ou foto; nunca contam como pendência.
  Set<String> _registros = const {};

  /// Os itens e ambientes que entram na conferência (sem os registros).
  Map<String, List<Item>> get _itensConferir {
    final r = _registros;
    if (r.isEmpty) return _itens;
    return {for (final e in _itens.entries) e.key: [for (final i in e.value) if (!r.contains(i.id)) i]};
  }

  List<Ambiente> get _ambientesComItens {
    final r = _registros;
    if (r.isEmpty) return _ambientes;
    return [
      for (final a in _ambientes)
        if (!(_itens[a.id] ?? const <Item>[]).any((i) => r.contains(i.id)) || _itensConferir[a.id]!.isNotEmpty) a,
    ];
  }

  bool _pronto(Item i) => _registros.contains(i.id)
      ? i.temTexto || (_marcacoes[i.id]?.isNotEmpty ?? false)
      : _saida ? i.verificado : i.temTexto && (_marcacoes[i.id]?.isNotEmpty ?? false);

  bool _completo(Ambiente a) {
    final itens = _itens[a.id] ?? const <Item>[];
    return itens.isNotEmpty && itens.every(_pronto);
  }

  /// Tela já fechada (a resposta chegou depois): não há onde avisar.
  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<bool> _confirmar(String pergunta) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(pergunta),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final v = _vistoria;
    final rodape = v == null ? null : _rodape(v);
    return Scaffold(
      // A lista passa por baixo do botão laranja, que esmaece o fim (como no iPhone).
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: v == null
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                if (!_topoSolto) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _topo(v)),
                Expanded(
                  key: const ValueKey('conteudo'),
                  child: switch (_aba) {
                    _Aba.vistoria => Listener(
                        onPointerDown: _desceuNaLista, onPointerUp: _subiuNaLista, child: _listaAmbientes()),
                    _Aba.imovel => _geral(v),
                    _Aba.envio => AbaEnvio(
                        banco: widget.servicos.banco,
                        cabeca: _cabecaSolta(v),
                        aoAbrir: (id) {
                          if (id == v.id) return _irParaAmbientes();
                          Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
                              builder: (_) => VistoriaPage(servicos: widget.servicos, vistoriaId: id)));
                        },
                      ),
                  },
                ),
              ]),
      ),
      bottomNavigationBar: rodape,
    );
  }
}
