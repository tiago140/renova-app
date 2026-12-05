import 'coerencia.dart';
import 'conferencia.dart';
import 'fichas.dart';
import 'modelos.dart';

enum Falta { texto, foto, itens, fotoDoTexto, textoDaFoto, cantos, naoVerificado, alteracaoSemFoto, coerencia, livre }

class Pendencia {
  final Ambiente ambiente;
  final Item? item;
  final Falta falta;

  /// O que falta, quando é um elemento específico ("Tomada", "Defeito: mancha").
  final String detalhe;

  const Pendencia(this.ambiente, this.item, this.falta, [this.detalhe = '']);

  /// Nenhuma pendência impede de concluir (o vistoriador nunca fica travado;
  /// a revisão no painel confere a qualidade). Isto só destaca a cor: texto,
  /// ambiente vazio e fotos × texto em vermelho; sem foto e cantos em laranja.
  bool get importante => falta != Falta.foto && falta != Falta.cantos && falta != Falta.coerencia;

  String get descricao => switch (falta) {
        Falta.texto => '${ambiente.titulo} › ${item!.nome}: sem descrição',
        Falta.foto => '${ambiente.titulo} › ${item!.nome}: sem foto',
        Falta.itens => '${ambiente.titulo}: nenhum item',
        Falta.fotoDoTexto => '${ambiente.titulo} › ${item!.nome}: texto cita "$detalhe", falta a foto',
        Falta.textoDaFoto => '${ambiente.titulo} › ${item!.nome}: foto de "$detalhe" não está no texto',
        Falta.cantos => '${ambiente.titulo} › ${item!.nome}: fotos em X incompletas ($detalhe)',
        Falta.naoVerificado => '${ambiente.titulo} › ${item!.nome}: não verificado na saída',
        Falta.alteracaoSemFoto => '${ambiente.titulo} › ${item!.nome}: alteração sem foto',
        Falta.coerencia => '${ambiente.titulo} › ${item!.nome}: $detalhe',
        Falta.livre => detalhe,
      };
}

/// Validação antes de concluir: todo item com texto e foto, fotos batendo com
/// o texto, nenhum ambiente vazio. Com [fichas], também a coerência das escolhas
/// (sem estado, "novo" com defeito, ponto de luz sem lâmpada…).
List<Pendencia> pendencias(List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente,
    Map<String, List<String?>> marcacoesPorItem, {Fichas? fichas, String garantia = ''}) {
  final lista = <Pendencia>[];
  for (final a in ambientes) {
    final itens = itensPorAmbiente[a.id] ?? const [];
    if (itens.isEmpty) lista.add(Pendencia(a, null, Falta.itens));
    for (final i in itens) {
      final marcacoes = marcacoesPorItem[i.id] ?? const <String?>[];
      if (!i.temTexto) lista.add(Pendencia(a, i, Falta.texto));
      if (marcacoes.isEmpty) {
        lista.add(Pendencia(a, i, Falta.foto));
      }
      final c = conferir(texto: i.descricao, marcacoes: marcacoes, exigeCantos: i.cantos);
      for (final f in c.faltamFotos) {
        lista.add(Pendencia(a, i, Falta.fotoDoTexto, f));
      }
      for (final f in c.faltaNoTexto) {
        lista.add(Pendencia(a, i, Falta.textoDaFoto, f));
      }
      if (marcacoes.isNotEmpty && !c.cantosCompletos) {
        lista.add(Pendencia(a, i, Falta.cantos, '${c.cantosFeitos}/$cantosPorItem'));
      }
      final proibida = palavraProibidaNaGarantia(i.descricao, garantia);
      if (proibida != null) {
        lista.add(Pendencia(a, i, Falta.coerencia,
            'garantia ${nomeDaGarantia(garantia)} pede tudo novo: o texto diz "$proibida". Confirme se é dano real ou troque'));
      }
      if (fichas != null) {
        for (final aviso in coerenciaDoItem(i, fichas, garantia: garantia)) {
          lista.add(Pendencia(a, i, Falta.coerencia, aviso));
        }
      }
    }
  }
  return lista;
}

/// Saída: todo item verificado (sem alteração ou alteração descrita), toda
/// alteração com foto. [extras] = avisos gerais (chaves, medidores).
List<Pendencia> pendenciasSaida(List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente,
    Map<String, List<String?>> marcacoesPorItem) {
  final lista = <Pendencia>[];
  for (final a in ambientes) {
    for (final i in itensPorAmbiente[a.id] ?? const <Item>[]) {
      if (!i.verificado) {
        lista.add(Pendencia(a, i, i.alterado ? Falta.texto : Falta.naoVerificado));
      } else if (i.alterado && (marcacoesPorItem[i.id] ?? const []).isEmpty) {
        lista.add(Pendencia(a, i, Falta.alteracaoSemFoto));
      }
    }
  }
  return lista;
}

/// Puro: os três medidores (energia, água e gás) estão marcados como "não
/// possui". Acontece (terreno, sala sem medição própria), mas é raro: num
/// apartamento saiu assim por engano (Tiago, 11/11/2026). Na entrada e na
/// saída o app pede uma confirmação antes de concluir.
bool todosMedidoresNaoPossui(List<Medidor> medidores) =>
    TipoMedidor.values.every((t) => medidores.any((m) => m.tipo == t && m.naoPossui));

/// Revistoria: itens aprovados sem nenhuma foto (o reparo feito precisa
/// aparecer no laudo). Só aviso: o vistoriador pode concluir assim mesmo.
List<(Ambiente, Item)> aprovadosSemFoto(List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente,
        Map<String, List<String?>> marcacoesPorItem) =>
    [
      for (final a in ambientes)
        for (final i in itensPorAmbiente[a.id] ?? const <Item>[])
          if (i.situacao == 'aprovado' && (marcacoesPorItem[i.id] ?? const <String?>[]).isEmpty) (a, i),
    ];

/// Puro: nome de ambiente com menos de 3 letras (números, espaços e pontuação
/// não contam): quase sempre é nome pela metade ("Ha" em vez de "Hall"). A
/// sigla "WC" vale. O app pede confirmação antes de criar o ambiente.
bool nomeDeAmbienteCurto(String nome) {
  final letras = RegExp(r'\p{L}', unicode: true).allMatches(nome).map((m) => m[0]!).join();
  return letras.length < 3 && letras.toUpperCase() != 'WC';
}

/// Fotos da galeria a importar depois de usar a câmera do próprio celular:
/// só as tiradas desde a saída do app (com 2 s de folga) e ainda não importadas.
List<T> selecionarParaImportar<T>(
  Iterable<T> fotos, {
  required DateTime desde,
  required DateTime Function(T) criadaEm,
  required String Function(T) id,
  required Set<String> jaImportadas,
}) {
  final limite = desde.subtract(const Duration(seconds: 2));
  return fotos.where((f) => !criadaEm(f).isBefore(limite) && !jaImportadas.contains(id(f))).toList()
    ..sort((a, b) => criadaEm(a).compareTo(criadaEm(b)));
}
