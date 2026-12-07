import 'modelos.dart';

// Trava da conclusão (Tiago, 07/12/2026, caso Rua dos Jatobás): um ambiente subiu com "Sistema." em todos os itens e
// só fotos vazias, o app deixou concluir e o laudo foi liberado assim. Estes defeitos NÃO têm "concluir mesmo assim":
// o vistoriador resolve o item (descrição de verdade e ao menos 1 foto) ou remove o item que não existe no imóvel.
// As demais pendências continuam como aviso.

const _preenchimentos = {'sistema', 'teste', 'testes', 'testando', 'texto', 'descricao', 'descrição', 'nada', 'item'};

/// Puro: texto que não descreve nada ("Sistema.", "ok", menos de 5 letras). Texto vazio não entra aqui.
bool textoDePreenchimento(String texto) {
  final t = texto.trim();
  if (t.isEmpty) return false;
  final letras = t.toLowerCase().replaceAll(RegExp(r'[^a-zà-ÿ]'), '');
  return letras.length < 5 || _preenchimentos.contains(letras);
}

/// Puro: o que impede concluir, um texto por item ("Ambiente › Item: motivo"). Vazio = pode concluir.
/// Entrada e constatação: todo item precisa de descrição de verdade e ao menos 1 foto. Saída e revistoria
/// ([saida]): só confere o texto dos itens com alteração (item sem alteração não tem texto nem foto próprios).
List<String> travasDaConclusao(
    List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente, Map<String, List<String?>> marcacoesPorItem,
    {required bool saida}) {
  final lista = <String>[];
  for (final a in ambientes) {
    for (final i in itensPorAmbiente[a.id] ?? const <Item>[]) {
      final onde = '${a.titulo} › ${i.nome}';
      final texto = i.descricao.trim();
      if (saida) {
        if (i.alterado && textoDePreenchimento(texto)) lista.add('$onde: "$texto" não descreve o item');
        continue;
      }
      final semFoto = (marcacoesPorItem[i.id] ?? const <String?>[]).isEmpty;
      if (textoDePreenchimento(texto)) {
        lista.add('$onde: "$texto" não descreve o item');
      } else if (texto.isEmpty && semFoto) {
        lista.add('$onde: sem descrição e sem foto');
      } else if (texto.isEmpty) {
        lista.add('$onde: sem descrição');
      } else if (semFoto) {
        lista.add('$onde: sem foto');
      }
    }
  }
  return lista;
}
