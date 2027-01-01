import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../dados/agenda_remota.dart';
import '../dados/cofre_fotos.dart';
import '../dados/copiloto_regras.dart';
import '../dados/desfazer.dart';
import '../dados/ditado_app.dart';
import '../dados/ia_remota.dart';
import '../dados/pdf_entrada.dart';
import '../dados/preferencias.dart';
import '../dados/registro_copiloto.dart';
import '../dados/sessao.dart';
import '../dados/sincronizacao.dart';
import '../dominio/catalogo.dart';
import '../dominio/coerencia.dart';
import '../dominio/componentes.dart';
import '../dominio/conferencia.dart';
import '../dominio/copiar_item.dart';
import '../dominio/correcao.dart';
import '../dominio/estrutura.dart';
import '../dominio/fichas.dart';
import '../dominio/informativo.dart';
import '../dominio/modelos.dart';
import '../dominio/nome_digitado.dart';
import '../dominio/organizacao.dart';
import '../dominio/redator.dart';
import '../dominio/reparos.dart';
import '../dominio/resumo_ambiente.dart';
import '../dominio/trava_conclusao.dart';
import '../main.dart';
import '../tema.dart';
import 'camera_sequencia_page.dart';
import 'comparar_fotos_page.dart';
import 'componente_sheet.dart';
import 'conferir_pecas_sheet.dart';
import 'descrever_lote.dart';
import 'correcao_sheet.dart';
import 'escolher_subitens.dart';
import 'fala_ambiente_sheet.dart';
import 'ficha_campos.dart';
import 'fotos_item_page.dart';
import 'nuvem_widgets.dart';
import 'ui.dart';
import 'visor_pdf.dart';

part 'item_widgets.dart';
part 'item_saida.dart';
part 'item_detalhes.dart';
part 'item_ia.dart';

/// Item do ambiente: TEXTO PRIMEIRO, montado com toques (Material, Pintura,
/// Cor, Estado) já no padrão Renova; ditado por voz no próprio card; IA só
/// para quem quiser. Depois as fotos; "Próximo item" só quando o vistoriador pedir.
class AmbienteItemPage extends StatefulWidget {
  final Servicos servicos;
  final Vistoria vistoria;
  final Ambiente ambiente;
  final String itemIdInicial;

  /// Vistoria concluída em ajuste: só estes itens (id → motivo do pedido de
  /// refazer) abrem e navegam; nada de acrescentar subitem. Nulo = normal.
  final Map<String, String>? ajustes;

  const AmbienteItemPage({
    super.key,
    required this.servicos,
    required this.vistoria,
    required this.ambiente,
    required this.itemIdInicial,
    this.ajustes,
  });

  @override
  State<AmbienteItemPage> createState() => _AmbienteItemPageState();
}

class _AmbienteItemPageState extends State<AmbienteItemPage> with WidgetsBindingObserver {
  static const _redator = Redator();

  List<Item> _itens = const [];

  /// Saída com a estrutura da entrada travada (16/12/2026): item da entrada não renomeia, não apaga, não ganha subitem.
  bool _estruturaTravada = false;

  /// Ambiente novo da saída: só descreve alteração, sem reparo.
  bool _ambienteSemReparo = false;

  /// Todos os itens do ambiente (no ajuste, [_itens] tem só os liberados): numeração e item principal.
  List<Item> _itensDoAmbiente = const [];
  int _indice = 0;
  List<FotoSalva> _fotos = const [];

  final _descricao = TextEditingController();
  int _quantidade = 1;
  String _material = '';
  String _pintura = '';
  String _cor = '';
  String _estado = '';
  Map<String, Object?> _respostas = {};

  /// Enquanto verdadeiro, a descrição acompanha os toques; ao digitar/ditar, para.
  bool _auto = true;
  bool _mudandoTexto = false;

  /// Ditado do app inteiro (DitadoApp, 20/12/2026): o microfone segue na troca de tela e só para com 5 s de
  /// silêncio. Aqui só se diz para qual item vai o texto.
  bool get _ouvindo => DitadoApp.instancia.ouvindoPara(_item?.id ?? '');

  void _aoMudarDitado() {
    if (!mounted) return;
    final aviso = DitadoApp.instancia.aviso;
    if (aviso != null && ModalRoute.of(context)?.isCurrent == true) {
      DitadoApp.instancia.aviso = null;
      _avisar(aviso);
    }
    setState(() {});
  }

  /// Este item passa a receber o ditado (o que for falado entra no texto dele e é gravado).
  void _destinoDitado() {
    final item = _item;
    if (item == null) return;
    final id = item.id;
    final banco = widget.servicos.banco;
    bool aqui() => mounted && _item?.id == id;
    DitadoApp.instancia.destino(DestinoDitado(
      chave: id,
      texto: () => aqui() ? _descricao.text : item.descricao,
      cursor: () {
        if (!aqui()) return item.descricao.length;
        final sel = _descricao.selection;
        return _focoDescricao.hasFocus && sel.isValid ? sel.end : _descricao.text.length;
      },
      aplicar: (texto, cursor) {
        if (!aqui()) {
          // Saiu do item com o microfone aberto: o que ainda foi falado vai direto para o item certo.
          unawaited(banco.gravarDescricao(id, texto));
          return;
        }
        _auto = false;
        if (_descricao.text == texto) return;
        _mudandoTexto = true;
        _descricao.value =
            TextEditingValue(text: texto, selection: TextSelection.collapsed(offset: cursor.clamp(0, texto.length)));
        _mudandoTexto = false;
        _salvarEmInstantes();
      },
    ));
  }
  final _focoDescricao = FocusNode();
  /// Item em que a Nova está trabalhando: o botão gira só nele, e a resposta volta só para ele.
  String? _iaItemId;
  bool get _iaTrabalhando => _iaItemId != null && _iaItemId == _item?.id;

  /// Respostas da Nova que chegaram depois de o vistoriador mudar de item: ficam
  /// guardadas para o item que pediu e aparecem quando ele volta (nunca caem em outro item).
  final Map<String, void Function()> _iaPendente = {};
  List<ContagemIa> _contagemIa = const [];

  /// Avisa a folha de Detalhes (aberta por cima) que algo mudou.
  final _versao = ValueNotifier(0);

  // Saída: situação, classificação, reparo e as fotos da entrada.
  String _situacao = '';
  String _classificacao = '';
  String _reparo = '';

  /// O vistoriador já escolheu a classificação (a sugestão de estrutura não mexe mais).
  bool _classificacaoEscolhida = false;

  /// "Estrutura · locador" marcada pelo app a partir do texto (sai se o texto mudar).
  bool _estruturaSugerida = false;
  String _reparoSugerido = '';
  List<FotoSalva> _fotosEntrada = const [];
  List<String> _avisosIa = const [];

  /// Há PDF da vistoria inicial para esta agenda (o item ganha "Ver no PDF").
  bool _temPdf = false;

  Future<void> _verSeTemPdf() async {
    final id = widget.vistoria.agendaId;
    if (id == null || !_saida) return;
    try {
      final s = await situacaoDoPdf(id);
      if (mounted && s.tem != _temPdf) setState(() => _temPdf = s.tem);
    } catch (_) {}
  }

  final _prefs = Preferencias.instancia;

