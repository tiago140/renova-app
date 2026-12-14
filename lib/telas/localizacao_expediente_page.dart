import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../dados/banco.dart';
import '../dados/preferencias.dart';
import '../dados/rastreio.dart';
import '../dominio/jornada.dart';
import '../tema.dart';
import 'ui.dart';

/// Explica, antes do pedido do sistema, por que o app quer a localização
/// "o tempo todo" — e que é só no expediente (LGPD). Aparece uma vez, no
/// primeiro expediente ([mostrarExplicacaoSePreciso]), e depois pelo Perfil
/// ("Localização no expediente" › Corrigir). Recusou: segue com o app aberto ou minimizado.
class LocalizacaoExpedientePage extends StatefulWidget {
  /// Pede a permissão (padrão: [Rastreio.pedirPermissaoFundo]); trocado nos testes.
  final Future<EstadoLocalizacao> Function()? aoPermitir;

  const LocalizacaoExpedientePage({super.key, this.aoPermitir});

  @override
  State<LocalizacaoExpedientePage> createState() => _LocalizacaoExpedientePageState();
}

/// Abre a explicação se é o primeiro expediente e ainda não está ativa (Android).
Future<void> mostrarExplicacaoSePreciso(BuildContext context, Banco banco) async {
  if (kIsWeb || !Platform.isAndroid) return;
  final expediente = emExpediente(await banco.vistorias(), DateTime.now());
  final estado = await Rastreio.lerEstadoLocalizacao();
  final jaMostrada = Preferencias.instancia.lerBool(Rastreio.chaveExplicacaoMostrada);
  if (!deveMostrarExplicacao(expediente: expediente, estado: estado, jaMostrada: jaMostrada)) return;
  Preferencias.instancia.gravarBool(Rastreio.chaveExplicacaoMostrada, true);
  if (!context.mounted) return;
  await abrirLocalizacaoExpediente(context);
}

Future<void> abrirLocalizacaoExpediente(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const LocalizacaoExpedientePage()),
    );

class _LocalizacaoExpedientePageState extends State<LocalizacaoExpedientePage> {
  bool _pedindo = false;

  Future<void> _continuar() async {
    setState(() => _pedindo = true);
    final pedir = widget.aoPermitir ?? Rastreio.instancia.pedirPermissaoFundo;
    final estado = await pedir();
    if (!mounted) return;
    setState(() => _pedindo = false);
    if (estado == EstadoLocalizacao.ativa) Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const Cabecalho(titulo: 'Localização no expediente', subtitulo: 'Leia antes de permitir'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: const [
                  _Destaque(),
                  SizedBox(height: 18),
                  Rotulo('Como funciona'),
                  _Ponto(Icons.schedule_rounded, 'Só no expediente',
                      'Da primeira vistoria começada no dia até a última concluída, entre 6h e 22h. '
                          'Fora disso nada é registrado (LGPD).'),
                  _Ponto(Icons.phone_android_rounded, 'Também com o app fechado',
                      'Com o celular no bolso, outro app aberto ou o Renova fechado, a posição e a '
                          'bateria continuam indo a cada 1 a 2 minutos.'),
                  _Ponto(Icons.notifications_none_rounded, 'Você sempre sabe',
                      'Enquanto compartilha, fica a notificação "$tituloNotificacaoExpediente". '
                          'Acabou o expediente, ela some.'),
                  _Ponto(Icons.battery_5_bar_rounded, 'Pouca bateria',
                      'Usa a localização econômica do celular e manda em lotes.'),
                  SizedBox(height: 18),
                  Rotulo('Na próxima tela'),
                  _TelaDoSistema(),
                ],
              ),
            ),
          ]),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton.icon(
                onPressed: _pedindo ? null : _continuar,
                icon: const Icon(Icons.share_location_rounded),
                label: const Text('Continuar'),
              ),
              TextButton(
                onPressed: _pedindo ? null : () => Navigator.maybePop(context),
                child: const Text('Agora não'),
              ),
            ]),
          ),
        ),
      );
}

class _Destaque extends StatelessWidget {
  const _Destaque();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [CoresRenova.marinho, CoresRenova.marinho2]),
          borderRadius: BorderRadius.circular(26),
        ),
        child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.share_location_rounded, color: CoresRenova.destaque, size: 40),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('O escritório acompanha o campo',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, height: 1.2)),
              SizedBox(height: 6),
              Text(
                'Para organizar a agenda, avisar o cliente e comprovar as vistorias. '
                'Para isso continuar com o app fechado, o celular precisa de "Permitir o tempo todo".',
                style: TextStyle(color: Color(0xFFC9D0EA), fontSize: 13, height: 1.35),
              ),
            ]),
          ),
        ]),
      );
}

