import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../dados/preferencias.dart';
import '../dados/retorno_camera.dart';
import '../tema.dart';
import 'abertura.dart';
import 'acesso_fotos_migracao.dart';
import 'ui.dart';

/// Tela "Preparar o celular": tudo o que o Renova precisa liberado, em
/// sequência, com explicação simples e ✅ quando pronto. Aparece sozinha na
/// primeira abertura e depois pelo menu Perfil ([abrirPrepararCelular]).

/// Cada liberação (a ordem é a da tela e do "Liberar tudo").
enum Liberacao {
  camera,
  microfone,
  localizacao,
  fotos,
  notificacoes,
  sobreposicao,
  gerenciarMidia,
  bateria,
  inicioAutomatico,
  janelasSegundoPlano,
}

class InfoLiberacao {
  final Liberacao chave;
  final IconData icone;
  final String titulo;
  final String explicacao;

  /// O que tocar na tela do sistema (mostrado antes de abrir).
  final String? dica;

  /// Só em Xiaomi/Redmi/POCO. Não dá para conferir: o vistoriador confirma.
  final bool soXiaomi;

  /// Abre uma tela do sistema (em vez da janelinha de permissão).
  final bool telaDoSistema;

  const InfoLiberacao(this.chave, this.icone, this.titulo, this.explicacao,
      {this.dica, this.soXiaomi = false, this.telaDoSistema = false});
}

const infosLiberacao = <Liberacao, InfoLiberacao>{
  Liberacao.camera: InfoLiberacao(Liberacao.camera, Icons.photo_camera_rounded, 'Câmera',
      'Para tirar as fotos da vistoria.'),
  Liberacao.microfone: InfoLiberacao(Liberacao.microfone, Icons.mic_rounded, 'Microfone',
      'Para o som dos vídeos e para ditar a descrição falando.'),
  Liberacao.localizacao: InfoLiberacao(Liberacao.localizacao, Icons.location_on_rounded, 'Localização',
      'Confirma que a vistoria foi feita no endereço do imóvel.',
      dica: 'Escolha "Localização precisa" e "Durante o uso do app".'),
  Liberacao.fotos: InfoLiberacao(Liberacao.fotos, Icons.photo_library_rounded, 'Fotos e vídeos',
      'Para trazer as fotos tiradas com a câmera do celular (0,6×).',
      dica: 'Escolha "Permitir tudo".'),
  Liberacao.notificacoes: InfoLiberacao(Liberacao.notificacoes, Icons.notifications_active_rounded, 'Notificações',
      'Mostra o botão "Voltar ao Renova" enquanto você usa a câmera do celular.',
      dica: 'Ligue "Mostrar notificações".'),
  Liberacao.sobreposicao: InfoLiberacao(Liberacao.sobreposicao, Icons.bubble_chart_rounded, 'Mostrar sobre outros apps',
      'Faz aparecer a bolha "Voltar ao Renova" por cima da câmera do celular.',
      dica: 'Na próxima tela, ligue a chave do Renova Vistoria e volte.', telaDoSistema: true),
  Liberacao.gerenciarMidia: InfoLiberacao(Liberacao.gerenciarMidia, Icons.delete_sweep_rounded, 'Apagar as fotos da galeria',
      'Depois de guardar a foto no Renova, apaga a cópia que a câmera do celular deixou na galeria, sem perguntar a cada foto.',
      dica: 'Na próxima tela, ligue a chave do Renova Vistoria e volte.', telaDoSistema: true),
  Liberacao.bateria: InfoLiberacao(Liberacao.bateria, Icons.battery_charging_full_rounded, 'Sem economia de bateria',
      'Evita que o celular feche o Renova no meio da vistoria.',
      dica: 'Toque em "Permitir". Se abrir uma lista, escolha Renova Vistoria → "Sem restrições".',
      telaDoSistema: true),
  Liberacao.inicioAutomatico: InfoLiberacao(Liberacao.inicioAutomatico, Icons.rocket_launch_rounded,
      'Início automático', 'Celulares Xiaomi fecham apps parados. Isso mantém o Renova funcionando.',
      dica: 'Na lista, ligue a chave do Renova Vistoria e volte.', soXiaomi: true, telaDoSistema: true),
  Liberacao.janelasSegundoPlano: InfoLiberacao(Liberacao.janelasSegundoPlano, Icons.layers_rounded,
      'Janelas em segundo plano', 'Deixa a bolha trazer o Renova de volta da câmera na hora.',
      dica: 'Em "Outras permissões", ligue "Abrir novas janelas em segundo plano" e "Exibir janelas pop-up".',
      soXiaomi: true, telaDoSistema: true),
};

