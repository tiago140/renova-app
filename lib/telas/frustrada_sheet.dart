import 'dart:io';

import 'package:flutter/material.dart';

import '../dados/agenda_remota.dart';
import '../dados/camera_sistema.dart';
import '../dados/localizacao.dart';
import '../dados/painel_remoto.dart';
import '../dados/visita_frustrada.dart';
import '../tema.dart';

/// "Visita frustrada": o vistoriador foi e a vistoria não aconteceu. Pede o motivo, uma foto
/// (da porta/local) e anota sozinho o GPS e a hora. Devolve o texto para avisar o vistoriador,
/// ou nulo se ele desistiu.
///
/// Vale da agenda (antes de iniciar) e de dentro da vistoria, antes dos medidores (Tiago,
/// 03/11/2026: "se não tem vistoria, não tem medidor").
/// Cancelar a vistoria (Tiago, 26/11/2026): depois que o vistoriador aceitou, só ele cancela, pelo app, com o
/// motivo. Diferente da visita frustrada (foi e não conseguiu entrar): aqui a vistoria não vai acontecer.
/// Devolve o texto para avisar, ou nulo se desistiu.
Future<String?> cancelarVistoriaPeloApp(BuildContext context, String agendaId, {String endereco = ''}) async {
  final motivo = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        icon: Icon(Icons.event_busy_rounded, color: CoresRenova.pendente, size: 36),
        title: const Text('Cancelar esta vistoria?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (endereco.isNotEmpty) Text(endereco, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Ela sai da agenda e a Renova e a imobiliária são avisadas. Se você foi e não conseguiu entrar, use '
              '"Visita frustrada".'),
          const SizedBox(height: 10),
          TextField(
            controller: motivo,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setS(() {}),
            decoration: const InputDecoration(labelText: 'Motivo (obrigatório)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CoresRenova.pendente),
            onPressed: motivo.text.trim().length < 3 ? null : () => Navigator.pop(ctx, true),
            child: const Text('Cancelar vistoria'),
          ),
        ],
      ),
    ),
  );
  final m = motivo.text.trim();
  motivo.dispose();
  if (ok != true) return null;
  try {
    await PainelRemoto.cancelarVistoria(agendaId, m);
    return 'Vistoria cancelada. A Renova e a imobiliária foram avisadas.';
  } on ErroPainel catch (e) {
    return e.mensagem;
  } catch (_) {
    return 'Sem internet: não deu para cancelar agora. Tente de novo com sinal.';
  }
}

Future<String?> registrarVisitaFrustrada(BuildContext context, AgendaItem a) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // O contexto da folha: o da tela de baixo pode já ter saído quando ela redesenha.
    builder: (folha) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(folha).viewInsets.bottom),
      child: SafeArea(top: false, child: _FolhaFrustrada(a: a)),
    ),
  );
}

class _FolhaFrustrada extends StatefulWidget {
  final AgendaItem a;
  const _FolhaFrustrada({required this.a});

  @override
  State<_FolhaFrustrada> createState() => _FolhaFrustradaState();
}

class _FolhaFrustradaState extends State<_FolhaFrustrada> {
  String? _motivo;
  String? _foto;
  final _obs = TextEditingController();
  bool _enviando = false;
  String? _erro;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<void> _tirarFoto() async {
    try {
      final f = await CameraSistema.tirar();
      if (f != null && mounted) setState(() => _foto = f);
    } on CameraSistemaIndisponivel catch (e) {
      if (mounted) setState(() => _erro = e.motivo);
    }
  }

  Future<bool> _semLocalizacao(String motivo) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sem localização'),
        content: Text('$motivo\n\nSem o local, a Renova não consegue provar que você esteve no endereço. Registrar mesmo assim?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Tentar de novo')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Registrar assim mesmo')),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _registrar() async {
    if (!podeRegistrarFrustrada(motivo: _motivo, foto: _foto)) return;
    setState(() {
      _enviando = true;
      _erro = null;
    });
    double? lat, lng;
    try {
      final p = await posicaoAtual();
      lat = p.latitude;
      lng = p.longitude;
    } on ErroLocalizacao catch (e) {
      if (!await _semLocalizacao(e.mensagem)) {
        if (mounted) setState(() => _enviando = false);
        return;
      }
    } catch (_) {
      if (!await _semLocalizacao('Não consegui ler o GPS agora.')) {
        if (mounted) setState(() => _enviando = false);
        return;
      }
    }
    try {
      final enviada = await VisitaFrustradaApp.registrar(
        agendaId: widget.a.id,
        inicio: widget.a.inicio,
        motivo: _motivo!,
        obs: _obs.text.trim(),
        fotoTemporaria: _foto!,
        lat: lat,
        lng: lng,
      );
      if (!mounted) return;
      Navigator.pop(
          context,
          enviada
              ? 'Visita frustrada registrada: a Renova já recebeu a foto, o local e o horário.'
              : 'Sem internet: a visita frustrada ficou guardada e será enviada quando conectar.');
    } on ErroPainel catch (e) {
      if (mounted) {
        setState(() {
          _enviando = false;
          _erro = e.mensagem;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = podeRegistrarFrustrada(motivo: _motivo, foto: _foto);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Text('Visita frustrada', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(widget.a.endereco, style: TextStyle(color: CoresRenova.apagado)),
          const SizedBox(height: 4),
          Text('A visita é cobrada. A foto, o local (GPS) e a hora ficam registrados como prova.',
              style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _motivo,
            onChanged: (v) => setState(() => _motivo = v),
            child: Column(children: [
              for (final e in motivosFrustrada.entries) RadioListTile<String>(value: e.key, title: Text(e.value), contentPadding: EdgeInsets.zero),
            ]),
          ),
          TextField(
            controller: _obs,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Observação (opcional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          if (_foto != null) ...[
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(_foto!), height: 160, width: double.infinity, fit: BoxFit.cover)),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: _enviando ? null : _tirarFoto,
            icon: const Icon(Icons.photo_camera_rounded),
            label: Text(_foto == null ? 'Tirar foto da porta/local (obrigatória)' : 'Tirar outra foto'),
          ),
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(_erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: ok && !_enviando ? _registrar : null,
            icon: _enviando
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.report_gmailerrorred_rounded),
            label: const Text('Registrar visita frustrada'),
          ),
        ]),
      ),
    );
  }
}
