import 'package:flutter/material.dart';

import '../dados/preferencias.dart';
import '../dominio/fechamento.dart';
import '../dominio/modelos.dart';
import '../tema.dart';
import 'ui.dart';

/// "Revisão geral": o vistoriador passa os olhos em TODA a vistoria antes de enviar.
/// Cada ambiente mostra seus itens com o início do texto, quantas fotos têm e o que falta.
/// Toque num item para ajustar (a tela volta atualizada). Nada trava o envio.
class RevisaoGeral {
  RevisaoGeral._();

  static String _chave(String vistoriaId) => 'revisao_geral.feita.$vistoriaId';

  static bool feita(String vistoriaId) => Preferencias.instancia.lerBool(_chave(vistoriaId));

  static void marcar(String vistoriaId, bool feita) => Preferencias.instancia.gravarBool(_chave(vistoriaId), feita);
}

class RevisaoGeralPage extends StatelessWidget {
  final Vistoria vistoria;
  final List<Ambiente> ambientes;
  final Map<String, List<Item>> itens;
  final Map<String, List<String?>> marcacoes;
  final List<Pendencia> pendencias;
  final bool saida;

  const RevisaoGeralPage({
    super.key,
    required this.vistoria,
    required this.ambientes,
    required this.itens,
    required this.marcacoes,
    required this.pendencias,
    required this.saida,
  });

  @override
  Widget build(BuildContext context) {
    final total = [for (final a in ambientes) ...?itens[a.id]];
    final faltas = <String, List<Pendencia>>{};
    for (final p in pendencias) {
      if (p.item != null) faltas.putIfAbsent(p.item!.id, () => []).add(p);
    }
    final semFoto = total.where((i) => (marcacoes[i.id] ?? const []).isEmpty).length;
    final comPendencia = faltas.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Revisão geral')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Cartao(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ambientes.length} ambientes · ${total.length} itens',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                comPendencia == 0 && semFoto == 0
                    ? 'Tudo com texto e foto. Dê uma última olhada abaixo antes de enviar.'
                    : '$comPendencia ${comPendencia == 1 ? 'item com ponto a conferir' : 'itens com pontos a conferir'}'
                        '${semFoto > 0 ? ' · $semFoto sem foto' : ''}.',
                style: TextStyle(fontSize: 13, color: comPendencia == 0 && semFoto == 0 ? CoresRenova.ok : CoresRenova.aviso),
              ),
              const SizedBox(height: 4),
              Text('Toque num item para abrir e ajustar. Nada aqui trava o envio.',
                  style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
            ]),
          ),
          const SizedBox(height: 10),
          for (final a in ambientes) _ambiente(context, a, faltas),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: () {
              RevisaoGeral.marcar(vistoria.id, true);
              Navigator.pop(context);
            },
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: const Icon(Icons.fact_check_rounded),
            label: const Text('Revisei tudo'),
          ),
        ),
      ),
    );
  }

  Widget _ambiente(BuildContext context, Ambiente a, Map<String, List<Pendencia>> faltas) {
    final lista = itens[a.id] ?? const <Item>[];
    final problemas = lista.where((i) => faltas.containsKey(i.id)).length;
    final vazio = lista.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Cartao(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: problemas > 0 || vazio,
            leading: Icon(
              problemas > 0 || vazio ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: problemas > 0 || vazio ? CoresRenova.aviso : CoresRenova.ok,
            ),
            title: Text(a.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(vazio ? 'Nenhum item' : '${lista.length} itens${problemas > 0 ? ' · $problemas a conferir' : ''}',
                style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            children: [for (final i in lista) _item(context, a, i, faltas[i.id] ?? const [])],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, Ambiente a, Item i, List<Pendencia> faltas) {
    final fotos = (marcacoes[i.id] ?? const []).length;
    final texto = saida && i.situacao == 'igual' && !i.temTexto ? 'Sem alteração' : i.descricao.trim();
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.only(left: i.subitem || i.paiId != null ? 36 : 16, right: 12),
      onTap: () => Navigator.pop<(Ambiente, Item)>(context, (a, i)),
      title: Text(i.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          texto.isEmpty ? 'Sem descrição' : texto,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: texto.isEmpty ? CoresRenova.pendente : null),
        ),
        const SizedBox(height: 2),
        Wrap(spacing: 10, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.photo_camera_rounded, size: 13, color: fotos == 0 ? CoresRenova.aviso : CoresRenova.apagado),
            const SizedBox(width: 3),
            Text(fotos == 0 ? 'sem foto' : '$fotos', style: TextStyle(fontSize: 12, color: fotos == 0 ? CoresRenova.aviso : CoresRenova.apagado)),
          ]),
          for (final f in faltas.where((f) => f.falta != Falta.foto).take(2))
            Text(f.descricao.split(': ').last,
                style: TextStyle(fontSize: 12, color: f.importante ? CoresRenova.pendente : CoresRenova.aviso)),
        ]),
      ]),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}
