/// Termo de comparecimento assinado na tela (Tiago, 24/12/2026). O texto e os dados ficam fechados num JSON com o SHA-256
/// dele; a impressão confere o hash e mostra o CPF mascarado (Painel-Renova_2027, gestao/api/_laudo/
/// snapshot_para_laudo.py, termo_comparecimento). Mesmo formato e mesmo texto do iPhone (iphone-ios/src/dominio/termo.ts).
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

enum SituacaoTermo { compareceu, recusou, ausente }

String soDigitosCpf(String t) {
  final d = t.replaceAll(RegExp(r'\D'), '');
  return d.length > 11 ? d.substring(0, 11) : d;
}

String formatarCpf(String t) {
  final d = soDigitosCpf(t);
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i == 3 || i == 6) b.write('.');
    if (i == 9) b.write('-');
    b.write(d[i]);
  }
  return b.toString();
}

/// Dígitos verificadores do CPF; sequências iguais (111.111.111-11) não valem.
bool cpfValido(String t) {
  final d = soDigitosCpf(t);
  if (d.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(d)) return false;
  int dv(int n) {
    var s = 0;
    for (var i = 0; i < n; i++) {
      s += int.parse(d[i]) * (n + 1 - i);
    }
    final r = (s * 10) % 11;
    return r == 10 ? 0 : r;
  }

  return dv(9) == int.parse(d[9]) && dv(10) == int.parse(d[10]);
}

String mascararCpf(String t) {
  final d = soDigitosCpf(t);
  return d.length == 11 ? '***.${d.substring(3, 6)}.${d.substring(6, 9)}-**' : '';
}

String declaracaoDoTermo(String tipo, String endereco, {required bool representante, String emNomeDe = ''}) {
  final vist = tipo == 'revistoria' ? 'à revistoria' : 'à vistoria de saída';
  final n = emNomeDe.trim();
  final quem = representante ? 'representante do locatário${n.isEmpty ? '' : ' $n'}' : 'locatário';
  return 'Declaro que compareci $vist do imóvel situado em $endereco, na data e hora registradas neste termo, e acompanhei '
      'a sua realização, na condição de $quem. Este termo registra exclusivamente o meu comparecimento. Estou ciente de que '
      'a vistoria será encaminhada posteriormente, acompanhada das pendências, se cabíveis. Aceito assinar este termo por '
      'meio eletrônico, na tela do aparelho do vistoriador.';
}

/// O que falta para assinar, em ordem; vazio = pode.
String faltaNoTermo({required String nome, required String cpf, required int pontos}) {
  if (nome.trim().split(RegExp(r'\s+')).where((x) => x.length > 1).length < 2) return 'Escreva o nome completo';
  if (soDigitosCpf(cpf).length < 11) return 'Complete o CPF';
  if (!cpfValido(cpf)) return 'CPF inválido: confira os números';
  return pontos < 10 ? 'Falta a assinatura' : '';
}

/// O que vai no snapshot: `{dados: <JSON em texto>, hash: <SHA-256 desse texto>}`.
class Termo {
  final String dados;
  final String hash;
  const Termo(this.dados, this.hash);

  factory Termo.fechar({
    required SituacaoTermo situacao,
    required bool representante,
    required String nome,
    required String cpf,
    required String emNomeDe,
    required List<List<List<double>>> tracos,
    required String endereco,
    required String tipoVistoria,
    required DateTime em,
    double? latitude,
    double? longitude,
    double? precisao,
    required String aparelho,
    required String vistoriador,
  }) {
    final assinou = situacao == SituacaoTermo.compareceu;
    final ausente = situacao == SituacaoTermo.ausente;
    final emNome = !ausente && representante ? emNomeDe.trim() : '';
    final dados = jsonEncode({
      'versao': 1,
      'situacao': situacao.name,
      'papel': representante ? 'representante' : 'locatario',
      'nome': ausente ? '' : nome.trim().replaceAll(RegExp(r'\s+'), ' '),
      'cpf': assinou ? soDigitosCpf(cpf) : '',
      'em_nome_de': emNome,
      'declaracao': assinou
          ? declaracaoDoTermo(tipoVistoria, endereco, representante: representante, emNomeDe: representante ? emNomeDe : '')
          : '',
      'tracos': assinou ? tracos : null,
      'endereco': endereco,
      'tipo_vistoria': tipoVistoria,
      // Milissegundos e "Z", como o iPhone grava.
      'em': DateTime.fromMillisecondsSinceEpoch(em.millisecondsSinceEpoch, isUtc: true).toIso8601String(),
      'lat': latitude,
      'lng': longitude,
      'precisao': precisao?.round(),
      'aparelho': aparelho,
      'vistoriador': vistoriador,
    });
    return Termo(dados, sha256.convert(utf8.encode(dados)).toString());
  }

  static Termo? deTexto(String? t) {
    if (t == null || t.isEmpty) return null;
    try {
      final m = jsonDecode(t) as Map;
      final termo = Termo('${m['dados']}', '${m['hash']}');
      return termo.ler() == null ? null : termo;
    } catch (_) {
      return null;
    }
  }

  Map<String, Object?> paraMapa() => {'dados': dados, 'hash': hash};

  /// Os dados de dentro (nulo = estragado).
  Map<String, Object?>? ler() {
    try {
      final d = (jsonDecode(dados) as Map).cast<String, Object?>();
      return d['situacao'] is String ? d : null;
    } catch (_) {
      return null;
    }
  }

  String get resumo {
    final d = ler();
    if (d == null) return '';
    final h = DateTime.tryParse('${d['em']}')?.toLocal();
    String z(int n) => n.toString().padLeft(2, '0');
    final quando = h == null ? '' : ' · ${z(h.day)}/${z(h.month)} às ${z(h.hour)}:${z(h.minute)}';
    return switch (d['situacao']) {
      'compareceu' => 'assinado por ${d['nome']}$quando',
      'recusou' => 'recusou-se a assinar$quando',
      _ => 'locatário não compareceu$quando',
    };
  }
}