/// Puro (testável): o que este aparelho precisa liberar, na ordem da tela.
List<Liberacao> liberacoesDoAparelho({required bool xiaomi}) =>
    [for (final l in Liberacao.values) if (xiaomi || !infosLiberacao[l]!.soXiaomi) l];

/// Puro (testável): está liberado? Itens da Xiaomi valem pela confirmação do vistoriador.
bool liberada(Liberacao l, {required Map<String, bool> estado, required Set<String> confirmadas}) =>
    infosLiberacao[l]!.soXiaomi ? confirmadas.contains(l.name) : estado[l.name] == true;

/// Puro (testável): o que ainda falta liberar.
List<Liberacao> liberacoesQueFaltam(
        {required Map<String, bool> estado, required Set<String> confirmadas, required bool xiaomi}) =>
    [
      for (final l in liberacoesDoAparelho(xiaomi: xiaomi))
        if (!liberada(l, estado: estado, confirmadas: confirmadas)) l,
    ];

/// O que fica guardado: se a tela já foi vista e o que o vistoriador confirmou
/// nos itens que não dá para conferir (Xiaomi). Arquivo preparo.json.
class PreparoCelular {
  PreparoCelular._();

  static bool _carregado = false;
  static bool _visto = false;
  static final Set<String> _confirmadas = {};

  static Future<File?> _arquivo() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}/preparo.json');
    } catch (_) {
      return null;
    }
  }

  static Future<void> carregar() async {
    if (_carregado) return;
    _carregado = true;
    try {
      final arq = await _arquivo();
      if (arq != null && await arq.exists()) {
        final m = jsonDecode(await arq.readAsString()) as Map;
        _visto = m['visto'] == true;
        _confirmadas.addAll([for (final c in (m['confirmadas'] as List? ?? const [])) '$c']);
      }
    } catch (_) {
      // Arquivo estragado: começa de novo (só pede para conferir outra vez).
    }
  }

  static Future<void> _salvar() async {
    try {
      await (await _arquivo())?.writeAsString(jsonEncode({'visto': _visto, 'confirmadas': _confirmadas.toList()}));
    } catch (_) {}
  }

  static bool get visto => _visto;
  static Set<String> get confirmadas => Set.unmodifiable(_confirmadas);

  static Future<void> marcarVisto() async {
    _visto = true;
    await _salvar();
  }

  static Future<void> confirmar(Liberacao l, {bool ligado = true}) async {
    ligado ? _confirmadas.add(l.name) : _confirmadas.remove(l.name);
    await _salvar();
  }
}

bool get _android => !kIsWeb && Platform.isAndroid;

/// Abre a tela "Preparar o celular" (menu Perfil).
Future<void> abrirPrepararCelular(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PrepararCelularPage()));

/// Nomes do que ainda falta liberar (vazio = tudo pronto ou fora do Android).
/// Para avisar ao iniciar uma vistoria.
Future<List<String>> liberacoesFaltando() async {
  if (!_android) return const [];
  await PreparoCelular.carregar();
  final estado = await Aparelho.estadoLiberacoes();
  if (estado.isEmpty) return const [];
  return [
    for (final l in liberacoesQueFaltam(
        estado: estado, confirmadas: PreparoCelular.confirmadas, xiaomi: estado['xiaomi'] == true))
      infosLiberacao[l]!.titulo,
  ];
}

