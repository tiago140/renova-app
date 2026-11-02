// Saída × entrada pelos campos estruturados (Tiago, 02/11/2026): peças que faltam,
// lâmpadas queimadas a mais, estado pior, marca ou tipo trocado e a área revestida
// viram apontamento no padrão da saída: "[motivo], [reparo]."
import 'componentes.dart';
import 'fichas.dart' show quantificar, pluralizar;
import 'redator.dart' show porExtenso;
import 'reparos.dart' show reparoParaTexto;

/// Como a peça está na saída (o vistoriador confere a da entrada).
class PecaNaSaida {
  final Componente entrada;
  final int presentes;
  final int queimadas;
  final String estado;
  final String marca;

  const PecaNaSaida(this.entrada, {required this.presentes, this.queimadas = 0, this.estado = '', this.marca = ''});

  /// Ponto de partida: tudo igual à entrada.
  factory PecaNaSaida.igual(Componente c) =>
      PecaNaSaida(c, presentes: c.quantidade, queimadas: c.queimadas, estado: c.conservacao, marca: c.marca);

  PecaNaSaida com({int? presentes, int? queimadas, String? estado, String? marca}) => PecaNaSaida(entrada,
      presentes: presentes ?? this.presentes,
      queimadas: queimadas ?? this.queimadas,
      estado: estado ?? this.estado,
      marca: marca ?? this.marca);
}

const _ordemEstado = ['novo', 'em bom estado', 'com desgastes', 'danificado'];
const _ordemRejunte = ['novo', 'em bom estado', 'com desgastes', 'escurecido', 'faltando'];

int _pos(List<String> ordem, String v) => ordem.indexOf(v.trim().toLowerCase());

/// Só pior conta (de "em bom estado" para "com desgastes" ou "danificado").
bool piorou(String antes, String depois, {List<String> ordem = _ordemEstado}) {
  final a = _pos(ordem, antes), d = _pos(ordem, depois);
  return a >= 0 && d > a;
}

String _maiuscula(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _apontamento(String motivo, String nomeItem) {
  final reparo = reparoParaTexto(motivo, nomeItem);
  return '${_maiuscula(motivo)}, ${reparo[0].toLowerCase()}${reparo.substring(1)}.';
}

/// Apontamentos das peças: um por diferença, já com o reparo.
List<String> apontamentosDasPecas(List<PecaNaSaida> pecas, {String nomeItem = ''}) {
  final saida = <String>[];
  for (final p in pecas) {
    final c = p.entrada;
    final nome = c.nome;
    final falta = c.quantidade - p.presentes;
    if (falta > 0) {
      saida.add('${_maiuscula(falta == 1 ? nome : quantificar(falta, nome))} faltando '
          '(na entrada: ${quantificar(c.quantidade, nome)}), fazer substituição.');
    }
    final aMais = p.queimadas - c.queimadas;
    if (aMais > 0) {
      final l = aMais == 1 ? 'uma lâmpada queimada' : '${porExtenso(aMais, feminino: true)} lâmpadas queimadas';
      saida.add('${_maiuscula('$nome com $l a mais que na entrada')}, trocar a lâmpada.');
    }
    if (piorou(c.conservacao, p.estado)) {
      final n = c.quantidade > 1 ? pluralizar(nome) : nome;
      saida.add(_apontamento('$n ${concordarProblema(p.estado, nome, c.quantidade)} (na entrada: ${c.conservacao})', nomeItem));
    }
    if (c.marca.isNotEmpty && p.marca.trim().toLowerCase() != c.marca.toLowerCase()) {
      final agora = p.marca.trim().isEmpty ? 'sem a marca' : 'agora ${p.marca.trim()}';
      saida.add('${_maiuscula(nome)} trocado: na entrada ${c.marca}, $agora, fazer substituição pelo original.');
    }
  }
  return saida;
}

/// Área revestida da parede: estado e rejunte piores que na entrada.
List<String> apontamentosDoRevestimento(Map<String, Object?> entrada,
    {String estado = '', String rejunte = '', String nomeItem = 'Paredes'}) {
  final onde = '${entrada['rev_onde'] ?? ''}'.trim();
  if (onde.isEmpty) return const [];
  final material = '${entrada['rev_material'] ?? 'revestimento'}'.trim();
  final saida = <String>[];
  final eEstado = '${entrada['rev_estado'] ?? ''}'.trim();
  if (piorou(eEstado, estado)) {
    saida.add(_apontamento('$material ($onde) ${concordarProblema(estado, material, 1)} (na entrada: $eEstado)', nomeItem));
  }
  final eRejunte = '${entrada['rev_rejunte'] ?? ''}'.trim();
  if (piorou(eRejunte, rejunte, ordem: _ordemRejunte)) {
    saida.add('Rejunte da $material ($onde) $rejunte (na entrada: $eRejunte), refazer o rejunte.');
  }
  return saida;
}
