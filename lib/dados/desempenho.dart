import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'retorno_camera.dart';

/// O app se adapta à velocidade do celular: já na primeira abertura classifica
/// o aparelho pela memória e pelos núcleos, e depois mede quanto cada foto leva
/// para ser preparada. Vale o pior dos dois: em aparelho lento reduz
/// tamanho/qualidade e a resolução da câmera para nunca travar. Fica guardado
/// entre aberturas.
class Desempenho {
  Desempenho._();
  static final instancia = Desempenho._();

  /// Média móvel do tempo de preparo de uma foto (ms).
  double _mediaMs = 0;

  /// Classe pelo aparelho (memória/núcleos), medida uma vez. Nulo = desconhecida.
  Nivel? _nivelAparelho;
  File? _arquivo;

  Future<void> carregar() async {
    try {
      final dir = await getApplicationSupportDirectory();
      _arquivo = File('${dir.path}/desempenho.json');
      if (await _arquivo!.exists()) {
        final m = jsonDecode(await _arquivo!.readAsString()) as Map;
        _mediaMs = (m['mediaMs'] as num?)?.toDouble() ?? 0;
        _nivelAparelho = Nivel.values.where((n) => n.name == m['aparelho']).firstOrNull;
      }
    } catch (_) {
      _mediaMs = 0;
    }
    if (_nivelAparelho == null) {
      // Primeira abertura: memória total e núcleos (via Android).
      final info = await Aparelho.info();
      if (info != null) {
        _nivelAparelho = nivelPorAparelho(
          memoriaBytes: (info['memoriaTotal'] as num?)?.toInt() ?? 0,
          nucleos: (info['nucleos'] as num?)?.toInt() ?? 0,
        );
        _salvar();
      }
    }
  }

  void registrar(Duration d) {
    final ms = d.inMilliseconds.toDouble();
    _mediaMs = _mediaMs == 0 ? ms : _mediaMs * 0.7 + ms * 0.3;
    _salvar();
  }

  void _salvar() =>
      _arquivo?.writeAsString(jsonEncode({'mediaMs': _mediaMs, 'aparelho': _nivelAparelho?.name})).ignore();

  Nivel get nivel => piorNivel(nivelPara(_mediaMs), _nivelAparelho ?? Nivel.rapido);

  double get mediaMs => _mediaMs;

  /// Antigo E lento na prática (hardware fraco e preparo das fotos demorado):
  /// a câmera do app liga o estabilizador sempre e confere a nitidez de cada foto.
  bool get muitoFraco => _nivelAparelho == Nivel.lento && nivelPara(_mediaMs) == Nivel.lento;
}

enum Nivel { rapido, medio, lento }

/// Puro (testável): < 900 ms rápido; < 1800 ms médio; acima, lento.
Nivel nivelPara(double mediaMs) =>
    mediaMs == 0 || mediaMs < 900 ? Nivel.rapido : (mediaMs < 1800 ? Nivel.medio : Nivel.lento);

/// Puro (testável): pelo hardware. Até 4 GB ou até 6 núcleos → lento;
/// até 6 GB → médio; acima, rápido. A memória que o Android informa fica um
/// pouco abaixo da nominal (4 GB aparecem como ~3,7 GB), por isso arredonda
/// para cima. Valor 0 = desconhecido (não pesa).
Nivel nivelPorAparelho({required int memoriaBytes, required int nucleos}) {
  final gb = memoriaBytes <= 0 ? 0 : (memoriaBytes / (1024 * 1024 * 1024)).ceil();
  if ((gb > 0 && gb <= 4) || (nucleos > 0 && nucleos <= 6)) return Nivel.lento;
  if (gb > 0 && gb <= 6) return Nivel.medio;
  return Nivel.rapido;
}

/// O mais lento dos dois.
Nivel piorNivel(Nivel a, Nivel b) => a.index >= b.index ? a : b;

/// DESDE 20/12/2026 NÃO É USADO NAS FOTOS: a foto é guardada em resolução cheia (ver processarFoto e presetCaptura,
/// pedido do Tiago: "100% da qualidade da câmera"). Fica só como registro do padrão antigo.
/// Lado menor da foto gravada e qualidade JPEG por nível. 1600 px (1600×2133 numa foto 4:3) sobra para o PDF A4
/// (4 fotos por linha) e para ampliar no link do laudo; acima disso e com JPEG acima de 84 o arquivo cresce sem
/// ganho visível. Médio e antigo: 1080 px, o que a câmera deles entrega em 1080p (nítido no laudo).
/// Espaço (Tiago, 05/12/2026): JPEG 84 → 80 (e 80 → 77 no lento), arquivo ~15% menor, mesma resolução. Não baixar mais.
({int ladoMenor, int qualidade}) perfilFoto(Nivel n) => switch (n) {
  Nivel.rapido => (ladoMenor: 1600, qualidade: 80),
  Nivel.medio => (ladoMenor: 1080, qualidade: 80),
  Nivel.lento => (ladoMenor: 1080, qualidade: 77),
};

/// Quantas fotos importadas da galeria são preparadas ao mesmo tempo.
int paralelismoImportacao(Nivel n) => switch (n) {
  Nivel.rapido => 3,
  Nivel.medio => 2,
  Nivel.lento => 1,
};
