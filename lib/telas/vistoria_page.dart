import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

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
import 'trava_anterior.dart';
import 'trava_inicio.dart';
import '../dominio/modelos.dart';
import '../dominio/modelos_painel.dart' show ModeloAmbiente;
import '../dominio/organizacao.dart';
import '../dominio/reparos.dart';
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
import 'fotos_item_page.dart';
import 'entrada_ambiente_page.dart';
import 'frustrada_sheet.dart';
import 'historico_imovel.dart';
import 'nuvem_widgets.dart';
import 'preparar_celular_page.dart';
import 'reparos_page.dart';
import 'revisao_geral_page.dart';
import 'localizacao_expediente_page.dart';
import 'ui.dart';

part 'vistoria_geral.dart';
part 'vistoria_ambientes.dart';
part 'vistoria_concluir.dart';
part 'vistoria_organizar.dart';
part 'vistoria_ajuste.dart';
part 'vistoria_equipe.dart';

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

class _VistoriaPageState extends State<VistoriaPage> {
  Vistoria? _vistoria;
  List<Ambiente> _ambientes = const [];
  Map<String, List<Item>> _itens = const {};
  bool _ligandoZip = false;
  Map<String, List<String?>> _marcacoes = const {};
  List<Medidor> _medidores = const [];
  final _abertos = <String>{};
  String _busca = '';
  bool _buscando = false;
  bool _concluindo = false;
  bool _revisandoPadrao = false;

  /// Em ajuste: pedidos de refazer reabertos e os itens liberados (id → motivo).
  List<PedidoRefazer> _pedidosAjuste = const [];
  Map<String, String> _liberados = const {};

  /// Saída: o que veio da entrada (chaves, medidores, origem). Nulo = ainda não montada.
  ResumoEntrada? _resumo;

  /// Saída e revistoria: itens comparados com a vistoria anterior.
  bool get _saida => _vistoria?.tipo == TipoVistoria.saida || _vistoria?.tipo == TipoVistoria.revistoria;
  bool _abaGeral = false;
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

  /// Vistoria em equipe (null = um vistoriador só). Ver vistoria_equipe.dart.
  EquipeLocal? _equipe;
  bool _equipeOnline = true;
  Timer? _relogioEquipe;

  /// setState para as extensões nos arquivos `part` (setState é protegido).
  void _atualizar(VoidCallback mudanca) => setState(mudanca);