/// Mostra a tela de preparo sozinha na primeira abertura do app.
class PreparoNaPrimeiraVez extends StatefulWidget {
  final Widget child;

  const PreparoNaPrimeiraVez({super.key, required this.child});

  @override
  State<PreparoNaPrimeiraVez> createState() => _PreparoNaPrimeiraVezState();
}

class _PreparoNaPrimeiraVezState extends State<PreparoNaPrimeiraVez> {
  @override
  void initState() {
    super.initState();
    if (_android) WidgetsBinding.instance.addPostFrameCallback((_) => _verificar());
  }

  Future<void> _verificar() async {
    // Primeiro o logo Renova e o login; só depois as permissões do celular.
    await Abertura.concluida;
    await PreparoCelular.carregar();
    if (!mounted) return;
    if (!PreparoCelular.visto) await abrirPrepararCelular(context);
    if (!mounted) return;
    // Aparelho em "Selecionar fotos" (Android 14+): a câmera do celular abre, mas o app não enxerga as
    // fotos novas. Pede a permissão de novo UMA vez por versão (ver telas/acesso_fotos_migracao.dart).
    await pedirTodasAsFotosSePreciso(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ---------------------------------------------------------------------------

class PrepararCelularPage extends StatefulWidget {
  const PrepararCelularPage({super.key});

  @override
  State<PrepararCelularPage> createState() => _PrepararCelularPageState();
}

class _PrepararCelularPageState extends State<PrepararCelularPage> {
  Map<String, bool> _estado = const {};
  bool _carregou = false;
  bool _xiaomi = false;

  /// "Liberar tudo" em andamento e o item da vez (destacado).
  bool _emSequencia = false;
  Liberacao? _atual;

  /// Itens da Xiaomi já abertos: mostram o botão "Já liguei".
  final Set<Liberacao> _abertos = {};

  /// Permissões que o celular bloqueou ("não perguntar de novo").
  final Set<Liberacao> _bloqueadas = {};

  late final AppLifecycleListener _ouvinte = AppLifecycleListener(onResume: _atualizar);

  @override
  void initState() {
    super.initState();
    _ouvinte; // confere de novo sempre que voltar das configurações
    PreparoCelular.marcarVisto();
    _atualizar();
  }

  @override
  void dispose() {
    _ouvinte.dispose();
    super.dispose();
  }

  Future<void> _atualizar() async {
    await PreparoCelular.carregar();
    final estado = await Aparelho.estadoLiberacoes();
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _xiaomi = estado['xiaomi'] == true;
      _carregou = true;
      _bloqueadas.removeWhere(_ok);
    });
  }

  List<Liberacao> get _itens => liberacoesDoAparelho(xiaomi: _xiaomi);

  bool _ok(Liberacao l) => liberada(l, estado: _estado, confirmadas: PreparoCelular.confirmadas);

  // ---------- Pedir ----------

  /// Espera o vistoriador voltar de uma tela do sistema. Se a tela nem abriu
  /// (o app não saiu da frente em 3 s), segue.
  Future<String> _abrirEEsperar(Future<String> Function() abrir) async {
    final saiu = Completer<void>();
    final voltou = Completer<void>();
    final ouvinte = AppLifecycleListener(onStateChange: (e) {
      if (e != AppLifecycleState.resumed) {
        if (!saiu.isCompleted) saiu.complete();
      } else if (saiu.isCompleted && !voltou.isCompleted) {
        voltou.complete();
      }
    });
    try {
      final r = await abrir();
      if (r != 'aberta') return r;
      await saiu.future.timeout(const Duration(seconds: 3));
      await voltou.future;
      return r;
    } on TimeoutException {
      return 'falhou';
    } finally {
      ouvinte.dispose();
    }
  }

  /// Libera um item. Devolve falso se o vistoriador pediu para parar.
  Future<bool> _liberar(Liberacao l, {bool emSequencia = false}) async {
    final info = infosLiberacao[l]!;
    setState(() => _atual = l);
    // Pediu a bolha aqui: desfaz a recusa guardada (a tela do item volta a oferecer quando precisar).
    if (l == Liberacao.sobreposicao) {
      await Preferencias.instancia.remover(RetornoCamera.chaveBolhaRecusada);
    }
    try {
      if (_bloqueadas.contains(l)) return await _abrirConfiguracoesDoApp(l);
      if (info.telaDoSistema) {
        final escolha = await _explicar(info, emSequencia: emSequencia);
        if (escolha == null) return false;
        if (!escolha) return true; // pulou este
      }
      final r = await _abrirEEsperar(() => Aparelho.pedirLiberacao(l.name));
      if (r == 'bloqueada') {
        setState(() => _bloqueadas.add(l));
        return await _abrirConfiguracoesDoApp(l);
      }
      if (r == 'falhou' && info.telaDoSistema) {
        _avisar('Não consegui abrir essa tela neste celular. Procure "${info.titulo}" nas Configurações.');
      }
      if (info.soXiaomi && r == 'aberta') {
        setState(() => _abertos.add(l));
        if (!mounted) return false;
        final ligou = await _perguntarSeLigou(info);
        if (ligou == true) await PreparoCelular.confirmar(l);
      }
      return true;
    } finally {
      await _atualizar();
      if (mounted) setState(() => _atual = null);
    }
  }

  /// Permissão bloqueada: só nas configurações do app (Permissões).
  Future<bool> _abrirConfiguracoesDoApp(Liberacao l) async {
    final info = infosLiberacao[l]!;
    final abrir = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(top: false, child: _Explicacao(
        icone: info.icone,
        titulo: '${info.titulo} está bloqueado',
        texto: 'O celular não deixa mais o Renova perguntar. Na próxima tela, toque em "Permissões", '
            'depois em "${info.titulo}" e escolha "Permitir".',
        botao: 'Abrir configurações',
      )),
    );
    if (abrir == null) return false;
    if (!abrir) return true;
    await _abrirEEsperar(() async => await Aparelho.abrirDetalhesApp() ? 'aberta' : 'falhou');
    return true;
  }

