import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../dados/banco.dart';
import '../dados/fila_envio.dart';
import '../dados/sessao.dart';
import '../dados/sincronizacao.dart';
import '../dados/snapshot_vistoria.dart' show prepararTabelasRemotas;
import '../dominio/modelos.dart';
import '../dominio/resumo_envio.dart';
import '../tema.dart';
import 'desempenho_envio.dart';
import 'login_page.dart';
import 'ui.dart';

/// Aba "Envio" (Tiago, 24/12/2026): tudo o que sobe para o sistema num lugar só. Quanto já foi, cada vistoria com a sua
/// barra e, se parar, o motivo. Os números de desempenho ficam no fim. Igual ao iPhone (iphone-ios/src/Envio.tsx).
class AbaEnvio extends StatefulWidget {
  final Banco banco;

  /// Tocou numa vistoria da lista (nulo = só mostra).
  final void Function(String vistoriaId)? aoAbrir;

  /// O que rola junto, antes do conteúdo (o topo da vistoria com o PDF aberto).
  final List<Widget> cabeca;

  const AbaEnvio({super.key, required this.banco, this.aoAbrir, this.cabeca = const []});

  /// As vistorias que este celular mandou ou está mandando: as que ainda sobem e as que terminaram hoje.
  ///
  /// Uma finalizada entra mesmo que nada dela tenha chegado à fila de envio, e a foto que ainda não está na fila conta como
  /// faltando: é aqui que ela aparece depois de sair do Início, então nunca pode ficar de fora (24/12/2026).
  static Future<List<LinhaEnvio>> ler(Banco banco) async {
    await FilaEnvio.preparar(banco.db);
    await prepararTabelasRemotas(banco.db);
    final l = await banco.db.rawQuery('''
      SELECT v.id, v.endereco, v.status, v.fim,
        (SELECT COUNT(*) FROM fila_envio q WHERE q.vistoria_id = v.id AND q.tipo = 'foto') AS total,
        (SELECT COUNT(*) FROM fila_envio q WHERE q.vistoria_id = v.id AND q.tipo = 'foto' AND q.estado = 'confirmado') AS ok,
        (SELECT COUNT(*) FROM foto f WHERE f.vistoria_id = v.id) AS fotos,
        (SELECT COUNT(*) FROM foto f WHERE f.vistoria_id = v.id AND f.enviada_em IS NULL) AS sem_envio,
        (SELECT COUNT(*) FROM fila_envio q WHERE q.vistoria_id = v.id AND q.tipo = 'dados' AND q.estado = 'confirmado') AS dados
      FROM vistoria v
      WHERE NOT EXISTS (SELECT 1 FROM vistoria_remota r WHERE r.vistoria_id = v.id)
        AND (EXISTS (SELECT 1 FROM fila_envio q WHERE q.vistoria_id = v.id)
             OR v.status = '${StatusVistoria.finalizadaAguardandoEnvio.name}')
      ORDER BY v.fim IS NULL, v.fim, v.inicio''');
    final hoje = DateTime.now();
    ({int total, int ok}) conta(Map<String, Object?> m) {
      final total = math.max(m['total'] as int, m['fotos'] as int);
      final falta = math.max((m['total'] as int) - (m['ok'] as int), m['sem_envio'] as int);
      return (total: total, ok: math.max(0, total - falta));
    }

    return [
      for (final m in l)
        if (() {
          final c = conta(m);
          final aberta = m['status'] == StatusVistoria.emAndamento.name;
          final fim = DateTime.tryParse('${m['fim']}')?.toLocal();
          final falta = c.ok < c.total || (m['dados'] as int) == 0;
          return falta || aberta || (fim != null && fim.year == hoje.year && fim.month == hoje.month && fim.day == hoje.day);
        }())
          LinhaEnvio(
            id: m['id'] as String,
            endereco: '${m['endereco'] ?? ''}',
            emAndamento: m['status'] == StatusVistoria.emAndamento.name,
            total: conta(m).total,
            ok: conta(m).ok,
            textos: (m['dados'] as int) > 0,
          ),
    ];
  }

  @override
  State<AbaEnvio> createState() => _AbaEnvioState();
}

class _AbaEnvioState extends State<AbaEnvio> {
  List<LinhaEnvio>? _linhas;
  bool _lendo = false, _deNovo = false;

  @override
  void initState() {
    super.initState();
    Sincronizacao.instancia.estado.addListener(_ler);
    _ler();
  }

  @override
  void dispose() {
    Sincronizacao.instancia.estado.removeListener(_ler);
    super.dispose();
  }

  Future<void> _ler() async {
    if (_lendo) {
      _deNovo = true;
      return;
    }
    _lendo = true;
    try {
      final l = await AbaEnvio.ler(widget.banco);
      if (mounted) setState(() => _linhas = l);
    } catch (_) {
      // Fila ainda não criada (primeira abertura): fica como estava.
      if (mounted && _linhas == null) setState(() => _linhas = const []);
    } finally {
      _lendo = false;
      if (_deNovo && mounted) {
        _deNovo = false;
        unawaited(_ler());
      }
    }
  }

