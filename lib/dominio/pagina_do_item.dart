/// Acha no PDF da vistoria inicial a página e o ponto do ambiente e do item. Mesma regra de
/// iphone-ios/src/dominio/paginaDoItem.ts. Mudou aqui, mude lá.
library;

const _de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
const _para = 'aaaaaeeeeiiiiooooouuuucn';

String _limpar(String t) {
  final b = StringBuffer();
  for (final c in t.toLowerCase().split('')) {
    final i = _de.indexOf(c);
    // Marca de acento solta (texto de PDF vem "a" + "´" separado): some.
    if (c.codeUnitAt(0) >= 0x300 && c.codeUnitAt(0) <= 0x36f) continue;
    b.write(i >= 0 ? _para[i] : c);
  }
  return ' ${b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim()} ';
}

final _numero = RegExp(r'^\d+$');

/// Nome sem plural simples: "paredes" acha "parede".
List<String> _raiz(String t) => [
      for (final p in _limpar(t).trim().split(' '))
        if (p.isNotEmpty && (!_numero.hasMatch(p) || p.length < 2)) p.length > 4 ? p.replaceFirst(RegExp(r's$'), '') : p
    ];

bool _tem(String pagina, List<String> nome) => nome.isNotEmpty && nome.every((p) => pagina.contains(' $p'));

/// `exato`: a página fala do ambiente e do item. Sem o item, vai para o ambiente; sem nenhum dos dois, null.
({int pagina, bool exato})? acharPagina(List<String> paginas, String ambiente, String item) {
  final p = [for (final t in paginas) _limpar(t)];
  final a = _raiz(ambiente), i = _raiz(item);
  final doAmb = [for (var k = 0; k < p.length; k++) if (_tem(p[k], a)) k];
  for (final k in doAmb) {
    if (_tem(p[k], i)) return (pagina: k + 1, exato: true);
  }
  // O ambiente começa numa página e o item vem na seguinte.
  for (final k in doAmb) {
    if (k + 1 < p.length && _tem(p[k + 1], i)) return (pagina: k + 2, exato: true);
  }
  return doAmb.isEmpty ? null : (pagina: doAmb.first + 1, exato: false);
}

/// Linha do PDF: página (1…), altura na página (0 = topo, 1 = fim) e texto.
typedef LinhaPdf = ({int p, double y, String t});
typedef PontoPdf = ({int pagina, double y, bool exato});

const _sinonimos = {
  'wc': 'banheiro',
  'bwc': 'banheiro',
  'toalete': 'banheiro',
  'sanitario': 'banheiro',
  'quarto': 'dormitorio',
  'dorm': 'dormitorio',
};
const _ligacao = {'de', 'do', 'da', 'e', 'com', 'o', 'a'};

List<String> _chave(String t) => [
      for (final p in _limpar(t).trim().split(' '))
        if (p.isNotEmpty)
          if (_sinonimos[p] ?? p case final w when !_ligacao.contains(w))
            _numero.hasMatch(w)
                ? '${int.tryParse(w) ?? w}'
                : w.length > 6
                    ? w.replaceFirst(RegExp(r'(es|s)$'), '')
                    : w.length > 4
                        ? w.replaceFirst(RegExp(r's$'), '')
                        : w
    ];

bool _contem(List<String> l, List<String> n) =>
    n.isNotEmpty && n.every((x) => _numero.hasMatch(x) ? l.contains(x) : l.any((w) => w.startsWith(x)));

/// A numeração da frente ("3.", "3 -") não conta.
String _semNumero(String t) => t.replaceFirst(RegExp(r'^\s*\d+(\.\d+)*\s*[.)\-–:]?\s+(?=\D)'), '').trim();

/// Título de ambiente: linha curta, sem ponto final.
bool _pareceTitulo(String t) {
  final x = _semNumero(t);
  return x.length >= 2 &&
      x.length <= 48 &&
      !RegExp(r'^[•\-–*·]').hasMatch(x) &&
      !RegExp(r'[.;,]$').hasMatch(x) &&
      x.split(RegExp(r'\s+')).length <= 6;
}

/// Palavras que abrem um ambiente: é onde termina a procura do item.
final _ambiente = RegExp(
    r'^(sala|cozinha|banheiro|lavabo|dormitorio|suite|sacada|varanda|terraco|hall|corredor|circulacao|lavanderia|area|'
    r'garagem|quintal|jardim|fachada|closet|escritorio|escada|escadaria|despensa|copa|edicula|deposito|churrasqueira|'
    r'piscina|loja|recepcao|mezanino|chave|medidor|frente|fundo)');

/// A linha do item dentro do ambiente, e não só a página (Tiago, 24/12/2026).
PontoPdf? acharPonto(List<LinhaPdf> linhas, String ambiente, String item) {
  final a = _chave(ambiente), i = _chave(item);
  if (a.isEmpty) return null;
  final titulos = <(int, List<String>)>[];
  for (var k = 0; k < linhas.length; k++) {
    if (!_pareceTitulo(linhas[k].t)) continue;
    final c = _chave(_semNumero(linhas[k].t));
    if (_contem(c, a)) titulos.add((k, c));
  }
  if (titulos.isEmpty) return null;
  // "Banheiro" não pode parar em "Banheiro da suíte": fica com o título mais curto.
  final sobra = titulos.map((x) => x.$2.length).reduce((x, y) => x < y ? x : y);
  PontoPdf? so;
  for (final (k, c0) in titulos) {
    if (c0.length != sobra) continue;
    so ??= (pagina: linhas[k].p, y: linhas[k].y, exato: false);
    if (i.isEmpty) return so;
    LinhaPdf? depois;
    for (var j = k + 1; j < linhas.length && linhas[j].p <= linhas[k].p + 3; j++) {
      final l = linhas[j];
      final c = _chave(_semNumero(l.t).replaceFirst(RegExp(r'^\S(?=\s)'), ''));
      // Começou outro ambiente.
      if (_pareceTitulo(l.t) && _ambiente.hasMatch(c.firstOrNull ?? '') && !_contem(c, i)) break;
      // A linha começa pelo item.
      if (_contem(c.take(i.length + 1).toList(), i)) return (pagina: l.p, y: l.y, exato: true);
      if (depois == null && _contem(c, i)) depois = l;
    }
    if (depois != null) return (pagina: depois.p, y: depois.y, exato: true);
  }
  return so;
}

/// Junta os pedaços de texto de uma página em linhas, de cima para baixo. [y] = altura do topo do pedaço, em pontos,
/// contada do topo da página; pedaços a menos de 4 pontos um do outro são a mesma linha.
List<LinhaPdf> juntarLinhas(int pagina, double altura, Iterable<({double x, double y, String t})> pedacos) {
  final l = <({double y, List<(double, String)> ps})>[];
  for (final i in pedacos) {
    final t = i.t.trim();
    if (t.isEmpty) continue;
    final perto = l.where((q) => (q.y - i.y).abs() < 4).firstOrNull;
    if (perto != null) {
      perto.ps.add((i.x, t));
    } else {
      l.add((y: i.y, ps: [(i.x, t)]));
    }
  }
  l.sort((a, b) => a.y.compareTo(b.y));
  return [
    for (final q in l)
      (
        p: pagina,
        y: altura <= 0 ? 0.0 : (q.y / altura).clamp(0.0, 1.0),
        t: (q.ps..sort((a, b) => a.$1.compareTo(b.$1)))
            .map((z) => z.$2)
            .join(' ')
            .replaceFirst(RegExp('^[•●▪◦\uf0b7]\\s*'), '• '),
      ),
  ];
}