  @override
  void initState() {
    super.initState();
    _iniciar();
    _iniciarEquipe();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      // Só com esta tela à vista: por baixo da câmera ou do item, redesenhar a cada segundo só gasta bateria.
      if (!mounted || _vistoria?.status != StatusVistoria.emAndamento) return;
      if (ModalRoute.of(context)?.isCurrent ?? true) setState(() {});
    });
  }

  @override
  void dispose() {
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
    // Equipe: traz a estrutura combinada e quem está com cada ambiente.
    if (_equipe != null) unawaited(_sincronizarEquipe(avisar: false));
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

  Future<void> _carregar() async {
    final b = widget.servicos.banco;
    final v = await b.vistoria(widget.vistoriaId);
    final ambientes = await b.ambientes(v.id);
    final itens = {for (final a in ambientes) a.id: await b.itens(a.id)};
    final marcacoes = await b.marcacoesPorItem(v.id);
    final medidores = await b.medidores(v.id);
    final resumo = await b.resumoEntrada(v.id);
    final ajuste = concluidaNoApp(v) ? await b.pedidosEmAjuste(v.id) : const <PedidoRefazer>[];
    final equipe = await EquipeVistoria.daVistoria(b, v.id);
    if (!mounted) return;
    setState(() {
      _equipe = equipe;
      _pedidosAjuste = ajuste;
      _liberados = itensLiberados(ajuste, itens);
      _vistoria = v;
      _ambientes = ambientes;
      _itens = itens;
      _marcacoes = marcacoes;
      _medidores = medidores;
      _resumo = resumo;
      // Abre direto nos medidores enquanto faltarem as fotos deles (etapa obrigatória).
      if (!_jaAbriu) {
        _jaAbriu = true;
        _abaGeral = medidoresNoInicio() && !_medidoresOk && ajuste.isEmpty;
        _conferirLiberacoes();
      }
      if (_etapaMedidores) _abaGeral = true;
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

  bool _pronto(Item i) => _saida ? i.verificado : i.temTexto && (_marcacoes[i.id]?.isNotEmpty ?? false);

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
    final tempo = v?.inicio == null ? '' : Cronometro.formatar(Cronometro(inicio: v!.inicio!, fim: v.fim).decorrido());
    return Scaffold(
      body: SafeArea(
        child: v == null
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                _buscando
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: TextField(
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: 'Buscar item',
                            prefixIcon: const Icon(Icons.search_rounded),
                            fillColor: CoresRenova.painel,
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() {
                                _buscando = false;
                                _busca = '';
                              }),
                            ),
                          ),
                          onChanged: (t) => setState(() => _busca = t.trim().toLowerCase()),
                        ),
                      )
                    : Cabecalho(
                        titulo: v.endereco,
                        selo: Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Selo(rotuloTipo(v.tipo).toUpperCase(), cor: Colors.white, fundo: seloDoTipo(v.tipo)),
                          if (v.codigoRv != null) SeloCodigo(v.codigoRv!),
                        ]),
                        subtitulo: tempo.isEmpty ? null : 'Tempo $tempo',
                        acoes: [
                          ValueListenableBuilder<int>(
                            valueListenable: Desfazer.mudou,
                            builder: (ctx, n, filho) => Desfazer.lista(widget.vistoriaId).isEmpty || _emAjuste
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: BotaoRedondo(Icons.undo_rounded, 'Desfazer', _menuDesfazer),
                                  ),
                          ),
                          if (_saida && _ambientes.isNotEmpty && !_emAjuste) ...[
                            BotaoRedondo(Icons.cleaning_services_rounded, 'Faxina em todo o imóvel', _faxinaGeral),
                            const SizedBox(width: 6),
                          ],
                          if (loteDescreverVale(v.tipo) && IaRemota.configurada && _ambientes.isNotEmpty && !_emAjuste) ...[
                            BotaoRedondo(Icons.auto_awesome_rounded, 'Nova descreve os itens em branco', () => _descreverLote()),
                            const SizedBox(width: 6),
                          ],
                          BotaoRedondo(Icons.map_rounded, 'Abrir no mapa', () => _abrirMapa(v)),
                          const SizedBox(width: 6),
                          BotaoRedondo(Icons.search_rounded, 'Buscar', () => setState(() => _buscando = true)),
                        ],
                      ),
                if (!_buscando) FaixaDeEnvio(vistoriaId: v.id),
                _alternador(),
                Expanded(child: _abaGeral ? _geral(v) : _listaAmbientes()),
              ]),
      ),
      bottomNavigationBar: v == null
          ? null
          // Concluir fica no fim da aba Geral (deslizar), longe de toques sem querer.
          : BarraFlutuante(children: [
              if (_emAjuste)
                AcaoBarra(Icons.cloud_upload_rounded, 'Enviar ajustes', _enviarAjustes, destaque: true)
              else
                // Uma ação principal por tela: com medidor faltando, o laranja é o de fotografar o medidor.
                AcaoBarra(Icons.add_home_work_rounded, 'Ambiente', _adicionarAmbiente, destaque: !(_abaGeral && _faltasMedidores.isNotEmpty)),
            ]),
    );
  }

  Widget _alternador() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: CoresRenova.linha.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            for (final (geral, rotulo) in [(false, 'Ambientes'), (true, 'Geral e medidores')])
              Expanded(
                child: GestureDetector(
                  onTap: () => geral ? setState(() => _abaGeral = true) : _irParaAmbientes(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _abaGeral == geral ? CoresRenova.painel : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: _abaGeral == geral ? sombraSuave : null,
                    ),
                    child: Text(rotulo,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _abaGeral == geral ? CoresRenova.tinta : CoresRenova.apagado)),
                  ),
                ),
              ),
          ]),
        ),
      );
}
