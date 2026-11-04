/// Nome de item, subitem ou ambiente digitado TODO EM MAIÚSCULAS vira só a primeira maiúscula
/// (Tiago, 03/11/2026: "ARMÁRIO PLANEJADO" → "Armário planejado"), mantendo as siglas
/// ("TV", "LED", "MDF") e o que tem número ("20 A", "CO2"). Nome com minúsculas fica como está.
library;

const siglasDoNome = {
  'TV', 'LED', 'PVC', 'MDF', 'MDP', 'WC', 'USB', 'BTU', 'BTUS', 'CFTV', 'PCD', 'EPS', 'PU', 'AC', 'UV', 'DVR', 'NVR', 'HD',
  'LCD', 'OLED', 'QLED', 'PET', 'ABC', 'GLP', 'SPA', 'BP', 'ACM', 'WPC', 'HDMI', 'RJ', 'NBR', 'SPDA', 'QDC', 'QGBT',
};

String nomeSemCaixaAlta(String nome) {
  final t = nome.trim().replaceAll(RegExp(r'\s+'), ' ');
  final letras = t.replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ]'), '');
  if (letras.length < 2 || letras != letras.toUpperCase() || letras == letras.toLowerCase()) return t;
  final partes = t.split(' ');
  final saida = <String>[];
  for (var i = 0; i < partes.length; i++) {
    final p = partes[i];
    final limpo = p.replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ0-9]'), '');
    final sigla = siglasDoNome.contains(limpo.toUpperCase());
    final comNumero = RegExp(r'\d').hasMatch(p);
    // "BLOCO A" fica "Bloco A"; "MESA E CADEIRA" fica "Mesa e cadeira".
    final letraFinal = limpo.length == 1 && i == partes.length - 1 && i > 0;
    saida.add(sigla || comNumero || letraFinal ? p : p.toLowerCase());
  }
  final r = saida.join(' ');
  if (r.isEmpty) return r;
  return r[0].toUpperCase() + r.substring(1);
}