  /// Mesmo tipo de item já preenchido em outros ambientes (para copiar e para
  /// mostrar primeiro as escolhas mais usadas). Lido ao abrir os Detalhes.
  List<ModeloDeItem> _modelos = const [];

  /// Itens dos outros ambientes (não mudam enquanto esta tela está aberta): lidos uma vez só.
  List<(String, List<Item>)>? _outrosAmbientes;

  /// Defeito acabado de marcar na ficha: os Detalhes pedem a foto dele.
  String _fotografarDefeito = '';

  /// Aviso de regra aplicada na ficha ("Novo não tem defeito…"), mostrado nos Detalhes.
  String _avisoFicha = '';

  /// Garantia da locação (vem da agenda do painel): Seguro fiança, Título, Credaluga e
  /// Garantidora pedem pintura nova em Teto, Paredes, Portas e Janelas.
  String _garantia = '';

  Future<String> _lerGarantia() async {
    final propria = (await widget.servicos.banco.vistoria(widget.vistoria.id)).garantia;
    if (propria.isNotEmpty) return propria;
    final agenda = widget.vistoria.agendaId;
    if (agenda == null) return '';
    try {
      final c = await AgendaRemota.lerCache();
      for (final a in c?.itens ?? const <AgendaItem>[]) {
        if (a.id == agenda) return a.garantia;
      }
    } catch (_) {}
    return '';
  }

  Item? get _item => _itens.isEmpty ? null : _itens[_indice];

  Ficha get _ficha => widget.servicos.fichas.fichaPara(_item?.nome ?? '');

  /// Item com ficha própria (porta, parede, piso…) usa o checklist; senão os chips antigos.
  bool get _usaFicha => _ficha.id != 'generica' && _ficha.campos.isNotEmpty;

  /// setState para as extensões nos arquivos `part` (setState é protegido).
  /// Toda mudança feita por lá também entra na gravação automática.
  void _atualizar(VoidCallback mudanca) {
    setState(mudanca);
    _salvarEmInstantes();
  }

