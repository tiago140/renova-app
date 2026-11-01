import 'package:supabase_flutter/supabase_flutter.dart';

import 'sessao.dart';

/// Avisa o escritório de um item que o catálogo não conhece (ficha genérica) ou que a Nova
/// identificou pela foto. É só um aviso: sem internet, sem login ou com a tabela ainda fora do
/// ar, não faz nada e o vistoriador nem percebe. A lista aparece para o gestor (rv_itens_novos).
class ItensNovos {
  ItensNovos._();

  static Future<void> registrar({
    required String nome,
    required String ficha,
    required String origem,
    String confianca = '',
    String marca = '',
    String modelo = '',
    String ambiente = '',
    String itemPai = '',
    String vistoriaId = '',
  }) async {
    try {
      if (!Sessao.iniciada || !Sessao.logado) return;
      await Supabase.instance.client.rpc('rv_item_novo_registrar', params: {
        'p': {
          'nome': nome,
          'ficha': ficha,
          'origem': origem,
          'confianca': confianca,
          'marca': marca,
          'modelo': modelo,
          'ambiente': ambiente,
          'item_pai': itemPai,
          'vistoria_id': vistoriaId,
        },
      }).timeout(const Duration(seconds: 8));
    } catch (_) {
      // Aviso opcional: nunca atrapalha a vistoria.
    }
  }
}
