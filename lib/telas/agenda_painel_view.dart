import 'dart:async';

import 'package:flutter/material.dart';

import '../dados/aceite_agenda.dart';
import '../dados/agenda_remota.dart';
import '../dados/equipe_vistoria.dart';
import '../dados/mapa.dart';
import '../dados/novidades_agenda.dart';
import '../dados/painel_remoto.dart';
import '../dados/pdf_entrada.dart';
import '../dados/sessao.dart';
import '../dados/sincronizacao.dart';
import '../dados/sobreposicao_agenda.dart';
import '../dados/versao_minima.dart';
import '../dados/visita_frustrada.dart';
import '../dominio/revisao.dart';
import '../dominio/catalogo.dart' show semAcento;
import '../dominio/coerencia.dart';
import '../dominio/modelos.dart';
import '../main.dart';
import '../tema.dart';
import 'aceite_widgets.dart';
import 'cartao_vistoria.dart';
import 'equipe_ambientes.dart';
import 'frustrada_sheet.dart';
import 'inicio_widgets.dart';
import 'login_page.dart';
import 'ui.dart';
import 'visor_pdf.dart';

/// Agenda vinda do painel (portal_agenda): tipo, imobiliária, endereço,
/// horário, observações e aviso de tamanho/móveis. "Iniciar" cria a vistoria no
/// celular já preenchida (ou abre a que já existe).
class AgendaPainelView extends StatefulWidget {
  final Servicos servicos;
  final Future<void> Function(String vistoriaId) aoAbrir;

  /// O que vem das vistorias do celular (ajustes, em andamento…), acima da agenda. Recebe os agendamentos que a lista mostra.
  final List<Widget> Function(Set<String> naAgenda)? cabeca;

  /// Agendamentos com a vistoria em andamento (já estão no cartão grande).
  final Set<String> emAndamento;

  /// Agendamentos já finalizados neste celular (saem da lista na hora, sem esperar a próxima leitura da agenda).
  final Set<String> finalizadas;

  /// Quantas vistorias minhas há hoje (título do Início).
  final ValueChanged<int>? aoContarHoje;

  /// Puxou a lista: o Início também se atualiza.
  final VoidCallback? aoAtualizar;
  final String busca;

  const AgendaPainelView(
      {super.key,
      required this.servicos,
      required this.aoAbrir,
      this.cabeca,
      this.emAndamento = const {},
      this.finalizadas = const {},
      this.aoContarHoje,
      this.aoAtualizar,
      this.busca = ''});

  @override
  State<AgendaPainelView> createState() => _AgendaPainelViewState();
}

class _AgendaPainelViewState extends State<AgendaPainelView> {
  List<AgendaItem> _itens = const [];
  bool _carregando = false;
  String? _aviso;
  bool _precisaLogin = !Sessao.logado;

  /// Agendamentos que o sistema acabou de mandar (selo "Novo").
  Set<String> _novos = const {};

  /// Aceite/recusa: respostas ainda não refletidas pelo servidor (fila offline + desta sessão)
  /// e os agendamentos cuja resposta está sendo enviada agora.
  List<RespostaAceite> _respostas = const [];
  final Set<String> _respondendo = {};

  /// Gestor vendo a agenda geral (Tiago, 03/11/2026): todas as vistorias do período; as dos
  /// outros vistoriadores são só para consulta.
  bool _geral = false;
  List<AgendaItem> _itensGerais = const [];