  @override
  void initState() {
    super.initState();
    widget.servicos.banco.saidaLivre(widget.vistoria.id).then((v) {
      if (mounted && v != _livre) setState(() => _livre = v);
    });
    // Deixa a câmera pronta (lista de câmeras e lentes) para o "Fotografar" abrir na hora.
    aquecerCamera();
    _descricao.addListener(() {
      if (!_mudandoTexto && !_ouvindo) _auto = false;
      // Escrito, ditado ou trocado pela Nova: confere sinal de estrutura (saída).
      _sugerirEstrutura();
      if (!_mudandoTexto) _salvarEmInstantes();
      // Digitou enquanto dita: o que digitou fica, e o ditado segue dali.
      if (!_mudandoTexto) {
        final sel = _descricao.selection;
        DitadoApp.instancia
            .textoMudouPorFora(_item?.id, _descricao.text, sel.isValid ? sel.end : _descricao.text.length);
      }
      setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
    DitadoApp.instancia.addListener(_aoMudarDitado);
    _prefs.carregar().then((_) {
      if (mounted) setState(() {});
    });
    _carregar(widget.itemIdInicial);
    _verSeTemPdf();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gravacao?.cancel();
    _versao.dispose();
    // O microfone não para ao sair (regra do Tiago); o que ainda for falado grava direto neste item.
    DitadoApp.instancia.removeListener(_aoMudarDitado);
    _focoDescricao.dispose();
    _descricao.dispose();
    super.dispose();
  }

  /// Número do ambiente no laudo (1, 2, 3…), para mostrar 2.3 / 2.3.1 no topo.
  int _numeroAmbiente = 0;

  /// Fotos já lidas por item (e as da entrada, na saída): voltar ou avançar
  /// mostra as miniaturas na hora; o banco confere logo depois.
  final _cacheFotos = <String, List<FotoSalva>>{};
  final _cacheFotosEntrada = <String, List<FotoSalva>>{};

  /// Quantas fotos cada item tem (resumo do ambiente no pé da tela).
  Map<String, int> _contagemFotos = const {};

  /// Gravações em fila: uma de cada vez, na ordem em que foram pedidas
  /// (trocar de item não espera o banco, e nada se sobrepõe ou se perde).
  Future<void> _filaGravacao = Future.value();

  /// Lê ambientes e itens do banco: só ao abrir e quando a lista muda
  /// (subitem novo). Trocar de item usa o que já está na memória.
  Future<void> _carregar(String itemId) async {
    await _filaGravacao;
    if (_numeroAmbiente == 0) {
      final ambientes = await widget.servicos.banco.ambientes(widget.vistoria.id);
      _numeroAmbiente = ambientes.indexWhere((a) => a.id == widget.ambiente.id) + 1;
    }
    if (_garantia.isEmpty) _garantia = await _lerGarantia();
    final todos = await widget.servicos.banco.itens(widget.ambiente.id);
    final contagem = await widget.servicos.banco.fotosPorItem(widget.vistoria.id);
    final ajustes = widget.ajustes;
    final itens = ajustes == null ? todos : todos.where((i) => ajustes.containsKey(i.id)).toList();
    if (!mounted) return;
    final i = itens.indexWhere((x) => x.id == itemId);
    final travada = await widget.servicos.banco.ambienteDaEntrada(widget.ambiente.id);
    final semReparo = await widget.servicos.banco.ambienteSemReparo(widget.ambiente.id);
    if (!mounted) return;
    setState(() {
      _estruturaTravada = travada;
      _ambienteSemReparo = semReparo;
      _itensDoAmbiente = todos;
      _itens = itens;
      _contagemFotos = contagem;
      _indice = i < 0 ? 0 : i;
    });
    _preencher();
  }

  Future<void> _preencher() async {
    final item = _item;
    if (item == null) return;
    // PDF da entrada aberto (ou minimizado): vai junto para este item.
    VisorPdf.acompanhar(widget.vistoria.agendaId, widget.ambiente.nome, item.nome);
    _destinoDitado();
    _quantidade = item.quantidade;
    _material = item.material;
    _pintura = item.pintura;
    _cor = item.cor;
    _estado = item.estado;
    _respostas = respostasDeJson(item.ficha);
    if (!_saida) _respostas = comTipoPeloNome(widget.servicos.fichas.fichaPara(item.nome), item.nome, _respostas);
    // Garantia que pede pintura nova: item ainda em branco já começa com pintura nova.
    if (!_saida &&
        _respostas.isEmpty &&
        garantiaPedePinturaNova(_garantia) &&
        fichasDaPinturaNova.contains(widget.servicos.fichas.fichaPara(item.nome).id)) {
      _respostas = {'pintura': 'nova'};
    }
    _fotografarDefeito = '';
    _avisoFicha = '';
    _modelos = const [];
    _contagemIa = const [];
    _avisosIa = const [];
    _situacao = item.situacao;
    _classificacao = item.classificacao;
    _reparo = item.reparo;
    // Quem classificou (26/11/2026): escolha do vistoriador vale sempre; a da NOVA vale mais que a regra do texto.
    // Classificação antiga sem registro de origem = escolha do vistoriador.
    final origemCl = origemClassificacao(item.id);
    _classificacaoEscolhida = item.classificacao.isNotEmpty && (origemCl.isEmpty || origemCl == 'manual');
    _estruturaSugerida = item.classificacao.isNotEmpty && origemCl == 'regra';
    _reparoSugerido = '';
    // Fotos já lidas aparecem na hora (nunca as do item anterior).
    _fotos = _cacheFotos[item.id] ?? const [];
    _fotosEntrada = _cacheFotosEntrada[item.id] ?? const [];
    if (_saida) {
      // Na saída o texto é o que mudou; não há frase automática.
      _auto = false;
      _trocarTexto(item.descricao);
    } else {
      _auto = item.descricao.isEmpty || item.descricao == _fraseDosCampos(item);
      // No automático, a frase já aparece montada pelos campos escolhidos.
      _trocarTexto(_auto ? _fraseDosCampos(item.copyWith(descricao: '')) : item.descricao);
    }
    if (mounted) setState(() {});
    // Avisos da conferência foto × texto feita ao sair do item (A1+A3): aparecem ao voltar nele.
    if (!_saida) {
      avisosGuardadosDoItem(widget.servicos, item).then((av) {
        if (av.isNotEmpty && mounted && _item?.id == item.id && _avisosIa.isEmpty) setState(() => _avisosIa = av);
      }, onError: (_) {});
    }
    // Resposta da Nova que chegou enquanto o vistoriador estava em outro item.
    final pendente = _iaPendente.remove(item.id);
    if (pendente != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _item?.id == item.id) pendente();
      });
    }
    await _lerFotos(item);
    // O vizinho da frente (e o de trás) já ficam com as fotos prontas.
    for (final d in const [1, -1]) {
      final j = _indice + d;
      if (j >= 0 && j < _itens.length && !_cacheFotos.containsKey(_itens[j].id)) {
        _lerFotos(_itens[j]).ignore();
      }
    }
  }

  /// Fotos do item (e da entrada, na saída) do banco para a memória; se é o
  /// item na tela, atualiza as miniaturas.
  Future<void> _lerFotos(Item item) async {
    final fotos = await widget.servicos.banco.fotosDoItem(item.id);
    final entrada = _saida
        ? (await widget.servicos.banco.fotosDaEntrada(item)).where((f) => !f.ehVideo).toList()
        : const <FotoSalva>[];
    _cacheFotos[item.id] = fotos;
    _cacheFotosEntrada[item.id] = entrada;
    if (entrada.isNotEmpty) {
      // Fotos da entrada já descendo: as deste item primeiro (a original), e a entrada inteira por trás, em paralelo.
      for (final f in entrada) {
        Sincronizacao.instancia.garantirArquivo(f).ignore();
      }
      unawaited(Sincronizacao.instancia.preBaixarFotos(entrada.first.vistoriaId));
    }
    if (!mounted) return;
    final contagem = _contagemFotos[item.id] ?? 0;
    final naTela = _item?.id == item.id;
    if (!naTela && contagem == fotos.length) return;
    setState(() {
      _contagemFotos = {..._contagemFotos, item.id: fotos.length};
      if (naTela) {
        _fotos = fotos;
        _fotosEntrada = entrada;
      }
    });
  }

  void _trocarTexto(String t) {
    _mudandoTexto = true;
    _descricao.text = t;
    _mudandoTexto = false;
    // Trocado pelo app (IA, refazer frase) durante o ditado: o ditado continua no fim.
    DitadoApp.instancia.textoMudouPorFora(_item?.id, t, t.length);
  }

  Item _doFormulario() {
    if (_saida) {
      return _item!.copyWith(
        descricao: _descricao.text.trim(),
        ficha: respostasParaJson(_respostas),
        situacao: _situacao,
        classificacao: _classificacao,
        reparo: _reparo,
      );
    }
    if (!_usaFicha) {
      return _item!.copyWith(
        quantidade: _quantidade,
        material: _material,
        pintura: _pintura,
        cor: _cor,
        estado: _estado,
        descricao: _descricao.text.trim(),
        ficha: respostasParaJson(_respostas),
      );
    }
    // Com ficha: os campos clássicos (material/pintura/cor/estado) seguem
    // preenchidos para o laudo e o painel.
    String txt(String id) => _respostas[id] is String ? _respostas[id] as String : '';
    return _item!.copyWith(
      quantidade: _quantidade,
      material: txt('material'),
      pintura: txt('pintura'),
      cor: _respostas['cor'] == null ? '' : descreverCor(_respostas['cor']),
      estado: txt('estado').isNotEmpty ? txt('estado') : txt('estado_material'),
      descricao: _descricao.text.trim(),
      ficha: respostasParaJson(_respostas),
    );
  }

  String _fraseDosCampos(Item i) {
    final String base;
    if (!_usaFicha) {
      base = _redator.corrigir(_redator.compor(i)).texto;
    } else {
      final f = widget.servicos.fichas.comporFrase(_ficha, _respostas);
      base = f.isEmpty ? '' : _redator.corrigir(f).texto;
    }
    return juntarFraseEComponentes(base, componentesDe(_respostas));
  }

  /// Um toque num chip: atualiza o campo e, se a descrição está no automático, a frase.
  ///
  /// Toques seguidos (checklist rápido) viram UM cálculo da frase e UM redesenho da tela,
  /// no fim do quadro: o toque responde na hora e o texto não fica para trás (Tiago, 02/11/2026).
  void _mudar(void Function() mudanca) {
    mudanca();
    _versao.value++;
    if (_mudancaPendente) return;
    _mudancaPendente = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _aplicarMudancaPendente());
    WidgetsBinding.instance.scheduleFrame();
  }

  bool _mudancaPendente = false;

  /// Monta a frase e redesenha uma vez só (também chamado antes de gravar ou trocar de item).
  void _aplicarMudancaPendente() {
    if (!_mudancaPendente) return;
    _mudancaPendente = false;
    if (!mounted) return;
    if (_auto) _trocarTexto(_fraseDosCampos(_doFormulario().copyWith(descricao: '')));
    setState(() {});
    _salvarEmInstantes();
  }

  /// Gravação automática: o que foi digitado, ditado ou tocado vai para o banco
  /// do celular segundos depois, sem esperar a troca de tela.
  Timer? _gravacao;
  void _salvarEmInstantes() {
    _gravacao?.cancel();
    final alvo = _item?.id;
    _gravacao = Timer(const Duration(milliseconds: 400), () {
      // Só grava se a tela ainda está no mesmo item (a troca de item já grava na hora).
      if (mounted && _item?.id == alvo) _salvar();
    });
  }

  /// App indo para o fundo (ligação, outro app, tela apagada): grava na hora,
  /// porque o Android pode fechar o app sem aviso.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.inactive ||
        estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.detached) {
      _salvar();
    }
  }

  /// Salva sem perguntar a cada troca de tela: nada se perde. Fotografa o
  /// formulário agora (memória atualizada na hora) e grava na fila, por trás.
  /// Último texto de preenchimento já avisado (para não repetir o aviso a cada gravação).
  String? _preenchimentoAvisado;

  Future<void> _salvar() {
    // Aviso NA HORA (07/12/2026): "Sistema." e afins não descrevem o item, e a vistoria não conclui com isso.
    final escrito = _descricao.text.trim();
    if (mounted && escrito != _preenchimentoAvisado && palavraDePreenchimento(escrito)) {
      _preenchimentoAvisado = escrito;
      _avisar('"$escrito" não descreve o item. Escreva material, cor e estado: com esse texto a vistoria não conclui.');
    }
    if (_mudancaPendente) {
      _mudancaPendente = false;
      if (_auto && _item != null) _trocarTexto(_fraseDosCampos(_doFormulario().copyWith(descricao: '')));
    }
    _gravacao?.cancel();
    if (_item == null) return _filaGravacao;
    final item = _doFormulario();
    _guardarNaMemoria(item);
    return _gravarNaFila(item);
  }

  /// Entra na fila de gravação (uma de cada vez, na ordem); erro numa
  /// gravação não trava as próximas.
  Future<void> _gravarNaFila(Item item) {
    final banco = widget.servicos.banco;
    return _filaGravacao = _filaGravacao.then((_) => banco.salvarItem(item)).catchError((Object _) {});
  }

  /// Atualiza o item nas listas da memória (itens navegáveis e do ambiente).
  void _guardarNaMemoria(Item item) {
    List<Item> trocar(List<Item> l) => [for (final i in l) i.id == item.id ? item : i];
    _itens = trocar(_itens);
    _itensDoAmbiente = trocar(_itensDoAmbiente);
  }

  /// Troca de item na hora: o anterior é gravado por trás (fila) e a tela
  /// já mostra o próximo, com as fotos que já estavam na memória.
  void _irPara(int indice) {
    if (indice < 0 || indice >= _itens.length || indice == _indice) return;
    _pararDitado();
    _limparFimDoTexto();
    _salvar();
    _corrigirAoSair();
    setState(() => _indice = indice);
    _preencher();
  }

  /// A mesma fala do ambiente da tela Vistoria, sem sair do item.
  Future<void> _falarAmbiente() async {
    final id = _item?.id;
    if (id == null) return;
    _pararDitado();
    await _salvar(); // o que está escrito agora entra antes: a fala soma, não sobrescreve
    if (!mounted) return;
    final banco = widget.servicos.banco;
    final n = await falarAmbiente(context,
        banco: banco,
        vistoriaId: widget.vistoria.id,
        ambiente: widget.ambiente.titulo,
        itens: [
          for (final i in _itensDoAmbiente)
            if (registroDoItem(widget.ambiente.nome, i.nome, i.situacao) == null) i
        ],
        tipoVistoria: widget.vistoria.tipo.name);
    if (n == 0 || !mounted) return;
    await _carregar(_item?.id ?? id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Texto colocado em $n ${n == 1 ? 'item' : 'itens'}.'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
            label: 'DESFAZER',
            onPressed: () async {
              await _salvar();
              await Desfazer.desfazer(banco, widget.vistoria.id, quantas: 1);
              if (mounted) await _carregar(_item?.id ?? id);
            }),
      ));
  }

  /// Ao sair do item, o texto não termina em ";" ou "," solto ("rejunte novo;" → "rejunte novo.").
  void _limparFimDoTexto() {
    final t = _descricao.text;
    final limpo = textoSemPontuacaoSolta(t);
    if (limpo != t) _trocarTexto(limpo);
  }

  /// Ao sair do item, a IA corrige a escrita por trás (sem o vistoriador tocar
  /// em nada). Só texto escrito/ditado à mão; a frase automática já sai no padrão.
  void _corrigirAoSair() {
    final item = _item;
    if (item != null && !_ouvindo && IaRemota.configurada && Sessao.logado) {
      _classificarAoSair(item);
      if (_auto && !_saida && _fotos.any((f) => !f.ehVideo)) _estadoPelaFotoAoSair(item);
    }
    // Ditado pela metade não vai para a correção (ela roda quando o ditado termina e o item é salvo).
    if (item == null || _auto || _ouvindo) return;
    final texto = item.descricao.trim();
    // Garantia (fiança, Loft, Credaluga…): avisa na hora, sem travar.
    if (widget.vistoria.tipo == TipoVistoria.entrada) {
      final p = palavraProibidaNaGarantia(texto, widget.vistoria.garantia);
      if (p != null && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
          content: Text('${item.nome}: garantia ${nomeDaGarantia(widget.vistoria.garantia)} pede tudo novo, e o texto diz "$p". '
              'Se for dano real, mantenha e fotografe; se não, troque.'),
          duration: const Duration(seconds: 6),
        ));
      }
    }
    if (texto.length < 12 || _jaCorrigidos[item.id] == texto) return;
    // Sem a Nova (sem login ou não configurada): corretor do celular com as correções aprendidas.
    if (!IaRemota.configurada || !Sessao.logado) {
      _jaCorrigidos[item.id] = texto;
      _filaGravacao.then((_) => corrigirNoCelularEmSegundoPlano(widget.servicos, item, aoCorrigir: _aplicarCorrecao));
      return;
    }
    _jaCorrigidos[item.id] = texto;
    // Depois da gravação do item (fila), para a correção ler o texto já salvo.
    IaRemota.agendaAtual = widget.vistoria.agendaId ?? '';
    IaRemota.garantiaAtual = widget.vistoria.garantia;
    final comFotos = !_saida && _fotos.any((f) => !f.ehVideo);
    _filaGravacao.then((_) => comFotos
        ? conferirItemComFotos(widget.servicos, item,
                ambiente: widget.ambiente.titulo, tipoVistoria: widget.vistoria.tipo.name, aoCorrigir: _aplicarCorrecao)
            .then((_) {}, onError: (Object e) {
              // Sem internet: corretor do celular com as correções aprendidas (a Nova confere depois).
              if (e is ErroIa || e is IOException || e is TimeoutException) {
                corrigirNoCelularEmSegundoPlano(widget.servicos, item, aoCorrigir: _aplicarCorrecao);
              }
            })
        : corrigirEmSegundoPlano(widget.servicos, item,
            ambiente: widget.ambiente.titulo,
            tipoVistoria: widget.vistoria.tipo.name,
            aoCorrigir: _aplicarCorrecao));
  }

  /// Campos de estado da ficha (estado, estado do material, pintura) visíveis e ainda sem resposta.
  List<Campo> _camposEstadoVazios(Item item, Map<String, Object?> respostas) {
    final ficha = widget.servicos.fichas.fichaPara(item.nome);
    return [
      for (final c in ficha.campos)
        if (c.tipo == TipoCampo.escolha &&
            (c.id == 'pintura' || c.id.startsWith('estado')) &&
            ficha.visivel(c, respostas) &&
            '${respostas[c.id] ?? ''}'.trim().isEmpty)
          c,
    ];
  }

  /// Estado pela foto (03/12/2026): ao sair de um item com foto e com estado em branco, a Nova olha as fotos e
  /// sugere o estado (só entre as opções da ficha). Fica guardado e aparece ao voltar no item: "Usar" ou "Ignorar".
  /// Nada é marcado sozinho.
  void _estadoPelaFotoAoSair(Item item) {
    final campos = _camposEstadoVazios(item, _respostas);
    if (campos.isEmpty || _jaPediuEstado.contains(item.id)) return;
    _jaPediuEstado.add(item.id);
    () async {
      try {
        final fotos = (await widget.servicos.banco.fotosDoItem(item.id)).where((f) => !f.ehVideo).take(3).toList();
        if (fotos.isEmpty) return;
        final r = await IaRemota.lerFoto(
          modo: 'estado',
          item: item.nome,
          ambiente: widget.ambiente.titulo,
          fotos: [for (final f in fotos) f.caminho],
          campos: [
            for (final c in campos) {'id': c.id, 'rotulo': c.rotulo, 'opcoes': [for (final o in c.opcoes) o.valor]},
          ],
        );
        final lista = [
          for (final x in (r['respostas'] as List? ?? const []).whereType<Map>())
            if ('${x['confianca']}' != 'baixa') {'campo': '${x['campo']}', 'valor': '${x['valor']}', 'confianca': '${x['confianca']}'},
        ];
        if (lista.isNotEmpty) _prefs.gravarTexto('nova.estado.${item.id}', jsonEncode(lista));
      } catch (_) {
        // Sem internet ou sem a Nova: nada a sugerir.
      }
    }();
  }

  static final _jaPediuEstado = <String>{};

  /// Sugestões de estado guardadas para o item que ainda valem (campo ainda vazio e não ignorado).
  List<({Campo campo, String valor, bool provavel})> _sugestoesEstado(Item item) {
    final bruto = _prefs.lerTexto('nova.estado.${item.id}');
    if (bruto == null || bruto.isEmpty) return const [];
    final vazios = {for (final c in _camposEstadoVazios(item, _respostas)) c.id: c};
    try {
      return [
        for (final x in (jsonDecode(bruto) as List).whereType<Map>())
          if (vazios[x['campo']] case final c? when _prefs.lerTexto('nova.estado.ignorar.${item.id}.${c.id}') != '1')
            (campo: c, valor: '${x['valor']}', provavel: '${x['confianca']}' != 'alta'),
      ];
    } catch (_) {
      return const [];
    }
  }

  List<Widget> _faixasEstadoNova(Item item) => [
        for (final sg in _sugestoesEstado(item))
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 12, 4),
            child: Row(children: [
              Icon(Icons.auto_awesome_rounded, size: 16, color: CoresRenova.aviso),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${sg.campo.rotulo} pela foto: ${sg.provavel ? 'provavelmente ' : ''}${sg.valor}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: () => _mudar(() => _respostas = {..._respostas, sg.campo.id: sg.valor}),
                child: const Text('Usar'),
              ),
              TextButton(
                onPressed: () {
                  _prefs.gravarTexto('nova.estado.ignorar.${item.id}.${sg.campo.id}', '1');
                  setState(() {});
                },
                child: const Text('Ignorar'),
              ),
            ]),
          ),
      ];

  /// Saída: a NOVA classifica sozinha o apontamento (estrutura do locador, desgaste, dano…) ao sair do item,
  /// pelos textos da entrada e da saída — sem o vistoriador apertar nada (Tiago, 26/11/2026). Não mexe na
  /// escolha do vistoriador; vale mais que a sugestão da regra do texto. Sem internet: fica a regra.
  void _classificarAoSair(Item item) {
    if (!_saida || _revistoria) return;
    if (item.situacao != 'alterado' && item.situacao != 'novo') return;
    final origem = origemClassificacao(item.id);
    if (origem == 'manual' || (origem.isEmpty && item.classificacao.isNotEmpty)) return;
    final texto = item.descricao.trim();
    if (texto.length < 8 || _jaClassificados[item.id] == texto) return;
    _jaClassificados[item.id] = texto;
    _filaGravacao.then((_) => classificarSaidaEmSegundoPlano(widget.servicos, item,
        ambiente: widget.ambiente.titulo, aoClassificar: _aplicarClassificacaoNova));
  }

  static final _jaClassificados = <String, String>{};

  void _aplicarClassificacaoNova(Item original, String classificacao, String reparo) {
    if (!mounted) return;
    final naMemoria = _itensDoAmbiente.where((i) => i.id == original.id).firstOrNull;
    if (naMemoria == null) return;
    setState(() {
      _guardarNaMemoria(naMemoria.copyWith(classificacao: classificacao, reparo: reparo));
      if (_item?.id == original.id && !_classificacaoEscolhida) {
        _classificacao = classificacao;
        _reparo = reparo;
        _estruturaSugerida = false;
        _reparoSugerido = '';
      }
    });
  }

  /// A correção por trás terminou: a memória passa a ter o texto corrigido
  /// (senão, ao voltar ao item, o texto antigo voltaria a ser gravado). Se o
  /// item está na tela e o texto não mudou, ele aparece corrigido.
  void _aplicarCorrecao(Item original, String corrigido) {
    if (!mounted) return;
    final antes = original.descricao.trim();
    final naMemoria = _itensDoAmbiente.where((i) => i.id == original.id).firstOrNull;
    if (naMemoria == null || naMemoria.descricao.trim() != antes) return;
    final naTela = _item?.id == original.id;
    if (naTela && _descricao.text.trim() != antes) return;
    setState(() {
      _guardarNaMemoria(naMemoria.copyWith(descricao: corrigido));
      if (naTela) _trocarTexto(corrigido);
    });
  }

  /// Texto de cada item que já passou pela correção automática (não repete).
  static final _jaCorrigidos = <String, String>{};

  /// Texto de antes da correção automática da Nova, enquanto a descrição ainda
  /// é a corrigida (mexeu no texto ou desfez: some).
  String? get _textoAntesDaNova {
    final id = _item?.id;
    if (id == null) return null;
    final antes = _prefs.lerTexto('nova.antes.$id') ?? '';
    final depois = _prefs.lerTexto('nova.depois.$id') ?? '';
    return antes.isNotEmpty && depois.isNotEmpty && depois == _descricao.text.trim() ? antes : null;
  }

  /// Texto que a Nova escreveu pelas fotos (lote) e ainda está como ela escreveu: o vistoriador confere.
  bool _escritoPelaNova(Item item) {
    final t = textoEscritoPelaNova(item.id);
    return t.isNotEmpty && t == _descricao.text.trim();
  }

  Widget _faixaEscritoPelaNova(Item item) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
        decoration: BoxDecoration(
          color: CoresRenova.azul.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          Icon(Icons.auto_awesome_rounded, size: 16, color: CoresRenova.azul),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('Escrito pela Nova pelas fotos. Confira.', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () {
              marcarConferidoPelaPessoa(item.id);
              _trocarTexto('');
              _auto = false;
              _salvarEmInstantes();
              setState(() {});
            },
            child: const Text('Apagar'),
          ),
          FilledButton.tonal(
            onPressed: () {
              marcarConferidoPelaPessoa(item.id);
              setState(() {});
            },
            child: const Text('Conferi'),
          ),
        ]),
      );

  Widget _faixaCorrigidoPelaNova(Item item, String antes) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 4),
        child: Row(children: [
          const Icon(Icons.auto_awesome_rounded, size: 16, color: CoresRenova.laranja),
          const SizedBox(width: 6),
          Expanded(
              child: Text(
                  _prefs.lerTexto('nova.origem.${item.id}') == 'celular'
                      ? 'Escrita corrigida no celular (sem internet).'
                      : 'A Nova corrigiu a escrita.',
                  style: const TextStyle(fontSize: 12.5))),
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Texto antes da correção'),
                content: SelectableText(antes),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))],
              ),
            ),
            child: const Text('Ver antes'),
          ),
          TextButton(
            onPressed: () {
              _jaCorrigidos[item.id] = antes;
              _prefs.gravarTexto('nova.depois.${item.id}', '');
              _auto = false;
              _trocarTexto(antes);
              _salvarEmInstantes();
              setState(() {});
            },
            child: const Text('Desfazer'),
          ),
        ]),
      );

  /// Dúvidas que mudam o sentido ("nova acende" × "não acende"): um toque troca, outro mantém.
  List<Troca> _duvidas(Item item) {
    final texto = _descricao.text;
    final salvas = duvidasDeTexto(_prefs.lerTexto('nova.duvidas.${item.id}'));
    return [
      for (final d in {...salvas, ...duvidasDeDitado(texto)})
        if (texto.contains(d.de) && _prefs.lerTexto('nova.manter.${item.id}.${d.de}') != '1') d,
    ];
  }

  List<Widget> _faixasDuvida(Item item) => [
        for (final d in _duvidas(item))
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 12, 4),
            child: Row(children: [
              Icon(Icons.help_outline_rounded, size: 16, color: CoresRenova.aviso),
              const SizedBox(width: 6),
              Expanded(
                child: Text('“${d.de}” ou “${d.para}”?',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: () {
                  _auto = false;
                  _trocarTexto(aplicarSoEscrita(_descricao.text, [(de: d.de, para: d.para, fato: false)]));
                  _salvarEmInstantes();
                  setState(() {});
                },
                child: Text(d.para.split(' ').first),
              ),
              TextButton(
                onPressed: () {
                  _prefs.gravarTexto('nova.manter.${item.id}.${d.de}', '1');
                  setState(() {});
                },
                child: const Text('Manter'),
              ),
            ]),
          ),
      ];

  /// Tela já fechada (a resposta chegou depois): não há onde avisar.
  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------- Voz ----------

  Future<void> _alternarDitado() async {
    _destinoDitado();
    if (!_ouvindo) _auto = false;
    await DitadoApp.instancia.tocar();
  }

  /// Trocou de item, de ambiente ou saiu: o que já foi falado fica neste item; o microfone continua (só para
  /// com 5 s de silêncio) e o próximo item passa a receber o ditado.
  Future<void> _pararDitado() async {
    DitadoApp.instancia.liberar(_item?.id);
    if (mounted) setState(() {});
  }

  /// Saída e revistoria usam a tela de comparação (antes × agora).
  bool get _saida => ((widget.vistoria.tipo == TipoVistoria.saida && !_livre) || _revistoria) && _registro == null;

  /// Saída livre (entrada de terceiros): sem comparação nem marcação; age como entrada.
  bool _livre = false;

  /// Item só de registro (Observação do imóvel ou Termo): sem comparação, sem reparo e sem cobrança.
  TipoRegistro? get _registro => registroDoItem(widget.ambiente.nome, _item?.nome ?? '', _item?.situacao);

  /// Revistoria: confere se cada reparo pedido na saída foi feito (Aprovado / Reprovado).
  bool get _revistoria => widget.vistoria.tipo == TipoVistoria.revistoria;

  void _deslizar(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v < -350) {
      if (_indice + 1 < _itens.length) {
        _irPara(_indice + 1);
      } else {
        unawaited(_outroAmbiente(1));
      }
    }
    if (v > 350) {
      if (_indice > 0) {
        _irPara(_indice - 1);
      } else {
        unawaited(_outroAmbiente(-1));
      }
    }
  }

  bool _trocandoAmbiente = false;

  Future<void> _avisarFaltaFotosDoAmbiente(List<String> faltas) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.photo_camera_rounded, color: CoresRenova.aviso, size: 40),
          title: const Text('Faltam fotos neste ambiente'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Antes de ir ao próximo ambiente, complete as fotos: '
                  'teto, portas, janelas e piso com 4 fotos cada; os outros itens com pelo menos 1.'),
              const SizedBox(height: 10),
              for (final f in faltas) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $f')),
            ]),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
        ),
      );

  /// Deslizar no último item vai para o primeiro item do próximo ambiente; no primeiro item, volta para o último
  /// item do ambiente anterior (Tiago 06/11/2026). No ajuste, pula os ambientes sem item a refazer.
  Future<void> _outroAmbiente(int passo) async {
    if (_trocandoAmbiente) return;
    _trocandoAmbiente = true;
    try {
      final banco = widget.servicos.banco;
      final ambientes = await banco.ambientes(widget.vistoria.id);
      var k = ambientes.indexWhere((a) => a.id == widget.ambiente.id);
      if (k < 0) return;
      // Entrada: não segue para o próximo ambiente sem as fotos mínimas deste (Tiago, 30/11/2026).
      if (passo > 0 && widget.vistoria.tipo == TipoVistoria.entrada && widget.ajustes == null) {
        final faltas = <String>[];
        for (final i in _itens) {
          final tem = (await banco.fotosDoItem(i.id)).length, minimo = fotosMinimasDoItem(i.nome);
          if (tem < minimo) faltas.add('${i.nome}: $tem de $minimo ${minimo == 1 ? 'foto' : 'fotos'}');
        }
        if (faltas.isNotEmpty) {
          if (mounted) await _avisarFaltaFotosDoAmbiente(faltas);
          return;
        }
      }
      Ambiente? destino;
      Item? alvo;
      while (destino == null) {
        k += passo;
        if (k < 0 || k >= ambientes.length) {
          if (mounted) _avisar(passo > 0 ? 'Este é o último ambiente.' : 'Este é o primeiro ambiente.');
          return;
        }
        final itens = await banco.itens(ambientes[k].id);
        final ajustes = widget.ajustes;
        final validos = ajustes == null ? itens : itens.where((i) => ajustes.containsKey(i.id)).toList();
        if (validos.isEmpty) continue;
        destino = ambientes[k];
        alvo = passo > 0 ? validos.first : validos.last;
      }
      // O item atual é gravado antes de trocar de tela (mesmo caminho de quando sai pelo voltar).
      _pararDitado();
      _limparFimDoTexto();
      _salvar();
      _corrigirAoSair();
      await _filaGravacao;
      if (!mounted) return;
      final mensagens = ScaffoldMessenger.of(context);
      final amb = destino, primeiro = alvo!;
      final numero = k + 1, total = ambientes.length, nome = amb.titulo;
      final de = Offset(passo > 0 ? 1 : -1, 0);
      unawaited(Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => AmbienteItemPage(
            servicos: widget.servicos, vistoria: widget.vistoria, ambiente: amb, itemIdInicial: primeiro.id, ajustes: widget.ajustes),
        transitionsBuilder: (_, animacao, _, filho) => SlideTransition(
            position: Tween(begin: de, end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animacao), child: filho),
      )));
      mensagens.showSnackBar(SnackBar(content: Text('$nome · ambiente $numero de $total'), duration: const Duration(milliseconds: 1600)));
    } finally {
      _trocandoAmbiente = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final cor = CoresRenova.secao(widget.ambiente.ordem);
    final teclado = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) return;
        _pararDitado();
        _limparFimDoTexto();
        _salvar();
        _corrigirAoSair();
      },
      child: Scaffold(
        extendBody: true,
        body: item == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                bottom: teclado,
                child: GestureDetector(
                  onHorizontalDragEnd: teclado ? null : _deslizar,
                  child: Column(children: [
                    _cabecalho(item, cor),
                    // A tela inteira rola, como no iPhone: com o PDF em meia tela, letra grande ou celular pequeno, nada
                    // fica espremido nem sai da tela. O texto sendo escrito se mantém à vista sozinho.
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (widget.ajustes?[item.id] case final motivo?) _faixaAjuste(motivo),
                          // Saída: a entrada sempre à vista, logo acima do cartão da saída.
                          if (_saida) ...[_faixaEntrada(item), const SizedBox(height: 8)],
                          _saida ? _cartaoSaida(item) : _cartaoFrase(item),
                          const SizedBox(height: 8),
                          if (_registro == TipoRegistro.termo &&
                              item.descricao.trim().isEmpty &&
                              _descricao.text.trim().isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Wrap(spacing: 8, runSpacing: 6, children: [
                                for (final (rotulo, frase) in frasesDoTermo(DateTime.now()))
                                  ActionChip(
                                    label: Text(rotulo),
                                    onPressed: () {
                                      _trocarTexto(frase);
                                      _salvarEmInstantes();
                                      setState(() {});
                                    },
                                  ),
                              ]),
                            ),
                          if (_textoAntesDaNova case final antes?) _faixaCorrigidoPelaNova(item, antes),
                          if (_escritoPelaNova(item)) _faixaEscritoPelaNova(item),
                          ..._faixasDuvida(item),
                          if (!_saida && _registro == null) ..._faixasEstadoNova(item),
                          // Com o teclado aberto a tela foca só na descrição.
                          if (!teclado) ...[
                            if (_cartaoPintura() case final p?) ...[p, const SizedBox(height: 10)],
                            if (_saida && item.alterado && !_ambienteSemReparo) ...[
                              _blocoReparoSaida(item),
                              const SizedBox(height: 10),
                            ],
                            _cartaoFotos(item),
                            _resumoAmbiente(item, cor),
                          ],
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
        bottomNavigationBar: item == null || teclado
            ? null
            : BotaoBaixo(_fotos.isEmpty ? 'Fotografar' : 'Fotografar (${_fotos.length})', () => _abrirFotos(camera: true),
                icone: Icons.photo_camera_rounded),
      ),
    );
  }
}