  Future<void> _tentar(SituacaoEnvio s) async {
    if (s == SituacaoEnvio.semLogin) {
      await Sessao.recuperar();
      if (!Sessao.logado && mounted) {
        await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LoginPage(emailInicial: Sessao.email)));
      }
    }
    await Sincronizacao.instancia.tentarAgora();
  }

  @override
  Widget build(BuildContext context) {
    final linhas = _linhas;
    if (linhas == null) return const Center(child: CircularProgressIndicator());
    final e = Sincronizacao.instancia.estado.value;
    return EnvioVisual(
      linhas: linhas,
      situacao: situacaoDoEnvio(linhas, logado: Sessao.logado, semRede: e.semRede, falhou: e.erros > 0 && e.enviando == 0),
      motivo: e.motivos.firstOrNull,
      aoAbrir: widget.aoAbrir,
      aoTentar: _tentar,
      rodape: const PainelDesempenho(),
      cabeca: widget.cabeca,
    );
  }
}

/// O desenho da aba (separado para os testes e os prints).
class EnvioVisual extends StatelessWidget {
  final List<LinhaEnvio> linhas;
  final SituacaoEnvio situacao;
  final String? motivo;
  final void Function(String vistoriaId)? aoAbrir;
  final void Function(SituacaoEnvio situacao)? aoTentar;
  final Widget? rodape;
  final List<Widget> cabeca;

  const EnvioVisual(
      {super.key, required this.linhas, required this.situacao, this.motivo, this.aoAbrir, this.aoTentar, this.rodape,
      this.cabeca = const []});

  @override
  Widget build(BuildContext context) {
    final total = linhas.fold<int>(0, (s, l) => s + l.total), ok = linhas.fold<int>(0, (s, l) => s + l.ok);
    final completo = situacao == SituacaoEnvio.completo;
    final parado = const {SituacaoEnvio.semInternet, SituacaoEnvio.semLogin, SituacaoEnvio.falha}.contains(situacao);
    final cor = completo ? CoresRenova.ok : (parado ? CoresRenova.aviso : CoresRenova.azul);
    final r = resumoEnvio(situacao, total: total, ok: ok);
    final fracao = completo ? 1.0 : (total == 0 ? 0.0 : (ok / total).clamp(0.0, 0.99));
    final abertas = [for (final l in linhas) if (!l.completa) l];
    final prontas = [for (final l in linhas) if (l.completa) l];
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.viewPaddingOf(context).bottom),
      children: [
        ...cabeca,
        Cartao(
          child: Row(children: [
            if (situacao != SituacaoEnvio.vazio) ...[
              SizedBox.square(
                dimension: 92,
                child: Stack(fit: StackFit.expand, children: [
                  CircularProgressIndicator(value: fracao, strokeWidth: 9, color: cor, backgroundColor: CoresRenova.linha),
                  Center(
                    child: completo
                        ? Icon(Icons.check_rounded, size: 40, color: cor)
                        : FittedBox(
                            child: Text('${(fracao * 100).floor()}%',
                                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: CoresRenova.tinta))),
                  ),
                ]),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.titulo,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: situacao == SituacaoEnvio.enviando || situacao == SituacaoEnvio.vazio ? CoresRenova.tinta : cor)),
                for (final t in r.linhas) Text(t, style: const TextStyle(fontSize: 14)),
                if (r.apoio.isNotEmpty)
                  Text(r.apoio, style: TextStyle(fontSize: 13, color: CoresRenova.apagado))
                else if (situacao == SituacaoEnvio.vazio)
                  Text('As fotos e os textos aparecem aqui enquanto sobem para o sistema.',
                      style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
              ]),
            ),
          ]),
        ),
        if (situacao == SituacaoEnvio.falha && motivo != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(motivo!, style: TextStyle(fontSize: 13, color: CoresRenova.pendente)),
          ),
        if (parado) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: aoTentar == null ? null : () => aoTentar!(situacao),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: Icon(situacao == SituacaoEnvio.semLogin ? Icons.login_rounded : Icons.refresh_rounded),
            label: Text(situacao == SituacaoEnvio.semLogin ? 'Entrar' : 'Tentar agora'),
          ),
        ],
        if (abertas.isNotEmpty) ...[
          const SizedBox(height: 18),
          Rotulo('${parado ? 'Esperando' : 'Subindo'} · ${abertas.length}'),
          for (final l in abertas) _linha(l, cor),
        ],
        if (prontas.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Rotulo('Já no sistema'),
          for (final l in prontas) _linha(l, CoresRenova.ok),
        ],
        if (rodape != null) ...[const SizedBox(height: 18), rodape!],
      ],
    );
  }

  Widget _linha(LinhaEnvio l, Color cor) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Cartao(
          aoTocar: aoAbrir == null || (l.completa && !l.emAndamento) ? null : () => aoAbrir!(l.id),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(l.endereco, style: const TextStyle(fontWeight: FontWeight.w700))),
              const SizedBox(width: 10),
              Text(l.completa ? (l.emAndamento ? 'Em dia' : 'Completa') : (l.ok < l.total ? '${l.porcento}%' : 'textos'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: cor)),
            ]),
            const SizedBox(height: 2),
            Text(l.detalhe, style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            if (!l.completa) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    value: l.porcento / 100, minHeight: 7, color: cor, backgroundColor: CoresRenova.linha),
              ),
            ],
          ]),
        ),
      );
}

/// A aba Envio como tela cheia: é para onde o app vai ao finalizar a vistoria.
class EnvioPage extends StatelessWidget {
  final Banco banco;
  final void Function(String vistoriaId)? aoAbrir;

  const EnvioPage({super.key, required this.banco, this.aoAbrir});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Envio')),
        body: SafeArea(child: AbaEnvio(banco: banco, aoAbrir: aoAbrir)),
      );
}
