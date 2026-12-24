import 'catalogo.dart' show semAcento;
import 'modelos.dart';
import 'revisao.dart';

/// Onde cada vistoria DO CELULAR aparece (Tiago, 24/12/2026: a finalizada sai da lista do Início e vai para o Envio).
/// Regra que não se quebra: a que ainda não subiu por inteiro nunca fica fora de todas as listas.
class ArrumacaoInicio {
  /// O escritório pediu ajuste: sempre no topo.
  final List<Vistoria> ajustes;

  /// Em andamento: a primeira vira o cartão grande.
  final List<Vistoria> andamento;

  /// Ainda não começadas que não estão na agenda (criadas no app, ou tiradas da agenda do painel).
  final List<Vistoria> foraDaAgenda;

  /// Finalizadas que ainda não estão inteiras no sistema: ficam na aba Envio, e o Início diz quantas são.
  final List<Vistoria> subindo;

  const ArrumacaoInicio(
      {this.ajustes = const [], this.andamento = const [], this.foraDaAgenda = const [], this.subindo = const []});
}

ArrumacaoInicio arrumarInicio(
  Iterable<Vistoria> vistorias, {
  required Set<String> naAgenda,
  required bool Function(Vistoria v) pedeAjuste,
  required bool Function(Vistoria v) inteiraNoSistema,
  String busca = '',
}) {
  final b = semAcento(busca.trim());
  final ajustes = <Vistoria>[], andamento = <Vistoria>[], fora = <Vistoria>[], subindo = <Vistoria>[];
  for (final v in [...vistorias]..sort((a, b) => a.agendadaPara.compareTo(b.agendadaPara))) {
    if (b.isNotEmpty && !semAcento(v.endereco).contains(b)) continue;
    if (concluidaNoApp(v)) {
      if (pedeAjuste(v)) {
        ajustes.add(v);
      } else if (!inteiraNoSistema(v)) {
        subindo.add(v);
      }
    } else if (v.status == StatusVistoria.emAndamento) {
      andamento.add(v);
    } else if (!naAgenda.contains(v.agendaId)) {
      fora.add(v);
    }
  }
  return ArrumacaoInicio(ajustes: ajustes, andamento: andamento, foraDaAgenda: fora, subindo: subindo);
}

/// Itens prontos da vistoria (a barra do cartão grande): na saída, comparado; nas outras, descrito.
({int prontos, int total}) contarProntos(Iterable<Item> itens, {required bool saida}) {
  var prontos = 0, total = 0;
  for (final i in itens) {
    total++;
    if (saida ? i.verificado : i.temTexto) prontos++;
  }
  return (prontos: prontos, total: total);
}

String contagemDeItens(({int prontos, int total}) c) =>
    c.total == 0 ? 'sem ambientes ainda' : '${c.prontos} de ${c.total} ${c.total == 1 ? 'item pronto' : 'itens prontos'}';
