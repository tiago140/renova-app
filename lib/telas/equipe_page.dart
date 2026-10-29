import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/sessao.dart';
import '../dominio/organizacao.dart';
import '../tema.dart';
import 'ui.dart';

class MembroEquipe {
  final String nome;
  final String email;
  final String usuario;

  const MembroEquipe(this.nome, this.email, this.usuario);
}

/// Acessos da equipe (só gestor): lista dos vistoriadores com o usuário de
/// login e "Nova senha", que gera a senha e mostra para o gestor passar adiante.
class EquipePage extends StatefulWidget {
  const EquipePage({super.key});

  @override
  State<EquipePage> createState() => _EquipePageState();
}

class _EquipePageState extends State<EquipePage> {
  static const _timeout = Duration(seconds: 20);
  List<MembroEquipe>? _equipe;
  String? _erro;
  String? _gerando;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => (_erro = null, _equipe = null));
    if (!Sessao.iniciada || !Sessao.logado) {
      setState(() => _erro = 'Entre com o seu login de gestor para ver a equipe.');
      return;
    }
    try {
      final r = await Supabase.instance.client.rpc('app_listar_equipe').timeout(_timeout);
      final lista = [
        if (r is List)
          for (final l in r.cast<Map>())
            MembroEquipe('${l['nome'] ?? ''}', '${l['email'] ?? ''}', '${l['usuario'] ?? ''}'),
      ];
      if (mounted) setState(() => _equipe = lista);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não foi possível buscar a equipe. Confira a internet e tente de novo.');
    }
  }

  Future<void> _novaSenha(MembroEquipe m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Nova senha para ${m.nome}?'),
        content: const Text('A senha antiga deixa de funcionar. Passe a nova para o vistoriador.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Gerar senha')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final senha = gerarSenha();
    setState(() => _gerando = m.email);
    try {
      await Supabase.instance.client
          .rpc('app_definir_acesso', params: {'p_email': m.email, 'p_senha': senha, 'p_nome': m.nome})
          .timeout(_timeout);
      if (mounted) await _mostrarSenha(m, senha);
    } on PostgrestException catch (e) {
      _avisar(e.message);
    } catch (_) {
      _avisar('Não foi possível trocar a senha agora. Confira a internet.');
    } finally {
      if (mounted) setState(() => _gerando = null);
    }
  }

  Future<void> _mostrarSenha(MembroEquipe m, String senha) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.key_rounded, color: CoresRenova.laranja, size: 36),
          title: Text('Senha de ${m.nome}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Usuário: ${m.usuario}', style: TextStyle(color: CoresRenova.apagado)),
            const SizedBox(height: 12),
            SelectableText(senha,
                style: const TextStyle(fontFamily: fonteMono, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 2)),
          ]),
          actions: [
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: 'Usuário: ${m.usuario}\nSenha: $senha'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuário e senha copiados.')));
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copiar'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pronto')),
          ],
        ),
      );

  void _avisar(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final equipe = _equipe;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const Cabecalho(titulo: 'Acessos da equipe', subtitulo: 'Nova senha para quem esqueceu'),
          Expanded(
            child: _erro != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_erro!, textAlign: TextAlign.center, style: TextStyle(color: CoresRenova.apagado)),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                      ]),
                    ),
                  )
                : equipe == null
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _carregar,
                        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                          Rotulo('Vistoriadores · ${equipe.length}'),
                          if (equipe.isEmpty)
                            Text('Ninguém na equipe (ou sem permissão de gestor).',
                                style: TextStyle(color: CoresRenova.apagado)),
                          for (final m in equipe)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Cartao(
                                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(m.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(m.usuario,
                                          style: TextStyle(fontFamily: fonteMono, fontSize: 12, color: CoresRenova.azul)),
                                    ]),
                                  ),
                                  _gerando == m.email
                                      ? const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: SizedBox(
                                              width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                                        )
                                      : OutlinedButton.icon(
                                          onPressed: _gerando == null ? () => _novaSenha(m) : null,
                                          icon: const Icon(Icons.key_rounded, size: 18),
                                          label: const Text('Nova senha'),
                                        ),
                                ]),
                              ),
                            ),
                        ]),
                      ),
          ),
        ]),
      ),
    );
  }
}
