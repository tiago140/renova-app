import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dominio/sessao_motivo.dart';
import 'relatorio_erros.dart';

export '../dominio/sessao_motivo.dart';

/// Login do vistoriador no Supabase do painel (Painel Gestão), sem senha:
/// e-mail → código de 6 dígitos por e-mail → sessão salva no aparelho.
///
/// O app funciona sem internet: se o Supabase não puder ser iniciado ou o
/// token não puder ser renovado, a sessão salva continua valendo e as telas
/// usam o que estiver em cache.
class Sessao {
  Sessao._();

  /// Pode trocar no build: `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON=...`.
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xzpgufkdhtsyfiljvosi.supabase.co',
  );

  /// Chave pública (anon) — pode ir no app; quem protege os dados é o JWT + a Edge Function.
  static const chaveAnon = String.fromEnvironment(
    'SUPABASE_ANON',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inh6cGd1ZmtkaHRzeWZpbGp2b3NpIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTEyNTA4NTQsImV4cCI6MjEwNjgyNjg1NH0.2XpireIpjMj8CQONCgwsE_I0FNA7a7E6TvcvMOTZX7c',
  );

  static const _timeout = Duration(seconds: 20);

  static bool _iniciada = false;

  /// true quando o cliente Supabase está pronto (falha só sem armazenamento local).
  static bool get iniciada => _iniciada;

  static SupabaseClient? get _cliente => _iniciada ? Supabase.instance.client : null;

  /// Chamar uma vez no `main()`, antes do `runApp`. Nunca lança exceção.
  static Future<void> iniciar() async {
    if (_iniciada) return;
    WidgetsFlutterBinding.ensureInitialized();
    // Android 16 (app_erros, "No instance with no name has been registered"): logo na abertura o
    // armazenamento do celular às vezes ainda não respondeu. Espera e tenta de novo antes de abrir o login.
    for (var tentativa = 0; tentativa < 3; tentativa++) {
      try {
        await SharedPreferences.getInstance();
        break;
      } catch (_) {
        await Future<void>.delayed(Duration(milliseconds: 300 * (tentativa + 1)));
      }
    }
    try {
      await Supabase.initialize(
        url: url,
        publishableKey: chaveAnon,
        authOptions: const FlutterAuthClientOptions(autoRefreshToken: true),
      );
      _iniciada = true;
    } catch (e) {
      // Sem internet a inicialização não falha (a sessão vem do disco); se falhar por outro motivo, o app abre assim
      // mesmo e [recuperar] tenta de novo sozinho (22/12/2026: antes ficava sem login até fechar e abrir).
      debugPrint('Sessao.iniciar: $e');
      try {
        await Supabase.instance.dispose(); // meio iniciada: sem isto, a próxima tentativa não leria a sessão salva
      } catch (_) {
        // não chegou a iniciar
      }
    }
  }

  static bool _recuperando = false;
  static DateTime _ultimaRecuperacao = DateTime.fromMillisecondsSinceEpoch(0);

  /// O armazenamento do celular não respondeu na abertura: tenta de novo com o app aberto (no máximo a cada 10 s).
  /// true = a sessão está pronta. Barato quando já está.
  static Future<bool> recuperar() async {
    if (_iniciada) return true;
    final agora = DateTime.now();
    if (_recuperando || agora.difference(_ultimaRecuperacao) < const Duration(seconds: 10)) return false;
    _recuperando = true;
    _ultimaRecuperacao = agora;
    try {
      await iniciar();
      return _iniciada;
    } finally {
      _recuperando = false;
    }
  }

  /// Há uma sessão salva (mesmo com o token vencido e o aparelho offline).
  static bool get logado => _cliente?.auth.currentSession != null;

  static User? get _usuario => _cliente?.auth.currentUser ?? _cliente?.auth.currentSession?.user;

  static String? get email => _usuario?.email;

  /// Nome para exibir: o do cadastro (metadata) ou o começo do e-mail ("pedro.henrique" → "Pedro Henrique").
  static String get nome {
    final meta = _usuario?.userMetadata ?? const {};
    for (final chave in const ['nome', 'full_name', 'name']) {
      final v = meta[chave];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return nomeDoEmail(email ?? '');
  }

  /// Avisa quando entra/sai/renova o token (para a tela inicial se redesenhar).
  static Stream<AuthState> get mudancas => _cliente?.auth.onAuthStateChange ?? const Stream.empty();

  /// Token para chamar as Edge Functions. Renova se estiver vencido; sem token
  /// devolve null (quem chama usa o cache). Quem precisa saber POR QUE ficou sem
  /// token usa [tokenOuMotivo]: falta de rede não é perda de acesso.
  ///
  /// [anotarFalha] falso só para o próprio relatório de erros, que chama isto
  /// para enviar: anotar ali geraria erro atrás de erro.
  static Future<String?> tokenValido({bool anotarFalha = true}) async =>
      (await tokenOuMotivo(anotarFalha: anotarFalha)).token;

  /// Token de acesso ou o motivo de não ter (sem sessão, rede ou recusa do servidor).
  ///
  /// Nada do que está guardado no celular é apagado aqui, em nenhum dos casos:
  /// a sessão salva continua no aparelho mesmo quando o servidor recusa, e quem
  /// sai da conta é o vistoriador, pelo menu (nunca a falta de rede).
  static Future<({String? token, MotivoSemToken? motivo})> tokenOuMotivo({bool anotarFalha = true}) async {
    final auth = _cliente?.auth;
    final sessao = auth?.currentSession;
    if (auth == null || sessao == null) {
      if (anotarFalha) _anotar(MotivoSemToken.semSessao);
      return (token: null, motivo: MotivoSemToken.semSessao);
    }
    if (!sessao.isExpired) return (token: sessao.accessToken, motivo: null);
    var motivo = MotivoSemToken.rede;
    for (var tentativa = 0; tentativa < tentativasDoRefresh; tentativa++) {
      if (tentativa > 0) await Future<void>.delayed(esperaDoRefresh(tentativa));
      try {
        final r = await auth.refreshSession().timeout(_timeout);
        final token = r.session?.accessToken;
        if (token != null && token.isNotEmpty) return (token: token, motivo: null);
        // Sem sessão de volta e sem erro: trata como rede (vale tentar de novo).
        motivo = MotivoSemToken.rede;
      } catch (e) {
        motivo = motivoDoErroDeRefresh(e);
        debugPrint('Sessao.tokenOuMotivo (${motivoParaRegistro(motivo)}): $e');
        if (!vaiTentarDeNovo(motivo)) break;
      }
    }
    if (anotarFalha) _anotar(motivo);
    return (token: null, motivo: motivo);
  }

  /// Quando cada motivo foi anotado pela última vez (para não encher `app_erros`:
  /// sem login, `tokenValido` é chamado por várias telas seguidas).
  static final Map<MotivoSemToken, DateTime> _anotados = {};
  static const _intervaloAnotacao = Duration(minutes: 10);

  /// Manda o caso para `app_erros` (só o motivo e a origem: nunca token, senha
  /// ou dado de cliente), para a equipe medir quantas vezes isto acontece.
  static void _anotar(MotivoSemToken motivo) {
    final ultima = _anotados[motivo];
    final agora = DateTime.now();
    if (ultima != null && agora.difference(ultima) < _intervaloAnotacao) return;
    _anotados[motivo] = agora;
    try {
      RelatorioErros.instancia.registrar(
        ErroSessao('Sem token de acesso (motivo: ${motivoParaRegistro(motivo)}).'),
        null,
        origem: 'sessao',
      );
    } catch (e) {
      debugPrint('Sessao._anotar: $e');
    }
  }

  /// Login principal: e-mail (ou só o usuário, ex.: "reginaldo") e senha criada
  /// pelo escritório. Não depende de envio de e-mail. A sessão fica salva no aparelho.
  static Future<void> entrarComSenha(String emailOuUsuario, String senha) async {
    if (emailOuUsuario.trim().isEmpty) throw const ErroSessao('Digite seu usuário (nome.sobrenome) ou e-mail.');
    if (senha.trim().isEmpty) throw const ErroSessao('Digite a senha.');
    final cliente = _cliente;
    if (cliente == null) throw const ErroSessao('Login indisponível neste aparelho agora. Feche e abra o app.');
    // Usuário "nome.sobrenome": a função "entrar" confere a senha e devolve só a sessão, sem revelar o e-mail (27/12/2026).
    if (!emailOuUsuario.contains('@')) return _entrarPorUsuario(cliente, emailOuUsuario.trim().toLowerCase(), senha.trim());
    final e = emailDoUsuario(emailOuUsuario);
    if (!emailValido(e)) throw const ErroSessao('Digite seu usuário (nome.sobrenome) ou e-mail.');
    try {
      final r = await cliente.auth.signInWithPassword(email: e, password: senha.trim()).timeout(_timeout);
      if (r.session == null) throw const ErroSessao('Não foi possível entrar. Confira a senha.');
    } on ErroSessao {
      rethrow;
    } on AuthException catch (erro) {
      final m = erro.message.toLowerCase();
      if (m.contains('invalid login') || m.contains('invalid credentials')) {
        // registra a tentativa errada (alerta do sentinela); nunca atrasa nem impede o login
        unawaited(cliente.rpc('rv_login_falhou', params: {'p_conta': e}).then((_) {}, onError: (_) {}));
        throw const ErroSessao('Usuário ou senha incorretos. Confira com o escritório.');
      }
      throw ErroSessao(mensagemErroLogin(erro));
    } catch (erro) {
      throw ErroSessao(mensagemErroLogin(erro));
    }
  }

  static Future<void> _entrarPorUsuario(SupabaseClient cliente, String usuario, String senha) async {
    try {
      final r = await http
          .post(Uri.parse('$url/functions/v1/entrar'),
              headers: {'Content-Type': 'application/json', 'apikey': chaveAnon}, body: jsonEncode({'usuario': usuario, 'senha': senha}))
          .timeout(_timeout);
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (r.statusCode != 200) {
        throw ErroSessao(((j['erro'] as Map?)?['mensagem'] ?? 'Não foi possível entrar agora. Tente de novo.').toString());
      }
      final s = await cliente.auth.setSession((j['dados'] as Map)['refresh_token'] as String).timeout(_timeout);
      if (s.session == null) throw const ErroSessao('Não foi possível entrar. Confira a senha.');
    } on ErroSessao {
      rethrow;
    } catch (erro) {
      throw ErroSessao(mensagemErroLogin(erro));
    }
  }

  /// Passo 1: confere se o e-mail é de vistoriador/gestor e manda o código.
  /// Lança [ErroSessao] com mensagem pronta para mostrar.
  static Future<void> pedirCodigo(String email) async {
    final e = normalizarEmail(email);
    if (!emailValido(e)) throw const ErroSessao('Digite um e-mail válido.');
    final cliente = _cliente;
    if (cliente == null) throw const ErroSessao('Login indisponível neste aparelho agora. Feche e abra o app.');

    final bool permitido;
    try {
      final r = await cliente.rpc('email_vistoriador_ok', params: {'email': e}).timeout(_timeout);
      permitido = r == true;
    } catch (erro) {
      throw ErroSessao(mensagemErroLogin(erro));
    }
    if (!permitido) {
      throw const ErroSessao(
        'Este e-mail não está cadastrado como vistoriador da Renova. '
        'Use o mesmo e-mail do painel ou fale com o escritório.',
      );
    }

    try {
      await cliente.auth.signInWithOtp(email: e, shouldCreateUser: true).timeout(_timeout);
    } catch (erro) {
      throw ErroSessao(mensagemErroLogin(erro));
    }
  }

  /// Passo 2: confere o código digitado e abre a sessão (fica salva no aparelho).
  static Future<void> confirmarCodigo(String email, String codigo) async {
    final e = normalizarEmail(email);
    final c = codigo.replaceAll(RegExp(r'\D'), '');
    if (c.length < 6) throw const ErroSessao('Digite os 6 números do código.');
    final cliente = _cliente;
    if (cliente == null) throw const ErroSessao('Login indisponível neste aparelho agora. Feche e abra o app.');
    try {
      final r = await cliente.auth.verifyOTP(email: e, token: c, type: OtpType.email).timeout(_timeout);
      if (r.session == null) throw const ErroSessao('Código não confirmado. Peça um novo código.');
    } on ErroSessao {
      rethrow;
    } catch (erro) {
      throw ErroSessao(mensagemErroLogin(erro));
    }
  }

  /// Sai da conta. Offline, apaga a sessão só do aparelho.
  static Future<void> sair() async {
    final auth = _cliente?.auth;
    if (auth == null) return;
    try {
      await auth.signOut(scope: SignOutScope.local).timeout(_timeout);
    } catch (e) {
      debugPrint('Sessao.sair: $e');
    }
  }
}

