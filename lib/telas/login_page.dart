import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/sessao.dart';
import '../tema.dart';
import 'ui.dart';

/// Entrar com usuário (ou e-mail) e a senha criada pelo escritório. O código
/// por e-mail continua disponível como alternativa.
///
/// Devolve `true` no `Navigator.pop` quando entrou e `false` em "Usar sem login".
class LoginPage extends StatefulWidget {
  /// E-mail para já vir preenchido (ex.: último usado).
  final String? emailInicial;

  const LoginPage({super.key, this.emailInicial});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const _esperaReenvio = 60;

  final _email = TextEditingController();
  final _codigo = TextEditingController();
  final _senha = TextEditingController();
  bool _modoCodigo = false;
  bool _verSenha = false;
  final _focoCodigo = FocusNode();

  bool _codigoEnviado = false;
  bool _ocupado = false;
  String? _erro;
  int _segundos = 0;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _email.text = widget.emailInicial ?? '';
    _email.addListener(_redesenhar);
    _codigo.addListener(_redesenhar);
    _senha.addListener(_redesenhar);
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _email.dispose();
    _codigo.dispose();
    _senha.dispose();
    _focoCodigo.dispose();
    super.dispose();
  }

  void _redesenhar() {
    if (mounted) setState(() {});
  }

  void _contarReenvio() {
    _relogio?.cancel();
    setState(() => _segundos = _esperaReenvio);
    _relogio = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _segundos--);
      if (_segundos <= 0) t.cancel();
    });
  }

  Future<void> _enviarCodigo() async {
    FocusScope.of(context).unfocus();
    setState(() => (_ocupado = true, _erro = null));
    try {
      await Sessao.pedirCodigo(_email.text);
      if (!mounted) return;
      setState(() => (_codigoEnviado = true, _codigo.text = ''));
      _contarReenvio();
      _focoCodigo.requestFocus();
    } on ErroSessao catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _entrar() async {
    FocusScope.of(context).unfocus();
    setState(() => (_ocupado = true, _erro = null));
    try {
      await Sessao.confirmarCodigo(_email.text, _codigo.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Bem-vindo, ${Sessao.nome}!')));
      Navigator.pop(context, true);
    } on ErroSessao catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _entrarComSenha() async {
    FocusScope.of(context).unfocus();
    setState(() => (_ocupado = true, _erro = null));
    try {
      await Sessao.entrarComSenha(_email.text, _senha.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Bem-vindo, ${Sessao.nome}!')));
      Navigator.pop(context, true);
    } on ErroSessao catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  bool get _senhaOk => _email.text.trim().isNotEmpty && _senha.text.trim().isNotEmpty;

  Widget _passoSenha() => Column(
    key: const ValueKey('senha'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Passo(numero: 1, titulo: 'Entrar', texto: 'Usuário: seu nome.sobrenome (ex.: carlos.miguel). Senha: a que o escritório passou.'),
      const SizedBox(height: 16),
      TextField(
        controller: _email,
        enabled: !_ocupado,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: const [AutofillHints.username],
        style: TextStyle(fontSize: 15, color: CoresRenova.tinta),
        decoration: InputDecoration(
          hintText: 'nome.sobrenome',
          prefixIcon: Icon(Icons.person_outline_rounded, color: CoresRenova.apagado),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _senha,
        enabled: !_ocupado,
        obscureText: !_verSenha,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        onSubmitted: (_) => _senhaOk && !_ocupado ? _entrarComSenha() : null,
        style: TextStyle(fontSize: 15, color: CoresRenova.tinta),
        decoration: InputDecoration(
          hintText: 'Senha',
          prefixIcon: Icon(Icons.lock_outline_rounded, color: CoresRenova.apagado),
          suffixIcon: IconButton(
            onPressed: () => setState(() => _verSenha = !_verSenha),
            icon: Icon(_verSenha ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: CoresRenova.apagado),
          ),
        ),
      ),
      if (_erro != null) ...[const SizedBox(height: 12), _CaixaErro(_erro!)],
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _senhaOk && !_ocupado ? _entrarComSenha : null,
        icon: _ocupado ? const _Girando() : const Icon(Icons.login_rounded, size: 20),
        label: Text(_ocupado ? 'Entrando…' : 'Entrar'),
      ),
      const SizedBox(height: 10),
      const _Dica(
        icone: Icons.verified_user_outlined,
        texto: 'Você só entra uma vez: depois o app lembra de você, mesmo sem internet.',
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _ocupado ? null : () => setState(() => (_modoCodigo = true, _erro = null)),
          child: const Text('Entrar com código por e-mail'),
        ),
      ),
    ],
  );

  void _trocarEmail() {
    _relogio?.cancel();
    setState(() => (_codigoEnviado = false, _erro = null, _segundos = 0, _codigo.text = ''));
  }

  bool get _emailOk => emailValido(_email.text);
  bool get _codigoOk => _codigo.text.length >= 6;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CoresRenova.fundo,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Topo(),
                const SizedBox(height: 20),
                Cartao(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    alignment: Alignment.topCenter,
                    child: !_modoCodigo ? _passoSenha() : (_codigoEnviado ? _passoCodigo() : _passoEmail()),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: _ocupado ? null : () => Navigator.pop(context, false),
                  icon: const Icon(Icons.science_outlined, size: 18),
                  label: const Text('Usar sem login (teste)'),
                  style: TextButton.styleFrom(
                    foregroundColor: CoresRenova.apagado,
                    textStyle: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w500, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sem login você usa o app normalmente, mas não recebe a agenda do painel.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: CoresRenova.apagado, height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _passoEmail() => Column(
    key: const ValueKey('email'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Passo(numero: 1, titulo: 'Seu e-mail', texto: 'Use o mesmo e-mail cadastrado no painel da Renova.'),
      const SizedBox(height: 16),
      TextField(
        controller: _email,
        enabled: !_ocupado,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.send,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: const [AutofillHints.email],
        onSubmitted: (_) => _emailOk && !_ocupado ? _enviarCodigo() : null,
        style: TextStyle(fontSize: 15, color: CoresRenova.tinta),
        decoration: InputDecoration(
          hintText: 'nome@email.com',
          prefixIcon: Icon(Icons.alternate_email_rounded, color: CoresRenova.apagado),
        ),
      ),
      if (_erro != null) ...[const SizedBox(height: 12), _CaixaErro(_erro!)],
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _emailOk && !_ocupado ? _enviarCodigo : null,
        icon: _ocupado ? const _Girando() : const Icon(Icons.mark_email_read_outlined, size: 20),
        label: Text(_ocupado ? 'Enviando…' : 'Enviar código'),
      ),
      const SizedBox(height: 10),
      const _Dica(
        icone: Icons.lock_outline_rounded,
        texto: 'Sem senha: mandamos um código de 6 números para o seu e-mail. '
            'Você só entra uma vez — depois o app lembra de você, mesmo sem internet.',
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _ocupado ? null : () => setState(() => (_modoCodigo = false, _erro = null)),
          child: const Text('Entrar com senha'),
        ),
      ),
    ],
  );

  Widget _passoCodigo() => Column(
    key: const ValueKey('codigo'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Passo(
        numero: 2,
        titulo: 'Digite o código',
        texto: 'Enviamos um código para ${normalizarEmail(_email.text)}. Confira também a caixa de spam.',
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _codigo,
        focusNode: _focoCodigo,
        enabled: !_ocupado,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        textAlign: TextAlign.center,
        maxLength: 8,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _codigoOk && !_ocupado ? _entrar() : null,
        style: TextStyle(
          fontFamily: fonteMono,
          fontSize: 28,
          letterSpacing: 10,
          fontWeight: FontWeight.w500,
          color: CoresRenova.tinta,
        ),
        decoration: const InputDecoration(
          hintText: '••••••',
          counterText: '',
          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        ),
      ),
      if (_erro != null) ...[const SizedBox(height: 12), _CaixaErro(_erro!)],
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _codigoOk && !_ocupado ? _entrar : null,
        icon: _ocupado ? const _Girando() : const Icon(Icons.login_rounded, size: 20),
        label: Text(_ocupado ? 'Conferindo…' : 'Entrar'),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          TextButton(
            onPressed: _ocupado ? null : _trocarEmail,
            child: const Text('Trocar e-mail'),
          ),
          const Spacer(),
          TextButton(
            onPressed: _ocupado || _segundos > 0 ? null : _enviarCodigo,
            child: Text(_segundos > 0 ? 'Reenviar em ${_segundos}s' : 'Reenviar código'),
          ),
        ],
      ),
    ],
  );
}

class _Topo extends StatelessWidget {
  const _Topo();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [CoresRenova.marinho, CoresRenova.marinho2],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [BoxShadow(color: Color(0x400B1650), blurRadius: 24, offset: Offset(0, 10))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: CoresRenova.laranja, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.home_work_rounded, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            const Text(
              'Renova Vistoria',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Entre para ver sua agenda',
          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.2),
        ),
        const SizedBox(height: 6),
        const Text(
          'Tipo, imobiliária, endereço, horário e observações de cada vistoria, direto do painel.',
          style: TextStyle(color: CoresRenova.textoSecundario, fontSize: 13, height: 1.4),
        ),
      ],
    ),
  );
}

class _Passo extends StatelessWidget {
  final int numero;
  final String titulo;
  final String texto;

  const _Passo({required this.numero, required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: CoresRenova.laranjaSuave, shape: BoxShape.circle),
        child: Text(
          '$numero',
          style: TextStyle(color: CoresRenova.laranjaEscuro, fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
            const SizedBox(height: 2),
            Text(texto, style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado, height: 1.4)),
          ],
        ),
      ),
    ],
  );
}

class _CaixaErro extends StatelessWidget {
  final String texto;

  const _CaixaErro(this.texto);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: CoresRenova.pendenteSuave, borderRadius: BorderRadius.circular(14)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.error_outline_rounded, color: CoresRenova.pendente, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(texto, style: TextStyle(color: CoresRenova.pendente, fontSize: 13, height: 1.35)),
        ),
      ],
    ),
  );
}

class _Dica extends StatelessWidget {
  final IconData icone;
  final String texto;

  const _Dica({required this.icone, required this.texto});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(14)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icone, color: CoresRenova.azul, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(texto, style: TextStyle(color: CoresRenova.tinta, fontSize: 12, height: 1.4)),
        ),
      ],
    ),
  );
}

class _Girando extends StatelessWidget {
  const _Girando();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white));
}
