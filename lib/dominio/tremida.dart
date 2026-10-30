/// Foto tremida: decide, na hora em que a foto fica pronta, se ela entra na
/// vistoria ou se o vistoriador tira de novo.
///
/// Dois sinais, porque nenhum basta sozinho:
/// - a nitidez da miniatura (variância do laplaciano): foto tremida tem pouca,
///   mas uma parede ou teto liso, mesmo nítido, também tem pouca;
/// - o movimento do celular em volta do disparo (giroscópio e acelerômetro):
///   é o que diferencia "tremeu" de "superfície lisa".
/// Só recusa quando os dois concordam. Sem sensor (câmera do celular,
/// galeria) não dá para separar tremida de parede lisa: só avisa.
library;

import 'dart:math' as math;

/// Nitidez (variância do laplaciano na miniatura) abaixo da qual a foto
/// provavelmente saiu tremida/desfocada.
const nitidezMinima = 25.0;

/// Nitidez muito abaixo do mínimo: com o celular mexendo um pouco, já recusa.
const nitidezCritica = 8.0;

/// Giro médio (rad/s) na janela do disparo. Parado na mão fica em ~0,02–0,1;
/// 0,5 rad/s (~29°/s) borra vários pixels com a luz de dentro de casa.
const giroForte = 0.5;
const giroModerado = 0.25;

/// Aceleração média sem a gravidade (m/s²) na janela do disparo: só conta
/// como "mexeu" quando é forte (sacudindo). Em celular simples ela é estimada
/// e oscila à toa; o giroscópio é o sinal principal.
const aceleracaoForte = 2.0;

/// Janela do movimento: um pouco antes do disparo (a mão já vinha mexendo)
/// até antes de a pessoa reagir ao clarão e virar para a próxima foto (~0,2 s).
const antesDoDisparo = Duration(milliseconds: 100);
const depoisDoDisparo = Duration(milliseconds: 200);

/// Recusas seguidas no mesmo item a partir das quais a próxima foto tremida
/// pode ser mantida ("Manter assim mesmo"): uma parede lisa de verdade nunca
/// deixa o vistoriador preso.
const recusasAntesDeManter = 1;

/// Puro (testável): avisar que a foto pode ter saído tremida? Sem medida (0) não avisa.
bool fotoTalvezTremida(double nitidez) => nitidez > 0 && nitidez < nitidezMinima;

/// Movimento do celular em volta do disparo: média do giro (rad/s) e da
/// aceleração sem gravidade (m/s²). Nulo = o celular não mandou aquele sensor.
class MovimentoDisparo {
  final double? giro;
  final double? aceleracao;

  const MovimentoDisparo({this.giro, this.aceleracao});

  bool get _sacudiu => (aceleracao ?? 0) >= aceleracaoForte;

  /// Mexeu forte no disparo: girando rápido ou sacudindo.
  bool get forte => (giro ?? 0) >= giroForte || _sacudiu;

  /// Mexeu pelo menos um pouco (a mão parada não chega aqui).
  bool get mexeu => (giro ?? 0) >= giroModerado || _sacudiu;

  @override
  String toString() => 'MovimentoDisparo(giro: $giro, aceleracao: $aceleracao)';
}

enum DecisaoTremida {
  /// Guarda a foto.
  aceitar,

  /// Guarda a foto e avisa "pode ter saído tremida" (sem certeza).
  avisar,

  /// Não guarda: "Foto tremida: tire de novo com o celular parado."
  refazer,

  /// Tremida de novo no mesmo item: pergunta "Tirar de novo" ou "Manter assim mesmo".
  perguntar,
}

/// Puro (testável): o que fazer com a foto.
/// - [nitidez] 0 = não medida: aceita;
/// - nitidez boa: aceita, mesmo com o celular mexendo (disparo rápido, luz boa);
/// - nitidez baixa e celular mexendo forte, ou nitidez muito baixa e celular
///   mexendo um pouco: tremida — recusa (refazer); depois de
///   [recusasAntesDeManter] recusas seguidas no item, pergunta;
/// - nitidez baixa com o celular parado: superfície lisa (parede, teto): aceita;
/// - nitidez baixa sem sensor ([movimento] nulo) ou com pouco movimento: só avisa.
DecisaoTremida decidirTremida({
  required double nitidez,
  MovimentoDisparo? movimento,
  int recusadasSeguidas = 0,
}) {
  if (!fotoTalvezTremida(nitidez)) return DecisaoTremida.aceitar;
  if (movimento == null) return DecisaoTremida.avisar;
  final tremida = movimento.forte || (movimento.mexeu && nitidez < nitidezCritica);
  if (tremida) {
    return recusadasSeguidas >= recusasAntesDeManter ? DecisaoTremida.perguntar : DecisaoTremida.refazer;
  }
  return movimento.mexeu ? DecisaoTremida.avisar : DecisaoTremida.aceitar;
}

/// Mensagem da recusa (a mesma na câmera e no aviso da tela do item).
const mensagemFotoTremida = 'Foto tremida: tire de novo com o celular parado.';

/// Guarda as leituras dos sensores dos últimos segundos para medir o movimento
/// no instante de cada foto (o estabilizador só olha a janela curta antes do
/// disparo, e a foto só fica pronta bem depois). Sem lógica de câmera aqui.
class RegistroMovimento {
  final Duration guarda;
  final _giros = <(DateTime, double)>[];
  final _aceleracoes = <(DateTime, double)>[];

  RegistroMovimento({this.guarda = const Duration(seconds: 3)});

  void giro(double x, double y, double z, DateTime t) => _registrar(_giros, _modulo(x, y, z), t);

  void aceleracao(double x, double y, double z, DateTime t) => _registrar(_aceleracoes, _modulo(x, y, z), t);

  void _registrar(List<(DateTime, double)> lista, double valor, DateTime t) {
    lista.add((t, valor));
    final corte = t.subtract(guarda);
    while (lista.isNotEmpty && lista.first.$1.isBefore(corte)) {
      lista.removeAt(0);
    }
  }

  /// Média de cada sensor entre [de] e [ate]; nulo se nenhum sensor mandou
  /// leitura nesse intervalo (aí a foto só recebe aviso, nunca é recusada).
  MovimentoDisparo? entre(DateTime de, DateTime ate) {
    double? media(List<(DateTime, double)> lista) {
      var soma = 0.0, n = 0;
      for (final (t, valor) in lista) {
        if (t.isBefore(de) || t.isAfter(ate)) continue;
        soma += valor;
        n++;
      }
      return n == 0 ? null : soma / n;
    }

    final g = media(_giros), a = media(_aceleracoes);
    if (g == null && a == null) return null;
    return MovimentoDisparo(giro: g, aceleracao: a);
  }

  /// Movimento na janela do disparo feito em [disparo].
  MovimentoDisparo? noDisparo(DateTime disparo) =>
      entre(disparo.subtract(antesDoDisparo), disparo.add(depoisDoDisparo));

  static double _modulo(double x, double y, double z) => math.sqrt(x * x + y * y + z * z);
}

/// Fotos tremidas recusadas seguidas, por item (vale enquanto o app está
/// aberto, mesmo fechando e abrindo a câmera). Foto guardada zera o item.
class TremidasSeguidas {
  final _porItem = <String, int>{};

  int de(String itemId) => _porItem[itemId] ?? 0;

  void recusou(String itemId) => _porItem[itemId] = de(itemId) + 1;

  void guardou(String itemId) => _porItem.remove(itemId);
}

/// Contagem única do app (câmera do app e câmera do celular).
final tremidasSeguidas = TremidasSeguidas();