/// Reparos do padrão Renova para a saída (motivo + reparo no imperativo).
const reparosSaida = [
  'Fazer pintura',
  'Fazer reparo',
  'Fazer faxina',
  'Fazer substituição',
  'Trocar a lâmpada',
  'Trocar torneira',
  'Fazer ajuste',
  'Retornar conforme a entrada',
];

/// Correção automática em segundo plano (independe da tela, que pode já ter
/// fechado): só aplica correções de escrita e só se o texto não mudou desde então.
/// [aoCorrigir] avisa a tela (se ainda aberta) do texto corrigido.
Future<void> corrigirEmSegundoPlano(Servicos servicos, Item item,
    {required String ambiente,
    required String tipoVistoria,
    void Function(Item original, String corrigido)? aoCorrigir}) async {
  try {
    final r = await IaRemota.corrigir(
        texto: item.descricao, item: item.nome, ambiente: ambiente, tipoVistoria: tipoVistoria);
    await aplicarEscritaDaNova(servicos, item, r, aoCorrigir: aoCorrigir);
  } catch (_) {
    // Sem internet ou sem login: corretor do celular com as correções aprendidas.
    await corrigirNoCelularEmSegundoPlano(servicos, item, aoCorrigir: aoCorrigir);
  }
}

/// Sem internet (04/12/2026): o corretor do celular, com as correções aprendidas da equipe,
/// corrige a escrita ao sair do item. Nunca troca negação; o vistoriador pode desfazer.
Future<void> corrigirNoCelularEmSegundoPlano(Servicos servicos, Item item,
    {void Function(Item original, String corrigido)? aoCorrigir}) async {
  try {
    final antes = item.descricao.trim();
    if (antes.length < 12) return;
    final corrigido = const Redator().corrigirSemInternet(antes).texto.trim();
    // Garantia que pede tudo novo: o corretor nunca põe velho/usado/danificado onde não havia.
    final g = IaRemota.garantiaAtual;
    if (palavraProibidaNaGarantia(corrigido, g) != null && palavraProibidaNaGarantia(antes, g) == null) return;
    if (corrigido.isEmpty || corrigido == antes || negacoes(corrigido) < negacoes(antes) - _negacoesTiradasPelasRegras(antes)) return;
    final atual = (await servicos.banco.itens(item.ambienteId)).where((i) => i.id == item.id).firstOrNull;
    if (atual == null || atual.descricao.trim() != antes) return;
    await servicos.banco.salvarItem(atual.copyWith(descricao: corrigido));
    Preferencias.instancia
      ..gravarTexto('nova.antes.${item.id}', antes)
      ..gravarTexto('nova.depois.${item.id}', corrigido)
      ..gravarTexto('nova.origem.${item.id}', 'celular');
    aoCorrigir?.call(item, corrigido);
  } catch (_) {
    // Falha ao gravar: fica como o vistoriador escreveu.
  }
}

