/// Textos da aba Envio. Mesma regra de iphone-ios/src/dominio/resumoEnvio.ts. Mudou aqui, mude lá.
library;

enum SituacaoEnvio { vazio, enviando, semInternet, semLogin, falha, completo }

String _fotos(int n) => n == 1 ? '1 foto' : '$n fotos';

({String titulo, List<String> linhas, String apoio}) resumoEnvio(SituacaoEnvio s, {required int total, required int ok}) {
  final conta = total > 0 ? '$ok de ${_fotos(total)}' : 'Só os textos';
  return switch (s) {
    SituacaoEnvio.vazio => (titulo: 'Nada para enviar', linhas: const [], apoio: ''),
    SituacaoEnvio.completo => (
        titulo: 'Tudo no sistema',
        linhas: [total > 0 ? '${_fotos(total)} e todos os textos' : 'Todos os textos'],
        apoio: ''
      ),
    SituacaoEnvio.semInternet => (
        titulo: 'Envio parado',
        linhas: [conta, 'Sem internet'],
        apoio: 'Guardado no celular. Continua quando o sinal voltar.'
      ),
    SituacaoEnvio.semLogin => (
        titulo: 'Envio parado',
        linhas: [conta, 'O app está sem login'],
        apoio: 'Guardado no celular. Entre para continuar.'
      ),
    SituacaoEnvio.falha => (
        titulo: 'Envio com falha',
        linhas: [conta],
        apoio: 'Nada foi perdido. O app tenta de novo sozinho.'
      ),
    SituacaoEnvio.enviando => (titulo: 'Enviando agora', linhas: [conta], apoio: ''),
  };
}

/// Uma vistoria na aba Envio.
class LinhaEnvio {
  final String id;
  final String endereco;
  final bool emAndamento;
  final int total;
  final int ok;

  /// Textos (a vistoria em si) confirmados no servidor.
  final bool textos;

  const LinhaEnvio(
      {required this.id,
      required this.endereco,
      required this.emAndamento,
      required this.total,
      required this.ok,
      required this.textos});

  bool get completa => ok >= total && textos;

  /// 0 a 100; só chega a 100 com os textos também.
  int get porcento => completa ? 100 : (total == 0 ? 0 : (ok * 100 ~/ total).clamp(0, 99));

  String get detalhe => '${emAndamento ? 'Em andamento' : 'Finalizada'} · $ok de ${_fotos(total)} · '
      '${textos ? 'textos no sistema' : 'faltam os textos'}';
}

/// O número da bolha na aba Envio: fotos que faltam, mais os textos de cada vistoria que ainda não subiram.
int faltamNoEnvio(Iterable<LinhaEnvio> linhas) =>
    linhas.fold(0, (s, l) => s + (l.total - l.ok).clamp(0, 1 << 30) + (l.textos ? 0 : 1));

SituacaoEnvio situacaoDoEnvio(List<LinhaEnvio> linhas,
    {required bool logado, required bool semRede, required bool falhou}) {
  if (!logado) return SituacaoEnvio.semLogin;
  if (linhas.isEmpty) return SituacaoEnvio.vazio;
  if (linhas.every((l) => l.completa)) return SituacaoEnvio.completo;
  if (semRede) return SituacaoEnvio.semInternet;
  return falhou ? SituacaoEnvio.falha : SituacaoEnvio.enviando;
}

/// No cartão do ambiente pronto: as fotos dele já estão no sistema?
String fotosNoSistema(int total, int ok) {
  if (total == 0) return '0 fotos';
  final falta = total - ok;
  return falta > 0 ? '${_fotos(total)}, $falta subindo' : '${_fotos(total)} no sistema';
}