  Future<void> _trocarGeral(bool v) async {
    setState(() => _geral = v);
    if (!v) return;
    setState(() => _carregando = true);
    try {
      final l = await AgendaRemota.buscarGeral();
      if (mounted) setState(() => _itensGerais = l);
    } on ErroAgenda catch (e) {
      if (mounted) setState(() => _aviso = e.mensagem);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  void initState() {
    super.initState();
    NovidadesAgenda.versao.addListener(_lerNovos);
    AceiteAgenda.versao.addListener(_lerRespostas);
    VisitaFrustradaApp.versao.addListener(_redesenhar);
    avisosSobreposicao.addListener(_redesenhar);
    VisitaFrustradaApp.carregarMarcas();
    _lerFeitas();
    _carregar();
  }

  @override
  void dispose() {
    NovidadesAgenda.versao.removeListener(_lerNovos);
    AceiteAgenda.versao.removeListener(_lerRespostas);
    VisitaFrustradaApp.versao.removeListener(_redesenhar);
    avisosSobreposicao.removeListener(_redesenhar);
    super.dispose();
  }

  /// Agendas já concluídas neste celular ("1 feita" ao lado do dia).
  Set<String> _feitas = const {};

  Future<void> _lerFeitas() async {
    final l = await widget.servicos.banco.vistorias();
    if (mounted) setState(() => _feitas = {for (final v in l) if (concluidaNoApp(v)) ?v.agendaId});
  }

  Future<void> _lerRespostas() async {
    final r = await AceiteAgenda.respostasPendentes();
    if (mounted) setState(() => _respostas = r);
  }

  /// Itens como o vistoriador deve ver agora (com as respostas que o servidor ainda não refletiu).
  List<AgendaItem> get _visiveis => aplicarRespostas(_itens, _respostas);

  /// Tela já fechada (a resposta chegou depois): não há onde avisar.
  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _responder(AgendaItem a, {required bool aceitar, String? motivo}) async {
    setState(() => _respondendo.add(a.id));
    try {
      final agora = await AceiteAgenda.responder(RespostaAceite(agendaId: a.id, aceitar: aceitar, motivo: motivo, em: DateTime.now()));
      if (!mounted) return;
      if (aceitar) {
        _avisar(agora ? 'Vistoria aceita: já está na sua agenda.' : 'Sem internet: a vistoria foi aceita aqui e o painel será avisado quando conectar.');
      } else {
        _avisar(agora
            ? 'Vistoria recusada. A equipe vai escolher outro vistoriador.'
            : 'Sem internet: a recusa será enviada ao painel quando conectar.');
      }
      if (agora) unawaited(_carregar());
    } on ErroPainel catch (e) {
      if (mounted) _avisar(e.mensagem);
      unawaited(_carregar());
    } finally {
      if (mounted) setState(() => _respondendo.remove(a.id));
    }
  }

  Future<void> _frustrada(AgendaItem a) async {
    final msg = await registrarVisitaFrustrada(context, a);
    if (msg != null && mounted) _avisar(msg);
  }

  Future<void> _cancelar(AgendaItem a) async {
    final msg = await cancelarVistoriaPeloApp(context, a.id, endereco: a.endereco);
    if (msg == null || !mounted) return;
    _avisar(msg);
    unawaited(_carregar());
  }

  /// Marca de visita frustrada que ainda vale para o cartão (reagendado não conta).
  MarcaFrustrada? _marca(AgendaItem a) => VisitaFrustradaApp.marcaDe(a.id, a.inicio);

  /// "O morador chegou": desfaz em até 2 horas e o cartão volta a ter "Iniciar vistoria".
  Future<void> _desfazerFrustrada(AgendaItem a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Desfazer a visita frustrada?'),
        content: const Text('Use quando o morador chegou e a vistoria vai acontecer. A Renova é avisada e a visita não é cobrada.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desfazer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await VisitaFrustradaApp.desfazer(a.id);
      if (mounted) _avisar('Visita frustrada desfeita: pode iniciar a vistoria.');
    } on ErroPainel catch (e) {
      if (mounted) _avisar(e.mensagem);
    }
  }

  Future<void> _recusar(AgendaItem a) async {
    final motivo = await escolherMotivoRecusa(context, a);
    if (motivo == null || !mounted) return;
    await _responder(a, aceitar: false, motivo: motivo);
  }

  void _redesenhar() {
    if (mounted) setState(() {});
  }

  Future<void> _lerNovos() async {
    final n = await NovidadesAgenda.novos();
    if (mounted) setState(() => _novos = n);
  }

  /// Saídas e revistorias minhas de hoje e amanhã: a vistoria de origem que o servidor achou (mesmo código do imóvel
  /// na imobiliária ou mesmo endereço) já vem para o celular, para a saída se montar sozinha, mesmo sem internet.
  void _preBaixarEntradas(List<AgendaItem> itens) {
    final hoje = DateTime.now();
    final limite = DateTime(hoje.year, hoje.month, hoje.day).add(const Duration(days: 2));
    for (final a in itens) {
      final o = a.origem;
      if (o == null || !a.minha || a.dia.isAfter(limite)) continue;
      unawaited(Sincronizacao.instancia.preBaixarOrigem(o.id));
    }
  }

  Future<void> _carregar() async {
    unawaited(_lerNovos());
    unawaited(_lerFeitas());
    if (!Sessao.logado) {
      if (mounted) setState(() => _precisaLogin = true);
      return;
    }
    final cache = await AgendaRemota.lerCache();
    // A tela pode ter fechado enquanto lia o cache (erro "Null check" das versões 187–191).
    if (!mounted) return;
    setState(() {
      if (cache != null) _itens = cache.itens;
      _carregando = true;
    });
    try {
      // Respostas de aceite/recusa que ficaram sem internet vão antes de baixar a agenda.
      await AceiteAgenda.enviarPendentes();
      await VisitaFrustradaApp.enviarPendentes();
      final r = await AgendaRemota.buscar();
      if (!r.doCache) AceiteAgenda.agendaBaixada();
      await _lerRespostas();
      // O sistema manda: vistoria não começada segue a agenda; começada ganha aviso.
      await atualizarSobreposicao(widget.servicos.banco, agenda: r);
      if (_geral && !r.doCache) {
        try {
          final l = await AgendaRemota.buscarGeral();
          if (mounted) _itensGerais = l;
        } on ErroAgenda catch (_) {}
      }
      if (!mounted) return;
      final antes = _itens;
      setState(() {
        _itens = r.itens;
        _aviso = r.aviso;
        _precisaLogin = false;
      });
      _avisarAceitesRecusados([...antes, ...r.itens]);
      _preBaixarEntradas(r.itens);
      if (!r.doCache) unawaited(PdfEntrada.preparar(widget.servicos.banco, r.itens));
    } on ErroAgenda catch (e) {
      if (!mounted) return;
      setState(() {
        _aviso = e.mensagem;
        _precisaLogin = e.precisaLogin;
      });
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// Aceite/recusa dado sem internet que o servidor não aceitou quando chegou
  /// (ex.: o prazo venceu e a vistoria foi para outro vistoriador).
  void _avisarAceitesRecusados(List<AgendaItem> conhecidos) {
    final recusadas = [...AceiteAgenda.recusadasPeloServidor];
    if (recusadas.isEmpty || !mounted) return;
    AceiteAgenda.avisosVistos();
    String onde(String id) {
      for (final a in conhecidos) {
        if (a.id == id) return a.endereco.isEmpty ? (a.codigo.isEmpty ? 'Vistoria' : a.codigo) : a.endereco;
      }
      return 'Vistoria';
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resposta sem internet não valeu'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Estas respostas foram dadas sem internet e o escritório não as recebeu a tempo. '
                'Confira a agenda antes de ir ao imóvel:'),
            const SizedBox(height: 12),
            for (final x in recusadas)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('• ${onde(x.resposta.agendaId)} — ${x.resposta.aceitar ? 'aceite' : 'recusa'}: ${x.motivo}'),
              ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
      ),
    );
  }

  Future<void> _entrar() async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => LoginPage(emailInicial: Sessao.email)));
    if (ok == true) _carregar();
  }

  /// Agendamentos que estão sendo iniciados agora. Nunca duas vistorias para o mesmo agendamento: toque repetido em
  /// "Iniciar" (REVIST-2026-00448, 17/12/2026: 11 vistorias em 4 s) espera a primeira terminar e é ignorado.
  final Set<String> _iniciando = {};

  Future<void> _iniciar(AgendaItem a) async {
    if (!_iniciando.add(a.id)) return;
    try {
      await _iniciarSemTrava(a);
    } finally {
      _iniciando.remove(a.id);
    }
  }

  Future<void> _iniciarSemTrava(AgendaItem a) async {
    if (_marca(a) != null) {
      _avisar('Visita frustrada registrada: desfaça antes de iniciar (o morador chegou).');
      return;
    }
    // Regra do dono: só vistoria aceita entra na agenda e pode começar.
    if (a.pendenteAceite) {
      _avisar('Aceite a vistoria antes de iniciar.');
      return;
    }
    unawaited(NovidadesAgenda.visto(a.id));
    final banco = widget.servicos.banco;
    final existente = await banco.vistoriaDaAgenda(a.id);
    var garantia = a.garantia;
    if (existente == null) {
      // Versão mínima (migração 07/12/2026): app desatualizado não começa vistoria nova; a começada termina.
      final bloqueio = await VersaoMinima.bloqueio();
      if (bloqueio != null) {
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              icon: Icon(Icons.system_update_rounded, color: CoresRenova.aviso, size: 40),
              title: const Text('Atualize o app'),
              content: Text(bloqueio),
              actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
            ),
          );
        }
        return;
      }
      // Entrada sem garantia informada no agendamento: pergunta antes de começar (Seguro fiança, Loft, Credaluga…
      // pedem tudo novo, e o app e a Nova seguem essa regra).
      if (tipoDoPainel(a.tipo.codigo) == TipoVistoria.entrada && garantia.trim().isEmpty && mounted) {
        final g = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => SimpleDialog(
            title: const Text('Qual a garantia da locação?'),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text('O agendamento veio sem a garantia. Com Seguro fiança, Loft, Credaluga e outras, nenhum item pode ficar velho, usado ou danificado.'),
              ),
              for (final (c, n) in opcoesDeGarantia)
                SimpleDialogOption(onPressed: () => Navigator.pop(ctx, c.isEmpty ? 'sem' : c), child: Text(c.isEmpty ? 'Sem garantia / fiador / não sei' : n)),
            ],
          ),
        );
        if (g == null) return;
        garantia = g == 'sem' ? '' : g;
      }
    }
    final v = existente ??
        await banco.criarVistoria(
          endereco: a.enderecoCompleto,
          tipo: tipoDoPainel(a.tipo.codigo),
          agendadaPara: a.dataHora,
          solicitante: a.imobiliaria,
          vistoriador: a.vistoriador.isNotEmpty ? a.vistoriador : Sessao.nome,
          latitude: a.lat,
          longitude: a.lng,
          agendaId: a.id,
          observacoes: a.obs,
          metragem: a.m2,
          tipoImovel: a.tipoImovel,
          origemRemota: a.origem?.paraTexto(),
          livre: a.seloEntrada == SeloEntrada.terceiros,
          codigoRv: a.codigo,
          garantia: garantia,
          // Vistoria em equipe: o mesmo id nos celulares da equipe.
          id: existente == null && a.equipe != null ? a.equipe!.vistoriaId : null,
        );
    // Equipe (só se a vistoria daqui é a da equipe: começada antes, sozinho, segue sozinha).
    final eq = a.equipe;
    if (eq != null && v.id == eq.vistoriaId && Sessao.email != null) {
      await EquipeVistoria.registrar(banco, eq, agendaId: a.id, meuEmail: Sessao.email!);
    }
    // O painel pode indicar (ou trocar) a origem depois que a vistoria já foi criada.
    final origem = a.origem?.paraTexto();
    if (existente != null && origem != null && origem != existente.origemRemota) {
      await banco.salvarOrigemRemota(v.id, origem);
    }
    // Código RV: o painel pode gerar depois que a vistoria já foi criada no celular.
    if (existente != null && a.codigo.isNotEmpty && a.codigo != existente.codigoRv) {
      await banco.salvarCodigoRv(v.id, a.codigo);
    }
    // Garantia: o painel pode informar ou trocar depois.
    if (existente != null && a.garantia.isNotEmpty && a.garantia != existente.garantia) {
      await banco.salvarGarantia(v.id, a.garantia);
    }
    await widget.aoAbrir(v.id);
  }

  Future<void> _mapa(AgendaItem a) async {
    await abrirMapa(lat: a.temCoordenadas ? a.lat : null, lng: a.temCoordenadas ? a.lng : null, endereco: a.enderecoCompleto);
  }

  /// Cartão da agenda aberto por inteiro (as outras são uma linha), e se os próximos dias estão à vista.
  String? _aberta;
  bool _verDias = false;
  int? _contado;

  @override
  Widget build(BuildContext context) {
    final espaco = EdgeInsets.fromLTRB(16, 4, 16, 140 + MediaQuery.viewPaddingOf(context).bottom);
    if (_precisaLogin) {
      // Sem login a agenda não vem, mas o que está no celular continua à vista.
      return ListView(padding: espaco, children: [
        ...?widget.cabeca?.call(const {}),
        const SizedBox(height: 8),
        Cartao(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.event_note_rounded, size: 52, color: CoresRenova.azul),
            const SizedBox(height: 10),
            const Text('Sua agenda do painel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(_aviso ?? 'Entre com o seu e-mail do painel para ver as vistorias agendadas para você.',
                textAlign: TextAlign.center, style: TextStyle(color: CoresRenova.apagado)),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: _entrar, icon: const Icon(Icons.login_rounded), label: const Text('Entrar')),
          ]),
        ),
      ]);
    }
    final visiveis = _visiveis;
    // Visita frustrada sai da lista (Tiago, 30/11/2026): as que ainda dá para desfazer viram um aviso no topo.
    final frustradasDesfaziveis = [for (final a in somenteAceitas(visiveis)) if (podeDesfazerFrustrada(_marca(a))) a];
    final pendentes = _geral ? const <AgendaItem>[] : pendentesDeAceite(visiveis);
    // Agenda geral: as minhas (com aceite e frustrada como sempre) + as dos outros, só para ver.
    final gerais = [
      ...somenteAceitas(visiveis),
      for (final x in _itensGerais)
        if (!visiveis.any((m) => m.id == x.id)) x,
    ];
    if (_geral) gerais.sort((x, y) => x.dataHora.compareTo(y.dataHora));
    final b = semAcento(widget.busca.trim());
    final agora = DateTime.now();
    final amanha = DateTime(agora.year, agora.month, agora.day + 1);
    final todas = [for (final a in _geral ? gerais : somenteAceitas(visiveis)) if (_marca(a) == null) a];
    final deHoje = [for (final a in todas) if (a.dia.isBefore(amanha)) a];
    final minhasHoje = [for (final a in deHoje) if (a.minha) a];
    if (_contado != minhasHoje.length && widget.aoContarHoje != null) {
      final n = _contado = minhasHoje.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.aoContarHoje!(n);
      });
    }
    bool serve(AgendaItem a) =>
        !widget.emAndamento.contains(a.id) && (b.isEmpty || semAcento(a.endereco).contains(b));
    final prontas = {..._feitas, ...widget.finalizadas};
    final feitas = minhasHoje.where((a) => prontas.contains(a.id)).length;
    // A finalizada sai da lista: se ainda falta subir, está na aba Envio (e o Início avisa quantas são).
    final fazer = [for (final a in deHoje) if (serve(a) && !prontas.contains(a.id)) a];
    final dias = agruparPorDia([for (final a in todas) if (!a.dia.isBefore(amanha) && serve(a) && !prontas.contains(a.id)) a]);
    final temAndamento = widget.emAndamento.isNotEmpty;
    // Sem nada em andamento, a primeira de hoje já vem aberta, pronta para iniciar.
    final primeira = !temAndamento && fazer.isNotEmpty ? fazer.first : null;
    final depois = primeira == null ? fazer : fazer.sublist(1);
    Widget com(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 10), child: w);
    return RefreshIndicator(
      onRefresh: () async {
        widget.aoAtualizar?.call();
        await _carregar();
      },
      color: CoresRenova.laranja,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: espaco,
        children: [
          if (_carregando) const LinearProgressIndicator(color: CoresRenova.laranja),
          if (_aviso != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Selo(_aviso!, cor: CoresRenova.aviso, icone: Icons.cloud_off_rounded, quebra: true),
            ),
          if (AgendaRemota.ehGestor)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, icon: Icon(Icons.person_rounded), label: Text('Minha agenda')),
                  ButtonSegment(value: true, icon: Icon(Icons.groups_rounded), label: Text('Agenda geral')),
                ],
                selected: {_geral},
                onSelectionChanged: (v) => _trocarGeral(v.first),
              ),
            ),
          if (_geral)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Selo('Agenda geral: as vistorias dos outros vistoriadores são só para consulta.',
                  cor: CoresRenova.azul, icone: Icons.visibility_rounded, quebra: true),
            ),
          // Novas vistorias esperando o aceite do vistoriador (topo da lista).
          SecaoAceite(itens: pendentes, ocupados: _respondendo, aoAceitar: (a) => _responder(a, aceitar: true), aoRecusar: _recusar),
          // Aviso das frustradas (com "desfazer" por 2h) no lugar dos cartões apagados.
          if (frustradasDesfaziveis.isNotEmpty) com(_avisoFrustradas(frustradasDesfaziveis)),
          ...?widget.cabeca?.call({for (final a in visiveis) a.id}),
          if (primeira != null) com(_cartao(primeira)),
          if (depois.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Rotulo(temAndamento || primeira != null ? 'Depois · hoje' : 'Hoje',
                  direita: feitas == 0
                      ? null
                      : Text('$feitas ${feitas == 1 ? 'feita' : 'feitas'}'.toUpperCase(),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: CoresRenova.ok, letterSpacing: 0.8))),
            ),
            for (final a in depois) com(_linhaOuCartao(a)),
          ],
          if (!temAndamento && fazer.isEmpty && !_carregando && b.isEmpty)
            com(Cartao(
              child: Column(children: [
                Text(feitas > 0 ? 'As vistorias de hoje estão feitas' : 'Nada agendado para hoje',
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(feitas > 0 ? 'Veja na aba Envio se já subiram.' : 'Quando o escritório agendar, aparece aqui.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
              ]),
            )),
          if (dias.isNotEmpty && b.isEmpty)
            TextButton(
              onPressed: () => setState(() => _verDias = !_verDias),
              child: Text('Próximos dias · ${dias.values.fold<int>(0, (n, l) => n + l.length)} ${_verDias ? '▴' : '▾'}'),
            ),
          if (_verDias || b.isNotEmpty)
            for (final g in dias.entries) ...[
              Padding(
                  padding: const EdgeInsets.only(top: 8), child: Rotulo('${rotuloDia(g.key)} · ${g.value.length}')),
              for (final a in g.value) com(_linhaOuCartao(a)),
            ],
        ],
      ),
    );
  }

  /// Uma linha por vistoria; o toque abre o cartão inteiro.
  Widget _linhaOuCartao(AgendaItem a) {
    if (_aberta != a.id) {
      return LinhaCurta(
        hora: a.horario,
        titulo: a.endereco,
        apoio: [a.tipo.rotulo, if (_geral && !a.minha && a.vistoriador.isNotEmpty) a.vistoriador, if (a.local.isNotEmpty) a.local]
            .join(' · '),
        cor: a.tipo.cor,
        nova: _novos.contains(a.id),
        selo: a.seloEntrada,
        // Mudança feita pelo escritório fica à vista também na linha.
        aviso: avisosSobreposicao.value[a.id] == null
            ? null
            : Selo('MUDOU', cor: CoresRenova.aviso, icone: Icons.campaign_rounded),
        aoTocar: () => setState(() => _aberta = a.id),
      );
    }
    return Column(children: [
      _cartao(a),
      TextButton(onPressed: () => setState(() => _aberta = null), child: const Text('Fechar ▴')),
    ]);
  }

  /// Cartões com o "Ver mais" aberto.
  final Set<String> _abertos = {};

  void _alternarVerMais(String id) => setState(() => _abertos.contains(id) ? _abertos.remove(id) : _abertos.add(id));

  /// Vistoria de outro vistoriador na agenda geral: só para ver (sem iniciar, sem frustrada).
  Widget _cartaoConsulta(AgendaItem a) {
    final cor = a.tipo.cor;
    return Cartao(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TopoCartaoVistoria(
          horario: a.horario,
          tipo: a.tipo.rotulo,
          cor: cor,
          imobiliaria: a.imobiliaria,
          endereco: a.endereco,
          local: a.local,
          selos: [Icon(Icons.visibility_rounded, size: 18, color: CoresRenova.apagado)],
        ),
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.person_rounded, size: 16, color: CoresRenova.apagado),
          const SizedBox(width: 4),
          Expanded(
            child: Text(a.vistoriador.isEmpty ? 'Sem vistoriador' : a.vistoriador,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: a.vistoriador.isEmpty ? CoresRenova.pendente : null)),
          ),
        ]),
        Row(children: [
          TextButton.icon(
            onPressed: () => _mapa(a),
            icon: const Icon(Icons.map_rounded, size: 18),
            label: const Text('Mapa'),
          ),
          const Spacer(),
          if (a.codigo.isNotEmpty) SeloCodigo(a.codigo),
        ]),
      ]),
    );
  }

  /// Cartão da vistoria (Tiago, 20/12/2026): horário grande, tipo e imobiliária em destaque, endereço logo
  /// abaixo e os botões principais sempre à vista. O resto fica no "Ver mais".
  Widget _cartao(AgendaItem a) {
    if (!a.minha) return _cartaoConsulta(a);
    final cor = a.tipo.cor;
    final aberto = _abertos.contains(a.id);
    final mudanca = avisosSobreposicao.value[a.id];
    return Cartao(
      cor: Color.alphaBlend(cor.withValues(alpha: 0.06), CoresRenova.painel),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TopoCartaoVistoria(
          horario: a.horario,
          tipo: a.tipo.rotulo,
          cor: cor,
          imobiliaria: a.imobiliaria,
          endereco: a.endereco,
          local: a.local,
          selos: [
            if (_novos.contains(a.id))
              Selo('NOVO', cor: Colors.white, fundo: CoresRenova.laranja, icone: Icons.fiber_new_rounded),
          ],
        ),
        // Mudança feita pelo escritório: alerta, fica à vista.
        if (mudanca != null) ...[
          const SizedBox(height: 8),
          Selo(mudanca.texto, cor: CoresRenova.aviso, icone: Icons.campaign_rounded, quebra: true),
        ],
        if (a.seloEntrada != null) ...[const SizedBox(height: 8), SeloDaEntrada(a.seloEntrada!)],
        const SizedBox(height: 8),
        BotoesDoCartao(
          aoMapa: () => _mapa(a),
          aoPdf: a.temPdfEntrada
              ? () => abrirPdfInicial(
                  agendaId: a.id, revistoria: a.tipo == TipoAgenda.revistoria, endereco: a.endereco, cheia: true)
              : null,
          principal: a.feita ? 'Já feita' : 'Iniciar vistoria',
          aoPrincipal: a.feita ? null : () => _iniciar(a),
        ),
        VerMaisCartao(
          aberto: aberto,
          aoTocar: () => _alternarVerMais(a.id),
          filhos: [
            if (a.codigo.isNotEmpty) SeloCodigo(a.codigo),
            if (a.equipe != null) SeloEquipeAgenda(a.equipe!, eu: Sessao.email),
            if (a.avisoPorte != null)
              Selo(a.avisoPorte!, cor: CoresRenova.laranjaEscuro, icone: Icons.straighten_rounded, quebra: true)
            else if (a.resumoPorte != null)
              Text(a.resumoPorte!, style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
            if (a.obs.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(12)),
                child: Text(a.obs, style: const TextStyle(fontSize: 14)),
              ),
            // Duas pílulas lado a lado (o rótulo encolhe um pouco em vez de cortar ou quebrar a linha).
            Row(children: [
              Expanded(
                  child: _pilulaAcao(
                      Icons.report_gmailerrorred_rounded, 'Visita frustrada', CoresRenova.tinta, () => _frustrada(a))),
              const SizedBox(width: 8),
              Expanded(
                  child: _pilulaAcao(
                      Icons.event_busy_rounded, 'Cancelar vistoria', CoresRenova.pendente, () => _cancelar(a))),
            ]),
          ],
        ),
      ]),
    );
  }

  /// Pílula pequena (altura 44) das ações secundárias do cartão da agenda.
  Widget _pilulaAcao(IconData icone, String rotulo, Color cor, VoidCallback aoTocar) => OutlinedButton.icon(
        onPressed: aoTocar,
        style: OutlinedButton.styleFrom(
          foregroundColor: cor,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          side: BorderSide(color: cor.withValues(alpha: 0.35)),
          textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13),
        ),
        icon: Icon(icone, size: 17),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, maxLines: 1, softWrap: false)),
      );

  /// Aviso das visitas frustradas (no lugar dos cartões): some da lista, mas segura o "desfazer" por 2 horas
  /// ("o morador chegou"). Depois das 2 horas o aviso some sozinho e só a Renova corrige. Tiago, 30/11/2026.
  Widget _avisoFrustradas(List<AgendaItem> itens) {
    final n = itens.length;
    return Material(
      color: Color.alphaBlend(CoresRenova.aviso.withValues(alpha: 0.12), CoresRenova.painel),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _abrirDesfazerFrustrada(itens),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Icon(Icons.report_gmailerrorred_rounded, color: CoresRenova.aviso, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                n == 1
                    ? 'Visita frustrada registrada. Se o morador chegou, toque para desfazer.'
                    : '$n visitas frustradas registradas. Se o morador chegou, toque para desfazer.',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.undo_rounded, size: 18),
          ]),
        ),
      ),
    );
  }

  /// Uma só frustrada: já abre o desfazer. Várias: lista para escolher qual.
  Future<void> _abrirDesfazerFrustrada(List<AgendaItem> itens) async {
    if (itens.length == 1) {
      await _desfazerFrustrada(itens.first);
      return;
    }
    final a = await showModalBottomSheet<AgendaItem>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Desfazer qual visita frustrada?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          for (final x in itens)
            ListTile(
              leading: Icon(Icons.undo_rounded, color: CoresRenova.azul),
              title: Text(x.endereco, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text([if (x.codigo.isNotEmpty) x.codigo, x.horario].join(' · ')),
              onTap: () => Navigator.pop(ctx, x),
            ),
          ListTile(leading: const Icon(Icons.close_rounded), title: const Text('Voltar'), onTap: () => Navigator.pop(ctx)),
        ]),
      ),
    );
    if (a != null) await _desfazerFrustrada(a);
  }
}