/// "sem dificuldade" → "bem" tira um "sem" de propósito (troca de escrita aprovada); fora isso, nenhuma negação some.
int _negacoesTiradasPelasRegras(String texto) =>
    RegExp(r'\bsem dificuldades?\b', caseSensitive: false, unicode: true).allMatches(texto).length;

/// Entrada e constatação (A1+A3, 03/12/2026): ao sair do item, a Nova confere o texto com até 3 fotos.
/// Divergência de forma, tipo, material, cor e contagem volta como aviso no item; o que muda fato vira dúvida
/// de um toque. Nada trava. Mesmo texto e mesmas fotos (hash) não são pagos de novo: a revisão ao concluir
/// reaproveita o resultado guardado.
Future<({List<String> avisos, List<(String, String)> propostas})> conferirItemComFotos(Servicos servicos, Item item,
    {required String ambiente,
    required String tipoVistoria,
    void Function(Item original, String corrigido)? aoCorrigir}) async {
  final banco = servicos.banco;
  final fotos = (await banco.fotosDoItem(item.id)).where((f) => !f.ehVideo).take(IaRemota.maxFotosCorrigir).toList();
  final hash = hashRevisaoItem(
    textoEntrada: '',
    textoSaida: item.descricao,
    situacao: 'entrada',
    fotosSaida: [for (final f in fotos) f.id],
    fotosEntrada: const [],
  );
  final anterior = await banco.copiloto(item.id);
  final guardado = anterior?['revisao_entrada'];
  if (guardado is Map && guardado['hash'] == hash) {
    return (
      avisos: (guardado['avisos'] as List? ?? const []).whereType<String>().toList(),
      propostas: <(String, String)>[
        for (final p in (guardado['propostas'] as List? ?? const []).whereType<Map>())
          ('${p['de'] ?? ''}', '${p['para'] ?? ''}'),
      ],
    );
  }
  final r = await IaRemota.corrigir(
    texto: item.descricao,
    item: item.nome,
    ambiente: ambiente,
    tipoVistoria: tipoVistoria,
    fotos: [for (final f in fotos) f.caminho],
  );
  final avisos = r.avisos;
  final propostas = <(String, String)>[for (final f in r.propostasDeFato) (f.de, f.para)];
  // A escrita já entra no texto (com "Desfazer" ao abrir o item); o que muda fato segue como pergunta.
  final corrigido = await aplicarEscritaDaNova(servicos, item, r, aoCorrigir: aoCorrigir);
  final hashGravar = corrigido == null
      ? hash
      : hashRevisaoItem(
          textoEntrada: '',
          textoSaida: corrigido,
          situacao: 'entrada',
          fotosSaida: [for (final f in fotos) f.id],
          fotosEntrada: const [],
        );
  await banco.salvarCopiloto(item.id, {
    ...?anterior,
    'versao': anterior?['versao'] ?? 2,
    'revisao_entrada': {
      'em': DateTime.now().toUtc().toIso8601String(),
      'hash': hashGravar,
      'texto': corrigido ?? item.descricao.trim(),
      'fotos_ia': [for (final f in fotos) f.id],
      'avisos': avisos,
      'propostas': [for (final (de, para) in propostas) {'de': de, 'para': para}],
    },
  });
  return (avisos: avisos, propostas: propostas);
}