  /// Antes de abrir uma tela do sistema: o que tocar lá. Nulo = parar.
  Future<bool?> _explicar(InfoLiberacao info, {required bool emSequencia}) => showModalBottomSheet<bool>(
        context: context,
        builder: (ctx) => SafeArea(top: false, child: _Explicacao(
          icone: info.icone,
          titulo: info.titulo,
          texto: '${info.explicacao}\n\n${info.dica ?? ''}'.trim(),
          botao: 'Abrir',
          pular: emSequencia ? 'Pular este' : null,
        )),
      );

  Future<bool?> _perguntarSeLigou(InfoLiberacao info) => showModalBottomSheet<bool>(
        context: context,
        builder: (ctx) => SafeArea(top: false, child: _Explicacao(
          icone: Icons.help_outline_rounded,
          titulo: 'Conseguiu ligar?',
          texto: 'Não dá para o Renova conferir "${info.titulo}" sozinho. '
              'Se você ligou a chave do Renova Vistoria, toque em "Já liguei".',
          botao: 'Já liguei',
          pular: 'Ainda não',
        )),
      );

  Future<void> _liberarTudo() async {
    setState(() => _emSequencia = true);
    try {
      for (final l in _itens) {
        if (!mounted) return;
        if (_ok(l)) continue;
        if (!await _liberar(l, emSequencia: true)) break;
      }
    } finally {
      if (mounted) setState(() => _emSequencia = false);
    }
    if (!mounted) return;
    final faltam = _itens.where((l) => !_ok(l)).length;
    _avisar(faltam == 0
        ? 'Tudo liberado! O celular está pronto para vistoriar.'
        : (faltam == 1 ? 'Falta 1 item. Toque nele para liberar.' : 'Faltam $faltam itens. Toque em cada um para liberar.'));
  }

