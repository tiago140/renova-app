/// Faixa de envio (Tiago, 22/12/2026): o vistoriador vê o tempo todo se a vistoria está subindo, se já está
/// toda no sistema ou se parou, e por quê. Regra pura (sem Flutter); o iPhone usa os mesmos textos em
/// `iphone-ios/src/dominio/faixaEnvio.ts`.
enum TomFaixa { subindo, noSistema, parado, semLogin, semSinal }

/// O que tocar na faixa faz.
enum AcaoFaixa { nenhuma, entrar, tentar }

class FaixaEnvio {
  final TomFaixa tom;
  final String titulo;
  final String apoio;
  final AcaoFaixa acao;

  /// 0 a 1; nulo = sem barra.
  final double? fracao;

  const FaixaEnvio(this.tom, this.titulo, this.apoio, {this.acao = AcaoFaixa.nenhuma, this.fracao});
}

String _fotos(int n) => n == 1 ? '1 foto' : '$n fotos';

/// Nulo = nada para mostrar (com login e sem nada na fila).
FaixaEnvio? faixaEnvio({
  required bool logado,
  required bool registrada,
  required int total,
  required int confirmadas,
  required bool textosNoSistema,
  required bool completo,
  bool semRede = false,
  bool esperandoWifi = false,
  bool falhou = false,
}) {
  final faltam = total - confirmadas < 0 ? 0 : total - confirmadas;
  final fracao = total == 0 ? null : (confirmadas / total).clamp(0.0, 1.0).toDouble();
  if (!logado) {
    return const FaixaEnvio(TomFaixa.semLogin, 'NÃO ESTÁ SUBINDO: app sem login',
        'Toque aqui para entrar. O que você fez está guardado no celular.', acao: AcaoFaixa.entrar);
  }
  if (!registrada) return null;
  if (completo) {
    return FaixaEnvio(TomFaixa.noSistema, 'Tudo no sistema',
        total == 0 ? 'Textos enviados' : '${_fotos(total)} e os textos enviados', fracao: 1);
  }
  final espera = faltam > 0 ? '${_fotos(faltam)} esperando' : 'textos esperando';
  if (semRede) {
    // Sem sinal é o normal em campo: uma linha discreta, sem alarme (Tiago, 28/12/2026).
    return FaixaEnvio(TomFaixa.semSinal, 'Sem sinal', '${faltam > 0 ? _fotos(faltam) : 'textos'} no celular, sobe sozinho',
        acao: AcaoFaixa.tentar);
  }
  if (esperandoWifi && faltam > 0) {
    return FaixaEnvio(TomFaixa.parado, 'ESPERANDO WI-FI: ${_fotos(faltam)}',
        'O app está em "Enviar fotos só no Wi-Fi". Mude em Envio para a nuvem para usar o 4G.', fracao: fracao);
  }
  if (falhou) {
    return FaixaEnvio(TomFaixa.parado, 'ENVIO COM FALHA: $espera',
        'Nada foi perdido. O app tenta de novo sozinho. Toque para tentar já.', acao: AcaoFaixa.tentar, fracao: fracao);
  }
  if (faltam > 0) {
    return FaixaEnvio(TomFaixa.subindo, 'Subindo: $confirmadas de ${_fotos(total)}',
        textosNoSistema ? 'Textos já enviados. Deixe a internet ligada.' : 'Textos subindo também. Deixe a internet ligada.',
        fracao: fracao);
  }
  return FaixaEnvio(TomFaixa.subindo, 'Subindo os textos',
      total == 0 ? 'Deixe a internet ligada.' : '${_fotos(total)} já no sistema.', fracao: fracao);
}
