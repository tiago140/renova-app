import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../dados/aceite_agenda.dart';
import '../dados/visita_frustrada.dart';
import '../dados/agenda_remota.dart';
import '../dados/avisos_renova.dart';
import '../dados/novidades_agenda.dart';
import '../dados/painel_remoto.dart';
import '../dados/pdf_entrada.dart';
import '../dados/sobreposicao_agenda.dart';
import '../dados/preferencias.dart';
import '../dados/retorno_camera.dart';
import '../dados/localizacao.dart';
import '../dados/mapa.dart';
import '../dados/rastreio.dart';
import '../dados/sessao.dart';
import '../dados/termo_privacidade.dart';
import 'termo_privacidade_page.dart';
import '../dados/sincronizacao.dart';
import '../dominio/arrumar_inicio.dart';
import '../dominio/coerencia.dart';
import '../dominio/modelos.dart';
import '../dominio/organizacao.dart';
import '../dominio/resumo_envio.dart';
import '../dominio/revisao.dart';
import '../main.dart';
import '../tema.dart';
import 'agenda_painel_view.dart';
import 'cartao_vistoria.dart';
import 'envio_page.dart';
import 'equipe_page.dart';
import 'inicio_widgets.dart';
import 'login_page.dart';
import 'meu_dia_page.dart';
import 'nuvem_widgets.dart';
import 'assinatura_page.dart';
import 'perfil_camera_espaco.dart';
import 'preparar_celular_page.dart';
import 'refazer_page.dart';
import 'localizacao_expediente_page.dart';
import 'ui.dart';
import 'visor_pdf.dart';
import 'vistoria_page.dart';

/// Tela 1 — Início (agenda), igual ao app atual: cards com hora/data,
/// endereço, etiqueta Entrada/Saída e status; topo com menu, sincronizar e enviar.
class AgendaPage extends StatefulWidget {
  final Servicos servicos;

  const AgendaPage({super.key, required this.servicos});

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  List<Vistoria> _vistorias = const [];

  /// Revisão no painel (última cópia salva) e pedidos de refazer guardados no celular.
  Map<String, SituacaoRevisao> _situacoes = const {};
  Map<String, List<PedidoRefazer>> _pedidos = const {};
  /// As duas abas do Início (igual ao iPhone): Vistorias e Envio.
  bool _abaEnvio = false;
  int? _hoje;

  /// O que falta subir (bolha da aba Envio) e os itens das vistorias em andamento (barra do cartão grande).
  List<LinhaEnvio> _envio = const [];
  Map<String, ({int prontos, int total})> _contagens = const {};
  int _versaoPainel = 0;
  final _buscaControle = TextEditingController();
  String _busca = '';

  /// Regra do dono: só o adm master cria vistoria no app; o resto vem da agenda do sistema.
  PerfilApp? _perfilApp;
  bool get _podeCriar => podeCriarVistoria(logado: Sessao.logado, perfil: _perfilApp);
  AppLifecycleListener? _vigia;
  DateTime? _ultimaRemota;

  /// Avisos da Renova (painel › Operação › "Enviar aviso"): com o app aberto, confere a cada minuto.
  Timer? _relogioAvisos;
  bool _mostrandoAviso = false;
  bool _mostrandoAceite = false;

