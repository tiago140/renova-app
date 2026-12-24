/// Itens só de registro (Tiago, 24/12/2026): "Imóvel › Observação" e "Termo de comparecimento › Termo". Não comparam com
/// a entrada, não levam reparo nem responsável e não contam como pendência; em branco, não saem na vistoria. A impressão
/// usa a mesma regra (Painel-Renova_2027, gestao/api/_laudo/saida_pdf.py, eh_informativo) e o iPhone também
/// (iphone-ios/src/dominio/informativo.ts). Mudou aqui, mude nos três.
library;

import 'catalogo.dart' show semAcento;

enum TipoRegistro {
  observacao('Imóvel', 'Observação'),
  termo('Termo de comparecimento', 'Termo');

  final String ambiente;
  final String item;
  const TipoRegistro(this.ambiente, this.item);
}

String _limpo(String s) => semAcento(s).toLowerCase().replaceFirst(RegExp(r'\s+\d+$'), '').trim();

/// Qual registro é este item; nulo = item comum. Item já marcado com alteração segue como item comum.
TipoRegistro? registroDoItem(String ambiente, String item, [String? situacao]) {
  if (situacao != null && situacao.isNotEmpty && situacao != 'igual') return null;
  final a = _limpo(ambiente), i = _limpo(item);
  if (a == 'termo de comparecimento') return TipoRegistro.termo;
  return a == 'imovel' && RegExp(r'^observac(ao|oes)$').hasMatch(i) ? TipoRegistro.observacao : null;
}

String _2(int n) => n.toString().padLeft(2, '0');

/// Frases prontas do termo, com a data e a hora do momento.
List<(String, String)> frasesDoTermo(DateTime agora) {
  final q = 'em ${_2(agora.day)}/${_2(agora.month)}/${agora.year}, às ${_2(agora.hour)}:${_2(agora.minute)}';
  return [
    ('Locatário compareceu', 'O locatário compareceu e acompanhou a vistoria $q.'),
    ('Representante compareceu', 'Um representante do locatário compareceu e acompanhou a vistoria $q. Nome: '),
    ('Não compareceu', 'O locatário não compareceu à vistoria $q.'),
  ];
}