  void _avisar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------- Tela ----------

  @override
  Widget build(BuildContext context) {
    final itens = _itens;
    final prontos = itens.where(_ok).length;
    final tudo = _carregou && prontos == itens.length;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const Cabecalho(titulo: 'Preparar o celular', subtitulo: 'Libere uma vez e vistorie sem travar'),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _atualizar,
              color: CoresRenova.laranja,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  _Resumo(prontos: prontos, total: itens.length, carregou: _carregou, xiaomi: _xiaomi),
                  const SizedBox(height: 18),
                  Rotulo('Passo a passo · $prontos de ${itens.length}'),
                  if (!_carregou)
                    for (var i = 0; i < 6; i++) const _CartaoCarregando()
                  else
                    for (final (i, l) in itens.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _CartaoLiberacao(
                          numero: i + 1,
                          info: infosLiberacao[l]!,
                          ok: _ok(l),
                          atual: _atual == l,
                          bloqueada: _bloqueadas.contains(l),
                          aberto: _abertos.contains(l),
                          ocupado: _atual != null,
                          aoLiberar: () => _liberar(l),
                          aoConfirmar: () async {
                            await PreparoCelular.confirmar(l);
                            _atualizar();
                          },
                        ),
                      ),
                  if (_carregou && !_android)
                    Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Estas liberações são do Android.',
                          textAlign: TextAlign.center, style: TextStyle(color: CoresRenova.apagado)),
                    ),
                ],
              ),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: tudo
                ? FilledButton.icon(
                    key: const ValueKey('pronto'),
                    style: FilledButton.styleFrom(backgroundColor: fundoForte(CoresRenova.ok)),
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Tudo pronto · Continuar'),
                  )
                : FilledButton.icon(
                    key: const ValueKey('liberar'),
                    onPressed: !_carregou || _emSequencia || _atual != null || !_android ? null : _liberarTudo,
                    icon: _emSequencia
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.bolt_rounded),
                    label: Text(_emSequencia ? 'Liberando um por um…' : 'Liberar tudo'),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Cartão do topo: anel de progresso e uma frase do que falta.
class _Resumo extends StatelessWidget {
  final int prontos;
  final int total;
  final bool carregou;
  final bool xiaomi;

  const _Resumo({required this.prontos, required this.total, required this.carregou, required this.xiaomi});