/// Avisos da conferência foto × texto guardados para o item, se o texto ainda é o mesmo que a Nova conferiu.
Future<List<String>> avisosGuardadosDoItem(Servicos servicos, Item item) async {
  final g = (await servicos.banco.copiloto(item.id))?['revisao_entrada'];
  if (g is! Map || '${g['texto'] ?? ''}' != item.descricao.trim()) return const [];
  return (g['avisos'] as List? ?? const []).whereType<String>().toList();
}

/// Quem deu a classificação do item da saída: 'manual' (vistoriador), 'nova', 'regra' (texto) ou ''.
String origemClassificacao(String itemId) => Preferencias.instancia.lerTexto('class.origem.$itemId') ?? '';
void marcarOrigemClassificacao(String itemId, String origem) =>
    Preferencias.instancia.gravarTexto('class.origem.$itemId', origem);

/// Classificação que a NOVA dá às pendências da comparação: estrutura ganha (o locador precisa saber); só
/// desgaste = desgaste; senão a da pendência mais certa. Certeza baixa não conta. Nulo = nada claro.
String? classificacaoDasPendencias(List<PendenciaIa> ps) {
  final peso = {'alta': 2, 'media': 1};
  final validas = [for (final p in ps) if ((peso[p.certeza] ?? 0) > 0 && classificacoesIa.contains(p.classificacao)) p]
    ..sort((a, b) => (peso[b.certeza] ?? 0).compareTo(peso[a.certeza] ?? 0));
  if (validas.isEmpty) return null;
  if (validas.any((p) => p.classificacao == 'manutencao')) return 'manutencao';
  if (validas.every((p) => p.classificacao == 'desgaste')) return 'desgaste';
  return validas.firstWhere((p) => p.classificacao != 'desgaste').classificacao;
}