  @override
  void initState() {
    super.initState();
    _carregar(remoto: true);
    // Voltou para o app: o sistema pode ter mudado a agenda (sobreposição) — no máx. a cada 2 min.
    _vigia = AppLifecycleListener(onResume: () {
      final u = _ultimaRemota;
      if (u == null || DateTime.now().difference(u) > const Duration(minutes: 2)) _carregar(remoto: true);
    });
    avisosSobreposicao.addListener(_aoMudarAvisos);
    Sincronizacao.instancia.estado.addListener(_aoMudarNuvem);
    AvisosRenova.pendentes.addListener(_aoChegarAviso);
    NovidadesAgenda.paraAceitar.addListener(_aoChegarParaAceitar);
    _relogioAvisos = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!Sessao.logado) return;
      unawaited(_conferirTermo());
      unawaited(AvisosRenova.conferir());
      unawaited(NovidadesAgenda.conferir()); // vistoria nova com o app aberto (no máx. a cada 2 min)
    });
  }

  bool _termoVisto = false;

  /// Termo de privacidade: uma vez por abertura do app e só com a agenda à frente, nunca por cima de uma vistoria.
  Future<void> _conferirTermo() async {
    bool livre() => mounted && !_termoVisto && (ModalRoute.of(context)?.isCurrent ?? false);
    if (!livre()) return;
    final termo = await TermoPrivacidade.pendente();
    if (termo == null || !livre()) return;
    _termoVisto = true;
    await Navigator.push(context, MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => TermoPrivacidadePage(termo: termo)));
  }

  @override
  void dispose() {
    _vigia?.dispose();
    _relogioAvisos?.cancel();
    AvisosRenova.pendentes.removeListener(_aoChegarAviso);
    Sincronizacao.instancia.estado.removeListener(_aoMudarNuvem);
    NovidadesAgenda.paraAceitar.removeListener(_aoChegarParaAceitar);
    avisosSobreposicao.removeListener(_aoMudarAvisos);
    _buscaControle.dispose();
    super.dispose();
  }

  void _aoMudarAvisos() {
    if (mounted) setState(() {});
  }

  /// Vistoria nova que pede aceite: pop-up "Deseja aceitar?" por cima de qualquer tela (Tiago, 25/11/2026).
  /// "Aceitar" responde na hora; "Ver na agenda" deixa em "Novas vistorias para aceitar", onde também se
  /// recusa (com o motivo).
  void _aoChegarParaAceitar() {
    if (_mostrandoAceite || !mounted) return;
    final lista = NovidadesAgenda.paraAceitar.value;
    if (lista.isEmpty) return;
    final ctx = navegadorRenova.currentContext;
    if (ctx == null) return;
    final n = lista.first;
    final resumo = textoNovidade(
        NovidadeAgenda(id: n.id, dia: n.dia, inicio: n.inicio, tipo: n.tipo, endereco: n.endereco, codigo: n.codigo));
    _mostrandoAceite = true;
    showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.event_available_rounded, color: CoresRenova.laranja, size: 40),
        title: const Text('Nova vistoria agendada'),
        content: Text('$resumo\n\nDeseja aceitar?', style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ver na agenda')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Aceitar')),
        ],
      ),
    ).then((aceitou) {
      _mostrandoAceite = false;
      NovidadesAgenda.paraAceitar.value = [
        for (final x in NovidadesAgenda.paraAceitar.value)
          if (x.id != n.id) x,
      ];
      if (aceitou == true) unawaited(_aceitarDoPopup(n.id));
    });
  }

  Future<void> _aceitarDoPopup(String agendaId) async {
    try {
      await AceiteAgenda.responder(RespostaAceite(agendaId: agendaId, aceitar: true, em: DateTime.now()));
    } catch (_) {
      // O servidor não aceitou a resposta (já aceita, não é mais dele): a Agenda mostra a situação certa.
    }
    if (mounted) setState(() => _versaoPainel++);
  }

  /// Aviso da Renova: pop-up por cima de qualquer tela do app, um de cada vez. "Entendi" marca como
  /// visto (o painel mostra quem viu) e, se houver outro aviso, ele aparece em seguida.
  void _aoChegarAviso() {
    if (_mostrandoAviso || !mounted) return;
    final lista = AvisosRenova.pendentes.value;
    if (lista.isEmpty) return;
    final ctx = navegadorRenova.currentContext;
    if (ctx == null) return;
    final a = lista.first;
    _mostrandoAviso = true;
    showDialog<void>(
      context: ctx,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.campaign_rounded, color: CoresRenova.laranja, size: 40),
        title: Text(a.titulo),
        content: SingleChildScrollView(child: Text(a.texto, style: const TextStyle(fontSize: 16))),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendi'))],
      ),
    ).whenComplete(() {
      _mostrandoAviso = false;
      unawaited(AvisosRenova.visto(a));
    });
  }

  /// Aviso de mudança feita pelo sistema nesta vistoria (sobreposição), se houver.
  MudancaAgenda? _mudanca(Vistoria v) => v.agendaId == null ? null : avisosSobreposicao.value[v.agendaId];

  /// [remoto]: também pergunta ao painel a situação da revisão (ao abrir o
  /// app, puxar a lista e sincronizar). Sem internet fica a última cópia.
  Future<void> _carregar({bool remoto = false}) async {
    await _lerLocal();
    if (!remoto) return;
    _ultimaRemota = DateTime.now();
    final perfil = await PainelRemoto.perfil();
    unawaited(PainelRemoto.atualizarRegrasInicio());
    if (mounted) setState(() => _perfilApp = perfil);
    if (Sessao.logado) {
      unawaited(NovidadesAgenda.conferir());
      unawaited(AvisosRenova.conferir(forcar: true));
      unawaited(_conferirAvisos());
      // O sistema manda: vistorias não começadas seguem a agenda; as começadas ganham aviso.
      if (await atualizarSobreposicao(widget.servicos.banco)) await _lerLocal();
    }
    await _codigosDaAgenda();
    if (await PainelRemoto.atualizar(widget.servicos.banco, naNuvem: Sincronizacao.instancia.vistoriaTodaNaNuvem)) {
      await _lerLocal();
    }
  }

  /// Avisos de vistoria nova: no Android 13+ a notificação vem desligada até o app pedir. Pede sozinho uma vez
  /// por abertura do app; se seguir desligada, a Agenda mostra a faixa com "Ligar".
  bool _avisosDesligados = false;
  static bool _pediuAvisos = false;

  Future<void> _conferirAvisos({bool tocou = false}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      var ligados = (await Aparelho.estadoLiberacoes())['notificacoes'] ?? true;
      if (!ligados && (tocou || !_pediuAvisos)) {
        _pediuAvisos = true;
        final r = await Aparelho.pedirLiberacao('notificacoes');
        // Negado de vez ("não perguntar de novo"): só nas configurações do app.
        if (r == 'bloqueada' && tocou) await Aparelho.abrirDetalhesApp();
        ligados = (await Aparelho.estadoLiberacoes())['notificacoes'] ?? true;
      }
      if (mounted && _avisosDesligados == ligados) setState(() => _avisosDesligados = !ligados);
    } catch (_) {
      // Sem o canal nativo (teste/outro sistema): segue sem a faixa.
    }
  }

  Widget _faixaAvisos() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Material(
          color: CoresRenova.laranjaSuave,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.notifications_off_rounded, color: CoresRenova.laranja),
            title: const Text('Avisos de vistoria nova desligados', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Ligue para saber quando chegar vistoria para você.'),
            trailing: TextButton(onPressed: () => _conferirAvisos(tocou: true), child: const Text('Ligar')),
          ),
        ),
      );

  Future<void> _lerLocal() async {
    final banco = widget.servicos.banco;
    final lista = await banco.vistorias();
    final situacoes = await banco.situacoes();
    final pedidos = await banco.pedidosPorVistoria();
    final contagens = {
      for (final v in lista)
        if (v.status == StatusVistoria.emAndamento)
          v.id: contarProntos((await banco.itensDaVistoria(v.id)).values.expand((l) => l),
              saida: v.tipo == TipoVistoria.saida || v.tipo == TipoVistoria.revistoria),
    };
    final envio = await AbaEnvio.ler(banco);
    if (mounted) {
      setState(() =>
          (_vistorias = lista, _situacoes = situacoes, _pedidos = pedidos, _contagens = contagens, _envio = envio));
    }
  }

  bool _lendoEnvio = false;
  Future<void> _lerEnvio() async {
    if (_lendoEnvio) return;
    _lendoEnvio = true;
    try {
      // Fotos subindo mudam o estado várias vezes por segundo: uma leitura por segundo basta.
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      final l = await AbaEnvio.ler(widget.servicos.banco);
      if (mounted) setState(() => _envio = l);
    } catch (_) {
      // Banco fechando: fica o que estava.
    } finally {
      _lendoEnvio = false;
    }
  }

  /// Vistoria criada antes de o painel gerar o código: pega o código RV da agenda salva.
  Future<void> _codigosDaAgenda() async {
    final semCodigo = _vistorias.where((v) => v.agendaId != null && v.codigoRv == null && !concluidaNoApp(v)).toList();
    if (semCodigo.isEmpty) return;
    final agenda = await AgendaRemota.lerCache();
    final codigos = {for (final a in agenda?.itens ?? const <AgendaItem>[]) if (a.codigo.isNotEmpty) a.id: a.codigo};
    var mudou = false;
    for (final v in semCodigo) {
      final c = codigos[v.agendaId];
      if (c == null) continue;
      await widget.servicos.banco.salvarCodigoRv(v.id, c);
      mudou = true;
    }
    if (mudou) await _lerLocal();
  }

  ({EtapaRefazer etapa, int quantidade}) _etapa(Vistoria v) =>
      concluidaNoApp(v) ? etapaRefazer(_situacoes[v.id], _pedidos[v.id] ?? const []) : (etapa: EtapaRefazer.nenhum, quantidade: 0);

  /// Pedido do escritório esperando o vistoriador (vai para o topo da lista).
  bool _precisaAjuste(Vistoria v) {
    final e = _etapa(v).etapa;
    return e == EtapaRefazer.pedido || e == EtapaRefazer.emAjuste;
  }

  Future<void> _avisarLiberada() => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Vistoria liberada'),
          content: const Text('Esta vistoria já foi liberada pelo escritório e não pode mais ser alterada no app. '
              'Se precisar de alguma correção, fale com o escritório: eles podem pedir para refazer.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Entendi'))],
        ),
      );

  /// Tela já fechada (a resposta chegou depois): não há onde avisar.
  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _abrir(Vistoria v) async {
    if (travadaAposLiberar(v, _situacoes[v.id], master: _perfilApp?.master ?? false, gestor: _perfilApp?.gestor ?? false)) {
      return _avisarLiberada();
    }
    if (!_precisaAjuste(v)) return _abrirId(v.id);
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => RefazerPage(servicos: widget.servicos, vistoriaId: v.id)));
    VisorPdf.fechar();
    _carregar();
  }

  /// Pela aba Agenda: a que já está toda no sistema não abre mais (a menos que o escritório tenha pedido ajuste).
  Future<void> _abrirDaAgenda(String id) async {
    final v = await widget.servicos.banco.vistoria(id);
    if (!mounted) return;
    if (_precisaAjuste(v)) return _abrir(v);
    if (concluidaNoApp(v) && _toda(v)) {
      return _avisar('Esta vistoria já está no sistema. Se precisar corrigir, fale com o escritório.');
    }
    return _abrirId(id);
  }

  Future<void> _abrirId(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VistoriaPage(servicos: widget.servicos, vistoriaId: id),
      ),
    );
    VisorPdf.fechar(); // saiu da vistoria: o PDF dela não fica por cima do Início
    _carregar();
  }

  Future<void> _entrar() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => LoginPage(emailInicial: Sessao.email)),
    );
    if (ok == true && mounted) {
      setState(() => _versaoPainel++);
      _carregar(remoto: true);
    }
  }

  Future<void> _sair() async {
    await Sessao.sair();
    await AgendaRemota.limparCache();
    await NovidadesAgenda.limpar();
    await AvisosRenova.limpar();
    await AceiteAgenda.limpar();
    await VisitaFrustradaApp.limpar();
    avisosSobreposicao.value = const {};
    if (mounted) setState(() => (_versaoPainel++, _perfilApp = null));
  }

  Future<void> _nova() async {
    // Vistoria só nasce da agenda do sistema; criar por aqui é só do adm master.
    if (!_podeCriar) {
      _avisar('As vistorias chegam pela agenda do sistema. Só o adm master cria vistoria pelo app.');
      return;
    }
    final dados = await showDialog<_NovaVistoria>(context: context, builder: (_) => const _DialogoNovaVistoria());
    if (dados == null) return;
    Posicao? local;
    if (dados.usarLocalAtual) {
      try {
        local = await posicaoAtual();
      } on ErroLocalizacao catch (e) {
        _avisar(e.mensagem);
      } catch (_) {
        _avisar('Não foi possível ler o GPS; vistoria criada sem localização.');
      }
    }
    await widget.servicos.banco.criarVistoria(
      endereco: dados.endereco,
      tipo: dados.tipo,
      agendadaPara: DateTime.now(),
      solicitante: dados.solicitante,
      vistoriador: dados.vistoriador,
      latitude: local?.latitude,
      longitude: local?.longitude,
      garantia: dados.garantia,
    );
    _carregar();
  }

  void _perfil() => showModalBottomSheet<void>(
    context: context,
    // Logado como gestor e com letras grandes, o menu passa da metade da tela: rola.
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final logado = Sessao.logado;
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: CoresRenova.marca2,
                  child: const Icon(Icons.person, color: Colors.white),
                ),
                title: Text(
                  logado ? Sessao.nome : 'Renova Vistorias',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(logado ? (Sessao.email ?? '') : 'Sem login — só vistorias deste celular'),
              ),
              if (logado)
                ListTile(
                  leading: const Icon(Icons.insights_rounded),
                  title: const Text('Meu dia'),
                  subtitle: const Text('Quantas saíram sozinhas e o que segurou as outras'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const MeuDiaPage()));
                  },
                ),
              if (logado)
                ListenableBuilder(
                  listenable: Rastreio.instancia,
                  builder: (_, _) => CartaoLocalizacaoExpediente(
                    rastreio: Rastreio.instancia,
                    aoCorrigir: () {
                      Navigator.pop(ctx);
                      abrirLocalizacaoExpediente(context);
                    },
                  ),
                ),
              const OpcaoTemaPerfil(),
              ListenableBuilder(
                listenable: Aparencia.instancia,
                builder: (_, _) => Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.format_size_rounded),
                      title: const Text('Tamanho das letras'),
                      // Embaixo do título: ao lado, com letra extra grande, o título quebrava no meio da palavra.
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SegmentedButton<int>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: 0, label: Text('A')),
                              ButtonSegment(value: 1, label: Text('A+')),
                              ButtonSegment(value: 2, label: Text('A++')),
                            ],
                            selected: {Aparencia.instancia.letras},
                            onSelectionChanged: (v) => Aparencia.instancia.letras = v.first,
                          ),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.wb_sunny_rounded),
                      title: const Text('Alto contraste'),
                      subtitle: const Text('Para enxergar melhor no sol'),
                      value: Aparencia.instancia.altoContraste,
                      onChanged: (v) => Aparencia.instancia.altoContraste = v,
                    ),
                  ],
                ),
              ),
              const OpcaoCameraPerfil(),
              const EspacoCelularPerfil(),
              if (logado && ehGestor(Sessao.email))
                ListTile(
                  leading: const Icon(Icons.manage_accounts_rounded),
                  title: const Text('Acessos da equipe'),
                  subtitle: const Text('Nova senha para um vistoriador'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const EquipePage()));
                  },
                ),
              ListTile(
                leading: const Icon(Icons.cloud_sync_rounded),
                title: const Text('Nuvem'),
                subtitle: const Text('Envio das fotos, Wi-Fi ou 4G'),
                onTap: () {
                  Navigator.pop(ctx);
                  abrirTelaNuvem(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.phonelink_setup_rounded),
                title: const Text('Preparar o celular'),
                subtitle: const Text('Câmera, bolha de volta, bateria…'),
                onTap: () {
                  Navigator.pop(ctx);
                  abrirPrepararCelular(context);
                },
              ),
              if (logado)
                ListTile(
                  leading: const Icon(Icons.draw_rounded),
                  title: const Text('Minha assinatura'),
                  subtitle: const Text('Cadastrar ou refazer a assinatura das vistorias'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute<bool>(builder: (_) => const AssinaturaPage()));
                  },
                ),
              if (logado)
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Sair'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _sair();
                  },
                )
              else
                ListTile(
                  leading: const Icon(Icons.login_rounded),
                  title: const Text('Entrar com e-mail'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _entrar();
                  },
                ),
            ],
          ),
        ),
      );
    },
  );

  /// O que vem das vistorias do celular, acima da agenda: ajustes pedidos, em andamento e as que não estão na agenda.
  /// As finalizadas ficam no Envio; enquanto alguma não está inteira no sistema, uma linha aqui leva até ela.
  List<Widget> _cabeca(Set<String> naAgenda) {
    final faltando = {for (final l in _envio) if (!l.completa) l.id};
    final i = arrumarInicio(_vistorias,
        naAgenda: naAgenda, pedeAjuste: _precisaAjuste, inteiraNoSistema: (v) => !faltando.contains(v.id), busca: _busca);
    Widget com(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 10), child: w);
    Widget curta(Vistoria v, String apoio) => LinhaCurta(
          hora: formatarHora(v.agendadaPara),
          titulo: v.endereco,
          apoio: '${rotuloTipo(v.tipo)} · $apoio',
          cor: corDoTipo(v.tipo),
          aviso: _mudanca(v) == null ? null : Selo('MUDOU', cor: CoresRenova.aviso, icone: Icons.campaign_rounded),
          aoTocar: () => _abrir(v),
        );
    return [
      if (_busca.isNotEmpty || _vistorias.where((v) => v.status == StatusVistoria.emAndamento).length >= 4)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _buscaControle,
            decoration: InputDecoration(
              hintText: 'Buscar pelo endereço',
              fillColor: CoresRenova.painel,
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              suffixIcon: _busca.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _buscaControle.clear();
                        _busca = '';
                      }),
                    ),
            ),
            onChanged: (t) => setState(() => _busca = t),
          ),
        ),
      if (i.ajustes.isNotEmpty) ...[
        Rotulo('O escritório pediu ajuste · ${i.ajustes.length}'),
        for (final v in i.ajustes) com(_card(v)),
      ],
      if (i.subindo.isNotEmpty) LinhaSubindo(quantas: i.subindo.length, aoTocar: () => setState(() => _abaEnvio = true)),
      if (i.andamento.isNotEmpty) ...[
        com(_destaque(i.andamento.first)),
        if (i.andamento.length > 1) ...[
          Rotulo('Também em andamento · ${i.andamento.length - 1}'),
          for (final v in i.andamento.skip(1)) com(curta(v, contagemDeItens(_contagens[v.id] ?? (prontos: 0, total: 0)))),
        ],
      ],
      if (i.foraDaAgenda.isNotEmpty) ...[
        const Rotulo('Só neste celular'),
        for (final v in i.foraDaAgenda) com(curta(v, formatarData(v.agendadaPara).substring(0, 5))),
      ],
    ];
  }

  /// Concluída com tudo confirmado no servidor (dados e fotos).
  bool _toda(Vistoria v) {
    final e = Sincronizacao.instancia.estadoDa(v.id).value;
    return e.registrada && e.total > 0 && e.confirmadas >= e.total && e.pendentes == 0 && e.enviando == 0;
  }

  /// Envio andou: a vistoria que terminou de subir sai da agenda, e o PDF da entrada dela sai do celular.
  int _faltavam = -1;
  void _aoMudarNuvem() {
    final e = Sincronizacao.instancia.estado.value;
    final faltam = e.pendentes + e.enviando;
    if (faltam == 0 && _faltavam != 0) unawaited(PdfEntrada.apagarEnviados(widget.servicos.banco).catchError((_) => <String>[]));
    _faltavam = faltam;
    unawaited(_lerEnvio());
  }

  @override
  Widget build(BuildContext context) {
    final e = Sincronizacao.instancia.estado.value;
    final parado = !Sessao.logado || e.semRede || (e.erros > 0 && e.enviando == 0);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            TopoInicio(
              agora: DateTime.now(),
              envio: _abaEnvio,
              hoje: _hoje,
              faltam: faltamNoEnvio(_envio),
              parado: parado,
              aoTrocar: (v) => setState(() => _abaEnvio = v),
              aoPerfil: _perfil,
            ),
            if (!_abaEnvio) FaixaDeEnvio(soProblema: true, aoTocar: () => setState(() => _abaEnvio = true)),
            if (_avisosDesligados && !_abaEnvio) _faixaAvisos(),
            Expanded(
              child: Stack(children: [
                // A lista fica viva por baixo do Envio: voltar a ela não recarrega nem pisca.
                Positioned.fill(
                  child: Offstage(
                    offstage: _abaEnvio,
                    child: AgendaPainelView(
                      key: ValueKey(_versaoPainel),
                      servicos: widget.servicos,
                      aoAbrir: _abrirDaAgenda,
                      cabeca: _cabeca,
                      emAndamento: {
                        for (final v in _vistorias) if (v.status == StatusVistoria.emAndamento) ?v.agendaId
                      },
                      finalizadas: {for (final v in _vistorias) if (concluidaNoApp(v)) ?v.agendaId},
                      aoContarHoje: (n) => setState(() => _hoje = n),
                      aoAtualizar: () => _carregar(remoto: true),
                      busca: _busca,
                    ),
                  ),
                ),
                if (_abaEnvio) Positioned.fill(child: AbaEnvio(banco: widget.servicos.banco, aoAbrir: _abrirDaAgenda)),
              ]),
            ),
          ],
        ),
      ),
      // Na lista, puxar para baixo atualiza. Aqui embaixo, só o que a tela pede.
      bottomNavigationBar: _abaEnvio
          ? BarraFlutuante(children: [
              AcaoBarra(Icons.sync_rounded, 'Sincronizar agora', () {
                unawaited(Sincronizacao.instancia.tentarAgora());
                _carregar(remoto: true);
                setState(() => _versaoPainel++);
              }),
            ])
          // Vistoriador padrão não cria vistoria: elas chegam pela agenda do sistema.
          : _podeCriar
              ? BarraFlutuante(children: [AcaoBarra(Icons.add_rounded, 'Nova vistoria', _nova, destaque: true)])
              : null,
    );
  }

  /// Vistoria em andamento: cartão grande para continuar de onde parou.
  Widget _destaque(Vistoria v) => HeroVistoria(
        tipo: rotuloTipo(v.tipo),
        cor: corDoTipo(v.tipo),
        hora: formatarHora(v.agendadaPara),
        endereco: v.endereco,
        imobiliaria: v.solicitante,
        contagem: _contagens[v.id] ?? (prontos: 0, total: 0),
        // O escritório mudou o agendamento depois que a vistoria começou.
        aviso: switch (_mudanca(v)) {
          final m? => Selo(m.texto, cor: CoresRenova.aviso, icone: Icons.campaign_rounded, quebra: true),
          null => null,
        },
        aoContinuar: () => _abrir(v),
        aoMapa: () => abrirMapa(lat: v.latitude, lng: v.longitude, endereco: v.endereco),
      );

  /// Selo da situação da revisão no painel ("Em revisão", "Liberada pela Nova"…).
  Widget? _seloSituacao(SituacaoRevisao? s) {
    final rotulo = s?.rotulo;
    if (s == null || rotulo == null) return null;
    final (cor, icone) = switch (s.situacao!) {
      SituacaoPainel.emRevisao => (CoresRenova.azul, Icons.manage_search_rounded),
      SituacaoPainel.liberada => (CoresRenova.ok, s.liberadaPelaIa ? Icons.auto_awesome_rounded : Icons.verified_rounded),
      SituacaoPainel.emContestacao => (CoresRenova.aviso, Icons.gavel_rounded),
      SituacaoPainel.encerrada => (CoresRenova.apagado, Icons.task_alt_rounded),
    };
    return Selo(rotulo, cor: cor, icone: icone);
  }

  Widget? _seloRefazer(Vistoria v) {
    final e = _etapa(v);
    final rotulo = rotuloEtapaRefazer(e);
    if (rotulo == null) return null;
    return switch (e.etapa) {
      EtapaRefazer.enviado => Selo(rotulo, cor: CoresRenova.azul, icone: Icons.cloud_upload_rounded),
      EtapaRefazer.emAjuste => Selo(rotulo, cor: CoresRenova.pendente, icone: Icons.edit_rounded),
      _ => Selo(rotulo, cor: Colors.white, fundo: fundoForte(CoresRenova.pendente), icone: Icons.replay_rounded),
    };
  }

  /// Cartões com o "Ver mais" aberto.
  final Set<String> _abertos = {};

  /// Cartão da lista (Tiago, 20/12/2026): horário grande, tipo e imobiliária em destaque, endereço logo
  /// abaixo; sem caixa de largura fixa (as horas não são mais cortadas com letras grandes). Situação à vista;
  /// o código fica no "Ver mais".
  Widget _card(Vistoria v) {
    final cor = corDoTipo(v.tipo);
    final situacao = _situacoes[v.id];
    final codigo = codigoParaMostrar(v, situacao);
    final seloSituacao = concluidaNoApp(v) ? _seloSituacao(situacao) : null;
    final aberto = _abertos.contains(v.id);
    final hoje = DateTime.now();
    final ehHoje = v.agendadaPara.year == hoje.year && v.agendadaPara.month == hoje.month && v.agendadaPara.day == hoje.day;
    return Cartao(
      aoTocar: () => _abrir(v),
      cor: Color.alphaBlend(cor.withValues(alpha: 0.07), CoresRenova.painel),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TopoCartaoVistoria(
              horario: formatarHora(v.agendadaPara),
              dia: ehHoje ? null : formatarData(v.agendadaPara).substring(0, 5),
              tipo: rotuloTipo(v.tipo),
              cor: cor,
              imobiliaria: v.solicitante,
              endereco: v.endereco,
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
        ]),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ?_seloRefazer(v),
            // Com situação do painel, o status local ("aguardando envio") só confundiria.
            seloSituacao ?? Selo(rotuloStatus(v.status), cor: CoresRenova.apagado),
            if (v.status != StatusVistoria.agendada) SeloNuvem(v.id),
          ],
        ),
        if (_mudanca(v) case final m?) ...[
          const SizedBox(height: 6),
          Selo(m.texto, cor: CoresRenova.aviso, icone: Icons.campaign_rounded, quebra: true),
        ],
        if (codigo != null)
          VerMaisCartao(
            aberto: aberto,
            aoTocar: () => setState(() => aberto ? _abertos.remove(v.id) : _abertos.add(v.id)),
            filhos: [SeloCodigo(codigo)],
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}