  @override
  Widget build(BuildContext context) {
    final tudo = carregou && prontos == total;
    final valor = total == 0 ? 0.0 : prontos / total;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [CoresRenova.marinho, CoresRenova.marinho2]),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [BoxShadow(color: Color(0x400B1650), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Row(children: [
        SizedBox(
          width: 76,
          height: 76,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: carregou ? valor : 0),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CircularProgressIndicator(
                  value: carregou ? v : null,
                  strokeWidth: 7,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: AlwaysStoppedAnimation(tudo ? CoresRenova.okClaro : CoresRenova.laranja),
                ),
              ),
            ),
            tudo
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 34)
                : Text(carregou ? '$prontos/$total' : '',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(xiaomi ? 'XIAOMI · REDMI · POCO' : 'SEU CELULAR',
                style: const TextStyle(color: Color(0xFFAEB8E0), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(
              !carregou ? 'Conferindo o celular…' : (tudo ? 'Tudo pronto para vistoriar!' : 'Falta liberar ${total - prontos}'),
              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              tudo
                  ? 'Câmera, bolha de volta e bateria liberadas.'
                  : 'Toque em "Liberar tudo": o app pede um por um. Leva cerca de 1 minuto.',
              style: const TextStyle(color: Color(0xFFC9D0EA), fontSize: 13),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Um item da lista: número, ícone, explicação e ✅ quando liberado.
class _CartaoLiberacao extends StatelessWidget {
  final int numero;
  final InfoLiberacao info;
  final bool ok;
  final bool atual;
  final bool bloqueada;
  final bool aberto;
  final bool ocupado;
  final VoidCallback aoLiberar;
  final VoidCallback aoConfirmar;

  const _CartaoLiberacao({
    required this.numero,
    required this.info,
    required this.ok,
    required this.atual,
    required this.bloqueada,
    required this.aberto,
    required this.ocupado,
    required this.aoLiberar,
    required this.aoConfirmar,
  });

  @override
  Widget build(BuildContext context) {
    final cor = ok ? CoresRenova.ok : (bloqueada ? CoresRenova.pendente : CoresRenova.azul);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: atual ? CoresRenova.laranja : Colors.transparent, width: 2),
      ),
      child: Cartao(
        cor: ok ? Color.alphaBlend(CoresRenova.ok.withValues(alpha: 0.06), CoresRenova.painel) : CoresRenova.painel,
        aoTocar: ok || ocupado ? null : aoLiberar,
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: cor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(15)),
              child: Icon(info.icone, color: cor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('$numero. ${info.titulo}',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: CoresRenova.tinta)),
                  if (info.soXiaomi) const Selo('XIAOMI', cor: CoresRenova.laranja),
                ]),
                const SizedBox(height: 2),
                Text(info.explicacao, style: TextStyle(fontSize: 13, color: CoresRenova.apagado, height: 1.35)),
                if (ok && info.soXiaomi)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Selo('CONFIRMADO PELO VISTORIADOR', cor: CoresRenova.ok, icone: Icons.verified_rounded),
                  ),
                if (bloqueada && !ok)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Selo('BLOQUEADO · LIBERE NAS CONFIGURAÇÕES', cor: CoresRenova.pendente, icone: Icons.lock_rounded),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (filho, anim) => ScaleTransition(scale: anim, child: filho),
              child: ok
                  ? const Text('✅', key: ValueKey('ok'), style: TextStyle(fontSize: 24))
                  : (atual
                      ? const SizedBox(
                          key: ValueKey('atual'),
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: CoresRenova.laranja))
                      : Icon(Icons.chevron_right_rounded, key: ValueKey('ir'), color: CoresRenova.apagado)),
            ),
          ]),
          // Xiaomi: depois de abrir a tela, o vistoriador confirma que ligou.
          if (info.soXiaomi && !ok && aberto)
            Padding(
              padding: const EdgeInsets.only(top: 12, left: 58),
              child: Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: fundoForte(CoresRenova.ok), minimumSize: const Size(48, 44)),
                    onPressed: aoConfirmar,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Já liguei'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
                  onPressed: ocupado ? null : aoLiberar,
                  child: const Text('Abrir de novo'),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Lugar de um item enquanto confere o celular (sem travar a tela).
class _CartaoCarregando extends StatelessWidget {
  const _CartaoCarregando();

  @override
  Widget build(BuildContext context) => Container(
        height: 78,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(colors: [CoresRenova.painel, CoresRenova.azulSuave, CoresRenova.painel]),
        ),
      );
}

/// Folha de baixo com ícone, explicação curta e botões (Abrir / Pular).
/// Devolve verdadeiro no botão principal, falso em [pular], nulo se fechou.
class _Explicacao extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String texto;
  final String botao;
  final String? pular;

  const _Explicacao({required this.icone, required this.titulo, required this.texto, required this.botao, this.pular});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: CoresRenova.laranjaSuave, borderRadius: BorderRadius.circular(22)),
              child: Icon(icone, color: CoresRenova.laranja, size: 32),
            ),
            const SizedBox(height: 12),
            Text(titulo,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
            const SizedBox(height: 6),
            Text(texto, textAlign: TextAlign.center, style: TextStyle(color: CoresRenova.apagado, height: 1.4)),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(botao)),
            ),
            if (pular != null) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: TextButton(onPressed: () => Navigator.pop(context, false), child: Text(pular!)),
              ),
            ],
          ]),
        ),
      );
}