/// Saída: pede à NOVA (comparação só pelos textos, modelo econômico) a classificação do apontamento e grava
/// no item, se o vistoriador não tiver escolhido nesse meio-tempo. Sem internet: nada muda.
Future<void> classificarSaidaEmSegundoPlano(Servicos servicos, Item item,
    {required String ambiente, void Function(Item original, String classificacao, String reparo)? aoClassificar}) async {
  try {
    final r = await IaRemota.comparar(
      ambiente: ambiente,
      item: item.nome,
      textoEntrada: item.entradaTexto,
      textoSaida: item.descricao,
      situacao: item.situacao,
    );
    final c = classificacaoDasPendencias(r.pendencias);
    if (c == null) return;
    final atual = (await servicos.banco.itens(item.ambienteId)).where((i) => i.id == item.id).firstOrNull;
    if (atual == null || atual.descricao.trim() != item.descricao.trim()) return;
    final origem = origemClassificacao(item.id);
    if (origem == 'manual' || (origem.isEmpty && atual.classificacao.isNotEmpty)) return;
    if (atual.classificacao == c && origem == 'nova') return;
    var reparo = atual.reparo;
    final reparoIa = r.pendencias.where((p) => p.classificacao == c && p.reparo.trim().isNotEmpty).firstOrNull?.reparo.trim() ?? '';
    final eraLocador = reparosLocador.any((x) => x.texto == reparo) || reparo.toLowerCase().startsWith('a cargo do locador');
    if (c == 'manutencao') {
      if (reparo.isEmpty || !eraLocador) {
        reparo = reparoLocadorPara(item.descricao) ?? (reparoIa.isNotEmpty ? reparoACargoDoLocador(reparoIa) : 'A cargo do locador: avaliar e reparar');
      }
    } else if (eraLocador || reparo.isEmpty) {
      reparo = c == 'desgaste' ? '' : reparoIa;
    }
    await servicos.banco.salvarItem(atual.copyWith(classificacao: c, reparo: reparo));
    marcarOrigemClassificacao(item.id, 'nova');
    aoClassificar?.call(item, c, reparo);
  } catch (_) {
    // Sem internet ou sem login: fica a classificação da regra do texto.
  }
}