class ErroSessao implements Exception {
  final String mensagem;

  const ErroSessao(this.mensagem);

  @override
  String toString() => mensagem;
}

String normalizarEmail(String email) => email.trim().toLowerCase();

bool emailValido(String email) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizarEmail(email));

/// "pedro.henrique@x.com" → "Pedro Henrique".
String nomeDoEmail(String email) {
  final local = email.split('@').first.replaceAll(RegExp(r'\d+'), ' ');
  final partes = local.split(RegExp(r'[._\-+\s]+')).where((p) => p.isNotEmpty);
  return partes.map((p) => p[0].toUpperCase() + p.substring(1).toLowerCase()).join(' ');
}

/// Puro (testável): por que a renovação do token falhou.
///
/// Rede ou tempo esgotado ([SocketException], [TimeoutException],
/// `http.ClientException` e o equivalente do pacote supabase,
/// [AuthRetryableFetchException]) é uma coisa; recusa do servidor
/// ([AuthException]: refresh token inválido, revogado ou já usado) é outra.
///
/// A ordem importa: [AuthRetryableFetchException] É um [AuthException], e por isso
/// vem antes. Erro desconhecido conta como rede de propósito: é melhor tentar de
/// novo do que mandar o vistoriador entrar de novo sem precisar.
@visibleForTesting
MotivoSemToken motivoDoErroDeRefresh(Object erro) {
  if (erro is TimeoutException || erro is SocketException || erro is http.ClientException) {
    return MotivoSemToken.rede;
  }
  if (erro is AuthRetryableFetchException) return MotivoSemToken.rede;
  if (erro is AuthException) return MotivoSemToken.recusado;
  return MotivoSemToken.rede;
}