class _NovaVistoria {
  final String endereco;
  final TipoVistoria tipo;
  final String solicitante;
  final String vistoriador;
  final bool usarLocalAtual;
  final String garantia;

  const _NovaVistoria(this.endereco, this.tipo, this.solicitante, this.vistoriador, this.usarLocalAtual, this.garantia);
}

/// Enquanto o painel não envia a agenda, a vistoria de teste é criada aqui.
class _DialogoNovaVistoria extends StatefulWidget {
  const _DialogoNovaVistoria();

  @override
  State<_DialogoNovaVistoria> createState() => _DialogoNovaVistoriaState();
}

class _DialogoNovaVistoriaState extends State<_DialogoNovaVistoria> {
  final _endereco = TextEditingController();
  final _solicitante = TextEditingController();
  final _vistoriador = TextEditingController();
  var _tipo = TipoVistoria.entrada;
  var _localAtual = true;
  var _garantia = '';

  @override
  void dispose() {
    _endereco.dispose();
    _solicitante.dispose();
    _vistoriador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nova vistoria'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _endereco,
            decoration: const InputDecoration(labelText: 'Endereço'),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in TipoVistoria.values)
                ChoiceChip(
                  label: Text(rotuloTipo(t)),
                  selected: _tipo == t,
                  showCheckmark: false,
                  selectedColor: fundoForte(corDoTipo(t)),
                  labelStyle: TextStyle(color: _tipo == t ? Colors.white : corDoTipo(t), fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _tipo = t),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _solicitante,
            decoration: const InputDecoration(labelText: 'Solicitante'),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _vistoriador,
            decoration: const InputDecoration(labelText: 'Vistoriador'),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: Text('Garantia', style: TextStyle(color: CoresRenova.apagado))),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (c, n) in opcoesDeGarantia)
                ChoiceChip(
                  label: Text(c.isEmpty ? 'Nenhuma' : n),
                  selected: _garantia == c,
                  onSelected: (_) => setState(() => _garantia = c),
                ),
            ],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _localAtual,
            onChanged: (v) => setState(() => _localAtual = v ?? false),
            title: const Text('Estou no imóvel: usar minha localização como endereço (trava de 300 m)'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        onPressed: () {
          final e = _endereco.text.trim();
          if (e.isEmpty) return;
          Navigator.pop(
            context,
            _NovaVistoria(e, _tipo, _solicitante.text.trim(), _vistoriador.text.trim(), _localAtual, _garantia),
          );
        },
        child: const Text('Criar'),
      ),
    ],
  );
}
