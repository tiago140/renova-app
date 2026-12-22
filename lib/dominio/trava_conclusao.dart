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

// ---------- Só começa a próxima com a anterior finalizada (Tiago, 22/12/2026) ----------
// Fotografavam vários imóveis e escreviam tudo depois. Na mesma vistoria pode fotografar tudo e escrever de uma vez;
// o que não pode é sair para a próxima sem finalizar: todo item com texto (ou a situação, na saída) e concluída.

/// Puro: o item está pronto? Entrada e constatação: tem descrição de verdade. Saída e revistoria ([saida]): tem a
/// situação marcada e, se mudou, o que mudou.
bool itemDescrito(Item i, {required bool saida}) =>
    saida ? i.verificado && !((i.alterado || i.reprovado) && textoDePreenchimento(i.descricao)) : i.temTexto && !textoDePreenchimento(i.descricao);

/// Puro: o que falta escrever no item, para as mensagens.
String faltaNoItem(Item i, {required bool saida}) => !saida
    ? 'falta a descrição'
    : i.situacao.isEmpty
        ? 'falta marcar se mudou'
        : 'falta escrever o que mudou';

/// Puro: itens sem texto que impedem concluir. Não tem "concluir mesmo assim".
List<String> itensSemTexto(List<Ambiente> ambientes, Map<String, List<Item>> itensPorAmbiente, {required bool saida}) => [
      for (final a in ambientes)
        for (final i in itensPorAmbiente[a.id] ?? const <Item>[])
          if (!itemDescrito(i, saida: saida) && !textoDePreenchimento(i.descricao))
            '${a.titulo} › ${i.nome}: ${faltaNoItem(i, saida: saida)}',
    ];

/// Puro: a vistoria que precisa ser finalizada antes de começar [alvo] (a mais antiga). Nulo = pode começar.
/// Conta a que está em andamento, tem foto e começou a partir de [desde] (as que ficaram abertas no celular antes desta
/// regra não travam ninguém). [ignorar]: as que o escritório já liberou e as partes de equipe já entregues.
Vistoria? vistoriaSemFinalizar(List<Vistoria> todas, Map<String, int> fotos, {required Vistoria alvo, required DateTime desde,
    Set<String> ignorar = const {}}) {
  bool treino(Vistoria v) => (v.agendaId ?? '').startsWith('treino-');
  if (treino(alvo)) return null;
  final abertas = [
    for (final v in todas)
      if (v.id != alvo.id &&
          v.status == StatusVistoria.emAndamento &&
          (fotos[v.id] ?? 0) > 0 &&
          v.inicio != null &&
          !v.inicio!.isBefore(desde) &&
          !treino(v) &&
          !ignorar.contains(v.id))
        v,
  ]..sort((a, b) => a.inicio!.compareTo(b.inicio!));
  return abertas.firstOrNull;
}