/// Traduz erros do Supabase/rede para mensagens claras ao vistoriador.
@visibleForTesting
String mensagemErroLogin(Object erro) {
  if (erro is ErroSessao) return erro.mensagem;
  if (erro is TimeoutException) return 'O servidor demorou para responder. Confira a internet e tente de novo.';
  if (erro is SocketException || erro is AuthRetryableFetchException) {
    return 'Sem internet. Conecte-se para entrar (depois a agenda fica salva no aparelho).';
  }
  if (erro is AuthException) {
    final code = erro.code ?? '';
    final msg = erro.message.toLowerCase();
    if (code == 'email_address_invalid') return 'Digite um e-mail válido.';
    if (code == 'email_address_not_authorized' || msg.contains('not authorized')) {
      return 'O servidor ainda não pode enviar e-mail para este endereço (e-mail do Supabase sem SMTP próprio). Avise o escritório.';
    }
    if (code == 'otp_expired' || msg.contains('expired') || msg.contains('invalid')) {
      return 'Código errado ou vencido. Confira os números ou peça um novo código.';
    }
    if (code == 'over_email_send_rate_limit' || code == 'over_request_rate_limit' ||
        erro.statusCode == '429' || msg.contains('rate limit') || msg.contains('security purposes')) {
      return 'Muitos pedidos seguidos. Aguarde um minuto e peça o código de novo.';
    }
    if (code == 'signup_disabled' || code == 'otp_disabled' || msg.contains('signups not allowed')) {
      return 'O login por código está desativado no servidor. Avise o escritório.';
    }
    if (msg.contains('sending') || (msg.contains('email') && msg.contains('error'))) {
      return 'O servidor não conseguiu enviar o e-mail com o código. Tente mais tarde ou avise o escritório.';
    }
    return 'Não foi possível entrar: ${erro.message}';
  }
  if (erro is PostgrestException) {
    if (erro.code == 'PGRST202' || erro.message.contains('email_vistoriador_ok')) {
      return 'O servidor ainda não está preparado para o login do app. Avise o escritório.';
    }
    return 'Erro no servidor: ${erro.message}';
  }
  final t = erro.toString().toLowerCase();
  if (t.contains('socket') || t.contains('failed host lookup') || t.contains('clientexception')) {
    return 'Sem internet. Conecte-se para entrar (depois a agenda fica salva no aparelho).';
  }
  return 'Não foi possível entrar agora. Tente de novo.';
}

/// Puro (testável): "reginaldo" → "reginaldo@pendente.local" (usuários criados
/// pelo escritório enquanto o e-mail real não está cadastrado); e-mail completo fica igual.
String emailDoUsuario(String texto) {
  final t = texto.trim().toLowerCase();
  if (t.isEmpty || t.contains('@')) return normalizarEmail(t);
  return '$t@pendente.local';
}
