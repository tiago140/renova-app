import 'dart:convert';

import '../dominio/modelos.dart';

/// O que a saída guarda da entrada: de onde veio, chaves e medidores (para comparar).
class ResumoEntrada {
  /// 'app' (entrada feita no app) ou 'laudo' (PDF lido: Guess ou outra empresa).
  final String origem;
  final DateTime? data;
  final String vistoriador;
  final String empresa;
  final int? quantidadeChaves;
  final String descricaoChaves;
  final List<MedidorEntrada> medidores;

  const ResumoEntrada({
    required this.origem,
    this.data,
    this.vistoriador = '',
    this.empresa = '',
    this.quantidadeChaves,
    this.descricaoChaves = '',
    this.medidores = const [],
  });

  factory ResumoEntrada.deJson(String texto) {
    final j = (jsonDecode(texto) as Map).cast<String, Object?>();
    return ResumoEntrada(
      origem: '${j['origem'] ?? 'app'}',
      data: DateTime.tryParse('${j['data'] ?? ''}')?.toLocal(),
      vistoriador: '${j['vistoriador'] ?? ''}',
      empresa: '${j['empresa'] ?? ''}',
      quantidadeChaves: (j['quantidadeChaves'] as num?)?.toInt(),
      descricaoChaves: '${j['descricaoChaves'] ?? ''}',
      medidores: [
        for (final m in (j['medidores'] as List? ?? const []).whereType<Map>()) MedidorEntrada.deJson(m.cast()),
      ],
    );
  }

  String paraJson() => jsonEncode({
        'origem': origem,
        'data': data?.toUtc().toIso8601String(),
        'vistoriador': vistoriador,
        'empresa': empresa,
        'quantidadeChaves': quantidadeChaves,
        'descricaoChaves': descricaoChaves,
        'medidores': [for (final m in medidores) m.paraJson()],
      });

  MedidorEntrada? medidor(TipoMedidor t) => medidores.where((m) => m.tipo == t).firstOrNull;
}

class MedidorEntrada {
  final TipoMedidor tipo;
  final bool? ligado;
  final String numero;
  final String leitura;
  final bool naoPossui;

  /// Na entrada não deu para ler o medidor (sem acesso).
  final bool semAcesso;

  const MedidorEntrada(
      {required this.tipo, this.ligado, this.numero = '', this.leitura = '', this.naoPossui = false, this.semAcesso = false});

  factory MedidorEntrada.deJson(Map<String, Object?> j) => MedidorEntrada(
        tipo: TipoMedidor.values.asNameMap()['${j['tipo']}'] ?? TipoMedidor.energia,
        ligado: j['ligado'] as bool?,
        numero: '${j['numero'] ?? ''}',
        leitura: '${j['leitura'] ?? ''}',
        naoPossui: j['naoPossui'] == true,
        semAcesso: j['semAcesso'] == true,
      );

  /// "semAcesso" só vai quando verdadeiro (o JSON das saídas antigas não muda).
  Map<String, Object?> paraJson() => {
        'tipo': tipo.name,
        'ligado': ligado,
        'numero': numero,
        'leitura': leitura,
        'naoPossui': naoPossui,
        if (semAcesso) 'semAcesso': true,
      };
}

/// Estrutura de uma entrada vinda de um laudo lido (sem fotos).
class AmbienteEntrada {
  final String nome;
  final List<ItemEntrada> itens;

  const AmbienteEntrada(this.nome, this.itens);
}

class ItemEntrada {
  final String numero; // "3.2"
  final String nome;
  final String texto;
  final String paiNumero; // subitem: número do item principal

  const ItemEntrada({this.numero = '', required this.nome, this.texto = '', this.paiNumero = ''});
}

/// Vistoria de origem que o painel indicou para a saída (entrada/constatação) ou
/// para a revistoria (saída) agendada: id em app_vistorias, para baixar e montar.
class OrigemIndicada {
  final String id;
  final String tipo; // entrada | constatacao | saida
  final DateTime? data;
  final String vistoriador;
  final String endereco;

  const OrigemIndicada({required this.id, this.tipo = '', this.data, this.vistoriador = '', this.endereco = ''});

  /// Null se não for um objeto com id.
  static OrigemIndicada? deJson(Object? j) {
    if (j is! Map) return null;
    final id = '${j['id'] ?? ''}'.trim();
    if (id.isEmpty) return null;
    return OrigemIndicada(
      id: id,
      tipo: '${j['tipo'] ?? ''}'.trim().toLowerCase(),
      data: DateTime.tryParse('${j['data'] ?? ''}')?.toLocal(),
      vistoriador: '${j['vistoriador'] ?? ''}'.trim(),
      endereco: '${j['endereco'] ?? ''}'.trim(),
    );
  }

  /// Como fica guardada na vistoria (coluna origem_remota). Null/inválida → null.
  static OrigemIndicada? ler(String? texto) {
    if (texto == null || texto.isEmpty) return null;
    try {
      return deJson(jsonDecode(texto));
    } catch (_) {
      return null;
    }
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'tipo': tipo,
        'data': data?.toUtc().toIso8601String(),
        'vistoriador': vistoriador,
        'endereco': endereco,
      };

  String paraTexto() => jsonEncode(toJson());

  TipoVistoria get tipoVistoria => TipoVistoria.values.asNameMap()[tipo] ?? TipoVistoria.entrada;

  /// "Entrada de 03/10/2026 · Fulano".
  String get rotulo {
    String dois(int n) => n.toString().padLeft(2, '0');
    final d = data;
    return [
      '${rotuloTipo(tipoVistoria)}${d == null ? '' : ' de ${dois(d.day)}/${dois(d.month)}/${d.year}'}',
      if (vistoriador.isNotEmpty) vistoriador,
    ].join(' · ');
  }
}

/// Leitura numérica (tolera pontos e vírgulas): "1.234" → 1234.
double? lerNumero(String s) {
  final limpo = s.replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.');
  return limpo.isEmpty ? null : double.tryParse(limpo);
}

/// "Água: entrada 1.234 · saída 1.398 · consumo 164" (null se não dá para calcular).
double? consumo(String leituraEntrada, String leituraSaida) {
  final a = lerNumero(leituraEntrada);
  final b = lerNumero(leituraSaida);
  if (a == null || b == null) return null;
  return b - a;
}
