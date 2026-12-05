// "Descrever com a Nova" em lote (04/12/2026, pedido do Tiago): o vistoriador tira as fotos,
// deixa o texto em branco e a Nova escreve todos os itens de uma vez (ambiente ou vistoria
// inteira), no modelo econômico. Ele confere item a item: cada texto escrito assim abre com a
// faixa "Escrito pela Nova" (Conferi / Apagar). A revisão de texto do servidor (painel-ia,
// nível 1) pula esses itens, porque a Nova já escreveu olhando as fotos.
import 'dart:async';

import 'package:flutter/material.dart';

import '../dados/copiloto_regras.dart';
import '../dados/ia_remota.dart';
import '../dados/preferencias.dart';
import '../dados/sincronizacao.dart';
import '../dominio/coerencia.dart';
import '../dominio/componentes.dart';
import '../dominio/fichas.dart';
import '../dominio/modelos.dart';
import '../dominio/redator.dart';
import '../dominio/reparos.dart';
import '../main.dart';
import '../tema.dart';

/// Texto que a Nova escreveu pelas fotos e o vistoriador ainda não conferiu (vazio = conferido ou não veio da Nova).
String textoEscritoPelaNova(String itemId) => Preferencias.instancia.lerTexto('nova.escreveu.$itemId') ?? '';
void marcarConferidoPelaPessoa(String itemId) => Preferencias.instancia.gravarTexto('nova.escreveu.$itemId', '');

/// O lote só vale onde o texto é descrição (entrada e constatação); na saída o texto compara com a entrada.
bool loteDescreverVale(TipoVistoria t) => t == TipoVistoria.entrada || t == TipoVistoria.constatacao;

/// Itens que a Nova pode escrever: texto em branco e ao menos uma foto.
Future<List<Item>> itensParaDescrever(Servicos s, String vistoriaId, Iterable<Item> itens) async {
  final fotos = await s.banco.fotosPorItem(vistoriaId);
  return [for (final i in itens) if (i.descricao.trim().isEmpty && (fotos[i.id] ?? 0) > 0) i];
}

/// A Nova escreve um item pelas fotos. Devolve o texto gravado, ou nulo (sem foto, item mudou, erro).
Future<String?> descreverItemPelaNova(Servicos s, Item item,
    {required String ambiente, required String tipoVistoria, String agendaId = '', String garantia = ''}) async {
  final banco = s.banco;
  final todas = (await banco.fotosDoItem(item.id)).where((f) => !f.ehVideo).toList();
  final visiveis = todas.where((f) => !f.repetidaEscondida).toList()
    ..sort((a, b) => (b.marcacao != null ? 1 : 0) - (a.marcacao != null ? 1 : 0));
  if (visiveis.isEmpty) return null;
  final caminhos = <String>[];
  final legendas = <String>[];
  for (final f in visiveis.take(IaRemota.maxFotosDescrever)) {
    final arq = await Sincronizacao.instancia.garantirArquivo(f);
    if (arq == null) continue;
    caminhos.add(arq.path);
    legendas.add(f.marcacao ?? '');
  }
  if (caminhos.isEmpty) return null;
  final ficha = s.fichas.fichaPara(item.nome);
  var respostas = respostasDeJson(item.ficha);
  IaRemota.agendaAtual = agendaId;
  IaRemota.garantiaAtual = garantia;
  final r = await IaRemota.descrever(
    tipoVistoria: tipoVistoria,
    ambiente: ambiente,
    item: item.nome,
    quantidade: item.quantidade,
    material: item.material,
    pintura: item.pintura,
    cor: item.cor,
    estado: item.estado,
    ficha: respostas.isEmpty ? null : respostas,
    fichaId: ficha.id,
    camposEsperados: [
      for (final c in ficha.campos)
        if (!ehCampoDeComponentes(ficha, c) && !c.legado) c.rotulo,
      if (ficha.checklist.isNotEmpty) 'Cada componente do checklist, com quantidade, estado e problema',
      'Componentes com quantidade, material e estado',
    ],
    fotos: caminhos,
    legendas: legendas,
    lado: IaRemota.ladoMaior,
  );
  final texto = (r.padraoProprio ? r.texto : const Redator().corrigir(r.texto).texto).trim();
  if (texto.isEmpty) return null;
  // O vistoriador pode ter escrito no item enquanto a Nova trabalhava: o texto dele ganha.
  final atual = (await banco.itens(item.ambienteId)).where((i) => i.id == item.id).firstOrNull;
  if (atual == null || atual.descricao.trim().isNotEmpty) return null;
  if (r.defeitos.isNotEmpty) {
    respostas = guardarDefeitosIa(respostasDeJson(atual.ficha), [for (final d in r.defeitos) (descricao: d.descricao, reparo: d.reparo)]);
    respostas = semNovoComDefeito(respostas, temDefeito: true).respostas;
  }
  await banco.salvarItem(atual.copyWith(descricao: texto, ficha: r.defeitos.isEmpty ? null : respostasParaJson(respostas)));
  Preferencias.instancia.gravarTexto('nova.escreveu.${item.id}', texto);
  // Mesma marca da conferência foto × texto (conferirItemComFotos): a revisão antes de enviar e o
  // servidor não pagam de novo para revisar um texto que a Nova acabou de escrever olhando as fotos.
  final paraHash = todas.take(IaRemota.maxFotosCorrigir).toList();
  final anterior = await banco.copiloto(item.id);
  await banco.salvarCopiloto(item.id, {
    ...?anterior,
    'versao': anterior?['versao'] ?? 2,
    'revisao_entrada': {
      'em': DateTime.now().toUtc().toIso8601String(),
      'hash': hashRevisaoItem(
        textoEntrada: '',
        textoSaida: texto,
        situacao: 'entrada',
        fotosSaida: [for (final f in paraHash) f.id],
        fotosEntrada: const [],
      ),
      'texto': texto,
      'fotos_ia': [for (final f in visiveis.take(IaRemota.maxFotosDescrever)) f.id],
      'avisos': r.avisos,
      'propostas': const [],
      'origem': 'descrever',
    },
  });
  return texto;
}

