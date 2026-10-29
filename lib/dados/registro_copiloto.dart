import 'ia_remota.dart';

/// O que o copiloto comparou num item da saída/revistoria e o que o
/// vistoriador decidiu. Vai junto com a vistoria (coluna `item.copiloto`, JSON)
/// para o painel não repetir a comparação nos itens já conferidos sem pendência.
///
/// [resultado]: 'igual' (marcou sem alteração), 'aplicado' (aplicou pendências),
/// 'ignorado' (fechou com pendências sem aplicar), 'fechado' (nada encontrado e
/// fechou), 'revisao_final' (achado da revisão antes de concluir).
/// Cada pendência leva a decisão: 'aplicada', 'ignorada' ou 'apontada'.
///
/// Versão 2 (painel/CUSTO_IA.md): [fotosSaida]/[fotosEntrada] são TODAS as fotos do
/// item na hora; [fotosIa] são as que a IA de fato olhou (vazio = comparou só pelos
/// textos); [reaproveitado] diz o que não foi conferido: '' (comparou com fotos),
/// 'texto' (só textos, Haiku), 'cache' (resposta reaproveitada, nada pago),
/// 'sem_alteracao' (nem chamou a IA); [hash] é a impressão digital do item
/// (copiloto_regras.hashRevisaoItem) que permite reaproveitar na próxima revisão.
/// O painel lê as duas versões.
Map<String, Object?> registroCopiloto({
  required RespostaComparacao resposta,
  required String resultado,
  required String textoSaida,
  required String situacao,
  required List<String> fotosSaida,
  required List<String> fotosEntrada,
  Set<PendenciaIa> aplicadas = const {},
  DateTime? em,
  List<String>? fotosIa,
  String reaproveitado = '',
  String hash = '',
  String modelo = '',
}) =>
    {
      'versao': 2,
      'em': (em ?? DateTime.now()).toUtc().toIso8601String(),
      'resultado': resultado,
      'texto_saida': textoSaida,
      'situacao': situacao,
      'fotos_saida': fotosSaida,
      'fotos_entrada': fotosEntrada,
      'fotos_ia': fotosIa ?? fotosSaida,
      'reaproveitado': reaproveitado,
      'hash': hash,
      'modelo': modelo.isEmpty ? resposta.modelo : modelo,
      'texto_sugerido': resposta.texto,
      'pendencias': [
        for (final p in resposta.pendencias)
          {
            'descricao': p.descricao,
            'reparo': p.reparo,
            'classificacao': p.classificacao,
            'certeza': p.certeza,
            'regra': p.regra,
            'decisao': resultado == 'revisao_final'
                ? 'apontada'
                : aplicadas.contains(p)
                    ? 'aplicada'
                    : 'ignorada',
          },
      ],
    };