/// Aplica no item só a ESCRITA de uma resposta da Nova ao "corrigir" (o que muda
/// fato vira dúvida para o vistoriador). Devolve o texto gravado, ou nulo se nada
/// mudou. Usada ao sair do item e na revisão antes de concluir (12/11/2026), que
/// antes só listava pendências. Guarda o texto de antes para o "Desfazer".
Future<String?> aplicarEscritaDaNova(Servicos servicos, Item item, RespostaIa r,
    {void Function(Item original, String corrigido)? aoCorrigir}) async {
  try {
    // Ortografia entra sempre; o que muda o fato vira dúvida para o vistoriador (Tiago, 02/11/2026).
    final fatos = [
      for (final a in r.alteracoes)
        if (a.ehFato && a.de.trim().isNotEmpty) (de: a.de, para: a.para, fato: true),
    ];
    final daIa = (fatos.isEmpty
            ? r.texto
            : aplicarSoEscrita(item.descricao, [for (final a in r.alteracoes) (de: a.de, para: a.para, fato: a.ehFato)]))
        .trim();
    final duvidas = [...fatos, ...duvidasDeDitado(daIa)];
    Preferencias.instancia.gravarTexto('nova.duvidas.${item.id}', duvidasParaTexto(duvidas));
    final redigido = r.padraoProprio ? daIa : const Redator().corrigir(daIa).texto.trim();
    // O corretor do celular nunca pode mexer numa negação da resposta da IA.
    final corrigido = negacoes(redigido) == negacoes(daIa) ? redigido : daIa;
    if (corrigido.isEmpty || corrigido == item.descricao.trim()) {
      if (duvidas.isNotEmpty) aoCorrigir?.call(item, item.descricao.trim());
      return null;
    }
    final atual = (await servicos.banco.itens(item.ambienteId)).where((i) => i.id == item.id).firstOrNull;
    if (atual == null || atual.descricao.trim() != item.descricao.trim()) return null;
    await servicos.banco.salvarItem(atual.copyWith(descricao: corrigido));
    // Guarda o texto de antes: ao abrir o item, o vistoriador vê que a Nova
    // corrigiu e pode desfazer (nada é trocado sem ele poder ver).
    Preferencias.instancia
      ..gravarTexto('nova.antes.${item.id}', item.descricao.trim())
      ..gravarTexto('nova.depois.${item.id}', corrigido)
      ..gravarTexto('nova.origem.${item.id}', '');
    aoCorrigir?.call(item, corrigido);
    return corrigido;
  } catch (_) {
    // Falha ao gravar: fica como o vistoriador escreveu.
    return null;
  }
}

/// Quantas negações o texto tem ("não", "sem", "nenhum"…): o corretor não pode mudar isso.
int negacoes(String texto) =>
    RegExp(r'\b(não|nao|sem|nenhum|nenhuma|nunca)\b', caseSensitive: false).allMatches(texto).length;
