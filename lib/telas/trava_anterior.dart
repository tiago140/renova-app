import 'package:flutter/material.dart';

import '../dados/equipe_vistoria.dart';
import '../dados/painel_remoto.dart';
import '../dados/preferencias.dart';
import '../dados/visita_frustrada.dart';
import '../dominio/modelos.dart';
import '../dominio/trava_conclusao.dart';
import '../main.dart';
import '../tema.dart';

const _chaveDesde = 'trava_anterior_desde';

/// A regra vale para as vistorias começadas depois que esta versão abriu pela primeira vez neste celular: as antigas,
/// que ficaram abertas (muitas já liberadas pelo escritório), não podem parar a equipe.
DateTime _desde() {
  final salvo = DateTime.tryParse(Preferencias.instancia.lerTexto(_chaveDesde) ?? '');
  if (salvo != null) return salvo;
  final agora = DateTime.now();
  Preferencias.instancia.gravarTexto(_chaveDesde, agora.toIso8601String());
  return agora;
}

/// Só começa a próxima com a anterior finalizada (Tiago, 22/12/2026). [v] já fotografada continua abrindo normalmente.
/// `pode` = abre; senão, `abrir` traz a vistoria a finalizar quando o vistoriador escolheu ir para ela. Só o
/// Tiago libera uma exceção, no agendamento. Erro do app nunca segura o vistoriador.
Future<({bool pode, String? abrir})> podeComecarProxima(BuildContext context, Servicos servicos, Vistoria v) async {
  const livre = (pode: true, abrir: null);
  if (!textoObrigatorio()) return livre;
  if (v.status != StatusVistoria.agendada && v.status != StatusVistoria.emAndamento) return livre;
  try {
    final desde = _desde();
    final banco = servicos.banco;
    if (await banco.totalFotos(v.id) > 0) return livre; // já começada: precisa terminar
    while (true) {
      final todas = await banco.vistorias();
      final fotos = {for (final x in todas) x.id: await banco.totalFotos(x.id)};
      final ignorar = <String>{};
      Vistoria? falta;
      while (true) {
        falta = vistoriaSemFinalizar(todas, fotos, alvo: v, desde: desde, ignorar: ignorar);
        if (falta == null) return livre;
        final id = falta.id;
        final equipe = await EquipeVistoria.daVistoria(banco, id);
        // Ninguém abriu o imóvel (visita frustrada registrada): não há o que finalizar.
        final entregue = VisitaFrustradaApp.marcadas.contains(falta.agendaId) ||
            equipe != null && equipe.souAjudante && (equipe.estado.partes[equipe.meuEmail]?.concluida ?? false);
        final situacao = entregue ? null : await PainelRemoto.situacoes([id]);
        if (!entregue && !(situacao ?? const []).any((s) => s.vistoriaId == id && s.liberadaEm != null)) break;
        ignorar.add(id);
      }
      if (v.agendaId != null && await PainelRemoto.proximaLiberada(v.agendaId!)) return livre;
      if (!context.mounted) return (pode: false, abrir: null);
      final saida = (falta.tipo == TipoVistoria.saida && !await banco.saidaLivre(falta.id)) || falta.tipo == TipoVistoria.revistoria;
      final sem = itensSemTexto(await banco.ambientes(falta.id), await banco.itensDaVistoria(falta.id), saida: saida).length;
      if (!context.mounted) return (pode: false, abrir: null);
      final endereco = falta.endereco;
      final acao = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.lock_rounded, color: CoresRenova.pendente, size: 40),
          title: const Text('Finalize a vistoria anterior'),
          content: Text('$endereco ainda não foi finalizada'
              '${sem == 0 ? ': falta concluir.' : ': ${sem == 1 ? 'falta 1 item' : 'faltam $sem itens'} sem texto e concluir.'}\n\n'
              'A próxima só começa depois disso. Precisa de uma exceção? Peça a liberação: só o Tiago libera.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'voltar'), child: const Text('Voltar')),
            if (v.agendaId != null)
              TextButton(onPressed: () => Navigator.pop(ctx, 'pedir'), child: const Text('Pedir liberação')),
            TextButton(onPressed: () => Navigator.pop(ctx, 'tentar'), child: const Text('Tentar de novo')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'abrir'), child: const Text('Finalizar a anterior')),
          ],
        ),
      );
      if (acao == 'pedir') {
        final ok = await PainelRemoto.pedirProxima(v.agendaId!, falta.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(ok
                  ? 'Pedido enviado ao Tiago. Quando ele liberar, toque em Tentar de novo.'
                  : 'Sem internet para pedir agora. Tente de novo com sinal.')));
        }
      }
      if ((acao == 'tentar' || acao == 'pedir') && context.mounted) continue;
      return (pode: false, abrir: acao == 'abrir' ? falta.id : null);
    }
  } catch (e) {
    debugPrint('podeComecarProxima: $e');
    return livre;
  }
}
