import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'cofre_fotos.dart';
import 'ia_remota.dart';

/// Regras do copiloto da saída que reduzem o custo da IA sem perder qualidade
/// (painel/CUSTO_IA.md, seção 1). Tudo puro e testável:
///
/// 1. [decidirCopiloto]: compara primeiro pelos TEXTOS (Haiku, sem fotos). As fotos
///    só vão para a IA (Sonnet) quando o vistoriador marcou alteração/reparo, o item é
///    crítico, o texto da saída difere da entrada, o item ainda não foi marcado, ou a
///    passada por texto levantou suspeita ([respostaSuspeita]). "Sem alteração" com o
///    mesmo texto → nenhuma foto.
/// 2. [selecionarFotosComparar] e [ladoFotoComparar]: no máximo 2 fotos de cada lado a
///    ~768 px (crítico: 4 + 4 a 1024 px), preferindo as marcadas pelo vistoriador.
/// 3. [hashRevisaoItem] e [revisaoReaproveitavel]: a "Revisão da Nova" ao concluir não
///    paga de novo um item já comparado e sem mudança (textos, fotos e decisão iguais).
class DecisaoCopiloto {
  /// As fotos precisam ir para a IA já na primeira passada.
  final bool precisaFotos;

  /// Item crítico (medidor, chaves, estrutura, infiltração, umidade, trinca, alteração/reparo).
  final bool critico;

  /// Por que (para o registro do copiloto e para testes): 'alteracao', 'reparo',
  /// 'critico', 'texto_diferente', 'nao_marcado' ou 'texto' (só texto basta).
  final String motivo;

  const DecisaoCopiloto({required this.precisaFotos, required this.critico, required this.motivo});

  /// Pode pular a IA inteira: marcou sem alteração/aprovado e não escreveu nada diferente.
  bool get semAlteracao => !precisaFotos && motivo == 'sem_alteracao';
}

/// Palavras que tornam um item crítico (sempre com fotos e em resolução maior):
/// medidor, chaves, estrutura, infiltração, umidade, mofo, trinca/rachadura/fissura,
/// vazamento. ("Laje" sozinha não: é o material de quase todo teto.)
final RegExp _critico = RegExp(
  r'medidor|relogio de (luz|energia|agua|gas)|chave|estrutur|infiltra|umid|mofo|bolor|trinc|rachad|fissur|vazament|goteir|desplac|recalque|fundac',
);

String _normalizar(String s) {
  const acentos = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'é': 'e', 'ê': 'e', 'í': 'i', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ú': 'u', 'ç': 'c',
  };
  return s.toLowerCase().split('').map((c) => acentos[c] ?? c).join().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// Item crítico pelo nome ou pelos textos (entrada e saída).
bool itemCriticoCopiloto({required String nomeItem, String textoEntrada = '', String textoSaida = ''}) =>
    _critico.hasMatch(_normalizar('$nomeItem $textoEntrada $textoSaida'));

/// O texto da saída diz algo diferente da entrada? Vazio, igual à entrada ou
/// "sem divergências/sem alteração" não contam como diferença.
bool textosDiferem(String textoEntrada, String textoSaida) {
  final s = _normalizar(textoSaida);
  if (s.isEmpty) return false;
  if (RegExp(r'^(sem (divergencias?|alteracao|alteracoes)|devolvido conforme a entrada|igual (a|à) entrada)\.?$').hasMatch(s)) {
    return false;
  }
  return s != _normalizar(textoEntrada);
}

/// Decide se as fotos vão para a IA já na primeira passada.
///
/// [situacao]: '' (não marcado), 'igual', 'alterado', 'novo', 'aprovado', 'reprovado'.
DecisaoCopiloto decidirCopiloto({
  required String nomeItem,
  required String situacao,
  required String textoEntrada,
  required String textoSaida,
  String reparo = '',
  String classificacao = '',
}) {
  final critico = itemCriticoCopiloto(nomeItem: nomeItem, textoEntrada: textoEntrada, textoSaida: textoSaida);
  final sit = situacao.trim().toLowerCase();
  if (sit == 'alterado' || sit == 'novo' || sit == 'reprovado') {
    return DecisaoCopiloto(precisaFotos: true, critico: critico, motivo: 'alteracao');
  }
  if (reparo.trim().isNotEmpty || classificacao.trim().isNotEmpty) {
    return DecisaoCopiloto(precisaFotos: true, critico: critico, motivo: 'reparo');
  }
  if (critico) return const DecisaoCopiloto(precisaFotos: true, critico: true, motivo: 'critico');
  if (textosDiferem(textoEntrada, textoSaida)) {
    return DecisaoCopiloto(precisaFotos: true, critico: critico, motivo: 'texto_diferente');
  }
  // Ainda não marcou nada e não escreveu: só as fotos dizem o que mudou.
  if (sit.isEmpty) return DecisaoCopiloto(precisaFotos: true, critico: critico, motivo: 'nao_marcado');
  // "Sem alteração"/"Aprovado" com o mesmo texto: compara só pelos textos (Haiku); as fotos ficam para o painel.
  return DecisaoCopiloto(precisaFotos: false, critico: critico, motivo: 'sem_alteracao');
}

