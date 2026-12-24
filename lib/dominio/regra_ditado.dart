/// Regra do microfone (Tiago, 20/12/2026): o ditado funciona em qualquer tela, inclusive com a câmera do
/// celular (0,6×) na frente, e só para depois de [silencioParaParar] sem ninguém falar. Parado pelo silêncio,
/// volta sozinho quando o vistoriador tira a próxima foto. Só o toque no microfone desarma de vez.
///
/// Puro (sem plugin), para dar para testar.
library;

/// Silêncio que desliga o microfone: 5 segundos. "Essa é a regra."
const silencioParaParar = Duration(seconds: 5);

/// Por que o microfone parou (vai na telemetria).
enum MotivoParada { silencio, toque, erro, video, semPermissao }

/// O que fazer depois de um evento.
enum AcaoDitado { nada, ligar, desligar }

/// Estado do ditado do app inteiro (um só, fora das telas).
class ControleDitado {
  ControleDitado({this.silencio = silencioParaParar});

  final Duration silencio;

  /// O vistoriador quer o ditado (tocou no microfone). Fica armado até tocar de novo.
  bool armado = false;

  /// O microfone está aberto agora.
  bool ouvindo = false;

  /// Última vez que chegou fala reconhecida (ou que o microfone abriu).
  DateTime? ultimaFala;

  /// Contadores para a telemetria.
  int reinicios = 0;
  int paradasPorSilencio = 0;

  /// Toque no microfone: liga (e arma) ou desliga (e desarma).
  AcaoDitado tocar(DateTime agora) {
    if (armado || ouvindo) {
      armado = false;
      ouvindo = false;
      return AcaoDitado.desligar;
    }
    armado = true;
    ouvindo = true;
    ultimaFala = agora;
    return AcaoDitado.ligar;
  }

  /// Indo para a câmera do celular (Tiago, 24/12/2026): o microfone abre SEMPRE, com ou sem ter sido ligado antes.
  /// Devolve se já estava ligado pelo vistoriador (na volta, só nesse caso continua).
  bool irParaCameraDoCelular(DateTime agora) {
    final antes = armado && ouvindo;
    armar(agora);
    return antes;
  }

  /// Voltou da câmera do celular: aberto sozinho na ida, fecha na volta.
  void voltarDaCameraDoCelular({required bool estavaLigado}) {
    if (estavaLigado) return;
    armado = false;
    ouvindo = false;
  }

  /// Ligar sem toque.
  AcaoDitado armar(DateTime agora) {
    armado = true;
    if (ouvindo) return AcaoDitado.nada;
    ouvindo = true;
    ultimaFala = agora;
    return AcaoDitado.ligar;
  }

  /// Chegou fala (palavras novas): o relógio do silêncio recomeça.
  void fala(DateTime agora) {
    if (ouvindo) ultimaFala = agora;
  }

  /// Conferência periódica (a cada segundo): 5 s sem fala desliga, mas continua armado.
  AcaoDitado conferir(DateTime agora) {
    final ultima = ultimaFala;
    if (!ouvindo || ultima == null) return AcaoDitado.nada;
    if (agora.difference(ultima) >= silencio) {
      ouvindo = false;
      paradasPorSilencio++;
      return AcaoDitado.desligar;
    }
    return AcaoDitado.nada;
  }

  /// Foto tirada (câmera do app ou do celular): se estava armado e parado, liga de novo.
  /// [religar] falso (câmera do app, Tiago, 24/12/2026): parado, continua parado; só o toque liga.
  AcaoDitado fotoTirada(DateTime agora, {bool religar = true}) {
    if (!armado || (!religar && !ouvindo)) return AcaoDitado.nada;
    if (ouvindo) {
      // Tirar foto também conta como atividade: dá mais 5 s para falar do que fotografou.
      ultimaFala = agora;
      return AcaoDitado.nada;
    }
    ouvindo = true;
    ultimaFala = agora;
    reinicios++;
    return AcaoDitado.ligar;
  }

  /// O microfone caiu por fora (erro, vídeo começou, permissão). Erro de permissão desarma.
  void caiu(MotivoParada motivo) {
    ouvindo = false;
    if (motivo == MotivoParada.semPermissao || motivo == MotivoParada.toque) armado = false;
  }
}