class _Ponto extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String texto;

  const _Ponto(this.icone, this.titulo, this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(12)),
            child: Icon(icone, color: CoresRenova.realce, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: CoresRenova.tinta)),
              const SizedBox(height: 2),
              Text(texto, style: TextStyle(fontSize: 13, color: CoresRenova.apagado, height: 1.35)),
            ]),
          ),
        ]),
      );
}

/// Desenho da tela de permissão do Android, com a opção certa marcada.
class _TelaDoSistema extends StatelessWidget {
  const _TelaDoSistema();

  @override
  Widget build(BuildContext context) {
    Widget opcao(String texto, {bool certa = false}) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: certa ? CoresRenova.laranjaSuave : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: certa ? CoresRenova.laranja : CoresRenova.linha, width: certa ? 2 : 1),
          ),
          child: Row(children: [
            Icon(certa ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: certa ? CoresRenova.laranja : CoresRenova.apagado, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(texto,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: certa ? FontWeight.w700 : FontWeight.w500,
                      color: certa ? CoresRenova.tinta : CoresRenova.apagado)),
            ),
            if (certa) const Icon(Icons.touch_app_rounded, color: CoresRenova.laranja),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CoresRenova.painel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CoresRenova.linha),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Acesso à localização para este app',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: CoresRenova.tinta)),
        const SizedBox(height: 10),
        opcao('Permitir o tempo todo', certa: true),
        opcao('Permitir apenas durante o uso do app'),
        opcao('Perguntar sempre'),
        opcao('Não permitir'),
        const SizedBox(height: 6),
        Text(
          'O celular abre as configurações de localização do Renova: escolha "Permitir o tempo todo" '
          'e toque em voltar. Se escolher "durante o uso", o app continua funcionando e compartilha '
          'só com ele aberto ou minimizado.',
          style: TextStyle(fontSize: 13, color: CoresRenova.apagado, height: 1.35),
        ),
      ]),
    );
  }
}

/// Perfil: "Localização no expediente: Ativa / Ativa (com o app aberto ou minimizado) / Desligada",
/// o que está acontecendo agora, o aviso da LGPD e o botão Corrigir.
class CartaoLocalizacaoExpediente extends StatefulWidget {
  final Rastreio rastreio;
  final VoidCallback aoCorrigir;

  const CartaoLocalizacaoExpediente({super.key, required this.rastreio, required this.aoCorrigir});

  @override
  State<CartaoLocalizacaoExpediente> createState() => _CartaoLocalizacaoExpedienteState();
}

class _CartaoLocalizacaoExpedienteState extends State<CartaoLocalizacaoExpediente> {
  /// O aviso da LGPD é longo: fechado mostra 2 linhas e "Saiba mais" abre o texto todo.
  bool _aberto = false;

  Rastreio get rastreio => widget.rastreio;
  VoidCallback get aoCorrigir => widget.aoCorrigir;

  @override
  Widget build(BuildContext context) {
    final estado = rastreio.estado;
    final (icone, cor) = switch (estado) {
      EstadoLocalizacao.ativa => (Icons.share_location_rounded, CoresRenova.ok),
      EstadoLocalizacao.soAppAberto => (Icons.share_location_rounded, CoresRenova.ok),
      EstadoLocalizacao.desligada => (Icons.location_off_outlined, CoresRenova.pendente),
    };
    final ultimo = rastreio.ultimoEnvio;
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final agora = rastreio.compartilhando
        ? 'Agora: compartilhando${ultimo == null ? '' : ' (último envio às ${hm(ultimo)})'}.'
        : 'Agora: fora do expediente, nada é registrado.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icone, color: cor)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'Localização no expediente: '),
              TextSpan(text: rotuloEstadoLocalizacao(estado), style: TextStyle(color: cor, fontWeight: FontWeight.w800)),
            ]), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: CoresRenova.tinta)),
            const SizedBox(height: 4),
            Text('${detalheEstadoLocalizacao(estado)}\n$agora',
                style: TextStyle(fontSize: 13.5, color: CoresRenova.tinta, height: 1.35)),
            if (estado != EstadoLocalizacao.ativa)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.tonalIcon(
                  onPressed: aoCorrigir,
                  icon: const Icon(Icons.build_rounded, size: 18),
                  label: const Text('Corrigir'),
                ),
              ),
            const SizedBox(height: 8),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.topCenter,
              child: Text(avisoLocalizacaoExpediente,
                  maxLines: _aberto ? null : 2,
                  overflow: _aberto ? TextOverflow.visible : TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado, height: 1.35)),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _aberto = !_aberto),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.centerLeft,
                ),
                child: Text(_aberto ? 'Mostrar menos' : 'Saiba mais'),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
