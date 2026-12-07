import 'modelos.dart';

// Trava da conclusão (Tiago, 07/12/2026, caso Rua dos Jatobás): um ambiente subiu com "Sistema." em todos os itens e
// só fotos vazias, o app deixou concluir e o laudo foi liberado assim. A foto vazia é recusada na hora do disparo
// (dominio/foto_preta.dart); o texto de preenchimento é avisado na hora, no item, e NÃO tem "concluir mesmo assim".
// As demais pendências continuam como aviso: o app só trava o defeito que aconteceu.

const _preenchimentos = {'sistema', 'teste', 'testes', 'testando', 'texto', 'descricao', 'descrição', 'nada', 'item'};

/// Puro: texto que não descreve nada ("Sistema.", "ok", menos de 5 letras). Texto vazio não entra aqui.
bool textoDePreenchimento(String texto) {
  final t = texto.trim();
  if (t.isEmpty) return false;
  final letras = t.toLowerCase().replaceAll(RegExp(r'[^a-zà-ÿ]'), '');
  return letras.length < 5 || _preenchimentos.contains(letras);
}

/// Puro: a descrição é só uma palavra de preenchimento ("Sistema.", "teste")? Usado para avisar NA HORA, enquanto o
/// vistoriador ainda está no item (texto curto pela metade não conta aqui, para não avisar no meio da digitação).
bool palavraDePreenchimento(String texto) =>
    _preenchimentos.contains(texto.trim().toLowerCase().replaceAll(RegExp(r'[^a-zà-ÿ]'), ''));

/// Puro: o que impede concluir, um texto por item ("Ambiente › Item: motivo"). Vazio = pode concluir.
/// Só trava o defeito que aconteceu de verdade (Tiago, 07/12/2026): descrição de preenchimento. Item sem descrição
/// ou sem foto continua como aviso na lista de pendências, com "concluir mesmo assim". Na saída e na revistoria
/// ([saida]), só os itens com alteração (os demais guardam o texto da entrada).
List<String> travasDaConclusao(List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente, {required bool saida}) {
  final lista = <String>[];
  for (final a in ambientes) {
    for (final i in itensPorAmbiente[a.id] ?? const <Item>[]) {
      if (saida && !i.alterado) continue;
      final texto = i.descricao.trim();
      if (textoDePreenchimento(texto)) lista.add('${a.titulo} › ${i.nome}: "$texto" não descreve o item');
    }
  }
  return lista;
}