/// A passada só por texto achou algo que merece olhar as fotos?
/// Pendência de dano/alteração/manutenção/faxina com certeza alta ou média, ou texto sugerido não vazio.
bool respostaSuspeita(RespostaComparacao r) {
  if (r.texto.trim().isNotEmpty) return true;
  return r.pendencias.any((p) => p.classificacao != 'desgaste' && p.certeza != 'baixa');
}

/// Quantas fotos por lado vão para a IA.
int maxFotosComparar(bool critico) => critico ? 4 : 2;

/// Lado maior (px) das fotos mandadas à IA na comparação.
int ladoFotoComparar(bool critico) => critico ? 1024 : 768;

int _prioridade(FotoSalva f) {
  final m = (f.marcacao ?? '').toLowerCase();
  if (m.isEmpty) return 2;
  // Marcadas pelo vistoriador como defeito/detalhe: são a prova do que ele viu.
  if (m.startsWith('defeito') || m.startsWith('detalhe') || m.contains('dano')) return 0;
  // Fotos principais (cantos, componentes, visão geral).
  return 1;
}

/// Escolhe as fotos que vão para a IA: sem vídeos nem repetidas escondidas, primeiro
/// as marcadas como defeito/detalhe, depois as outras marcadas (cantos, componentes),
/// depois as demais na ordem em que foram tiradas. No máximo [maxFotosComparar].
List<FotoSalva> selecionarFotosComparar(Iterable<FotoSalva> fotos, {required bool critico}) {
  final lista = fotos.where((f) => !f.ehVideo && !f.repetidaEscondida && !f.oculta).toList();
  final indice = {for (var i = 0; i < lista.length; i++) lista[i].id: i};
  lista.sort((a, b) {
    final p = _prioridade(a).compareTo(_prioridade(b));
    return p != 0 ? p : indice[a.id]!.compareTo(indice[b.id]!);
  });
  return lista.take(maxFotosComparar(critico)).toList();
}

/// Impressão digital do item para a Revisão da Nova: SHA-256 dos textos, da decisão
/// do vistoriador e dos ids das fotos (saída e entrada) que seriam comparadas.
/// Mesmo hash = nada mudou desde a última comparação = não paga de novo.
String hashRevisaoItem({
  required String textoEntrada,
  required String textoSaida,
  required String situacao,
  String reparo = '',
  String classificacao = '',
  required Iterable<String> fotosSaida,
  required Iterable<String> fotosEntrada,
  bool comFotos = true,
}) {
  final partes = [
    'v2',
    textoEntrada.trim(),
    textoSaida.trim(),
    situacao.trim(),
    reparo.trim(),
    classificacao.trim(),
    comFotos ? 'fotos' : 'texto',
    (fotosSaida.toList()..sort()).join(','),
    (fotosEntrada.toList()..sort()).join(','),
  ];
  return crypto.sha256.convert(utf8.encode(partes.join('\u0000'))).toString();
}

/// O registro guardado (item.copiloto → revisao_final) ainda vale para este hash?
bool revisaoReaproveitavel(Map<String, Object?>? registro, String hash) {
  final r = registro?['revisao_final'];
  return r is Map && r['hash'] == hash && r['pendencias'] is List;
}

/// Pendências guardadas no registro (para mostrar de novo sem chamar a IA).
List<PendenciaIa> pendenciasDoRegistro(Map<String, Object?>? registro) {
  final r = registro?['revisao_final'];
  if (r is! Map) return const [];
  String str(Object? v) => v is String ? v.trim() : '';
  return [
    for (final p in (r['pendencias'] as List? ?? const []).whereType<Map>())
      if (str(p['descricao']).isNotEmpty)
        PendenciaIa(
          descricao: str(p['descricao']),
          reparo: str(p['reparo']),
          classificacao: classificacoesIa.contains(str(p['classificacao'])) ? str(p['classificacao']) : 'dano',
          certeza: const ['alta', 'media', 'baixa'].contains(str(p['certeza'])) ? str(p['certeza']) : 'media',
          regra: str(p['regra']),
        ),
  ];
}