/// Tela de progresso do lote. Devolve quantos itens a Nova escreveu.
Future<int> descreverEmLote(BuildContext context, Servicos s,
    {required Vistoria vistoria, required List<(String ambiente, Item item)> alvos}) async {
  if (alvos.isEmpty) return 0;
  final r = await showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _LoteDialogo(servicos: s, vistoria: vistoria, alvos: alvos),
  );
  return r ?? 0;
}

class _LoteDialogo extends StatefulWidget {
  final Servicos servicos;
  final Vistoria vistoria;
  final List<(String, Item)> alvos;
  const _LoteDialogo({required this.servicos, required this.vistoria, required this.alvos});

  @override
  State<_LoteDialogo> createState() => _LoteDialogoState();
}

class _LoteDialogoState extends State<_LoteDialogo> {
  int _feitos = 0;
  int _escritos = 0;
  final _falhas = <String>[];
  bool _parar = false;
  bool _fim = false;

  @override
  void initState() {
    super.initState();
    unawaited(_rodar());
  }

  Future<void> _rodar() async {
    var proximo = 0;
    // Três de cada vez: rápido sem estourar o limite por pessoa do servidor.
    Future<void> trabalhador() async {
      while (!_parar && proximo < widget.alvos.length) {
        final (amb, item) = widget.alvos[proximo++];
        try {
          final t = await descreverItemPelaNova(widget.servicos, item,
              ambiente: amb, tipoVistoria: widget.vistoria.tipo.name, agendaId: widget.vistoria.agendaId ?? '', garantia: widget.vistoria.garantia);
          if (t != null) _escritos++;
        } on ErroIa catch (e) {
          _falhas.add('${item.nome}: $e');
        } catch (_) {
          _falhas.add(item.nome);
        }
        if (mounted) setState(() => _feitos++);
      }
    }

    await Future.wait([for (var k = 0; k < 3; k++) trabalhador()]);
    if (mounted) setState(() => _fim = true);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.alvos.length;
    return AlertDialog(
      icon: Icon(Icons.auto_awesome_rounded, color: CoresRenova.azul, size: 36),
      title: Text(_fim ? 'A Nova terminou' : 'A Nova está escrevendo'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!_fim) ...[
          LinearProgressIndicator(value: total == 0 ? null : _feitos / total),
          const SizedBox(height: 10),
          Text('$_feitos de $total itens'),
        ] else ...[
          Text('$_escritos ${_escritos == 1 ? 'item escrito' : 'itens escritos'} pelas fotos.'),
          const SizedBox(height: 8),
          Text('Confira cada um: o item abre com a faixa "Escrito pela Nova". Toque em Conferi ou corrija o texto.',
              style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
          if (_falhas.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Ficaram em branco (${_falhas.length}): ${_falhas.take(4).join('; ')}${_falhas.length > 4 ? '…' : ''}',
                style: TextStyle(color: CoresRenova.aviso, fontSize: 12.5)),
          ],
        ],
      ]),
      actions: [
        if (!_fim)
          TextButton(
            onPressed: _parar ? null : () => setState(() => _parar = true),
            child: Text(_parar ? 'Parando…' : 'Parar'),
          )
        else
          FilledButton(onPressed: () => Navigator.pop(context, _escritos), child: const Text('OK')),
      ],
    );
  }
}
