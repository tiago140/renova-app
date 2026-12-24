/// Como chegar em cada lente no aparelho atual.
enum ModoLente {
  /// Abrir outra câmera física (iPhone: ultra-wide é uma câmera separada).
  cameraUltraWide,

  /// Zoom na câmera principal/lógica (Android: zoom < 1 usa a ultra-wide).
  zoom,
}

class OpcaoLente {
  final String rotulo;
  final ModoLente modo;
  final double zoom;

  const OpcaoLente(this.rotulo, this.modo, this.zoom);

  @override
  String toString() => '$rotulo($modo, $zoom)';
}

/// Decide quais lentes oferecer, a partir do que o aparelho expõe.
/// [rotuloGrande] = rótulo real da grande-angular no aparelho (ver [rotuloFator]).
///
/// - Se existe câmera traseira ultra-wide separada → 0,5× troca de câmera.
/// - Senão, se o zoom mínimo da câmera principal é < 1 → 0,5× por zoom.
/// - Senão o aparelho não libera ultra-wide para apps; 0,5× não aparece
///   (e o painel registra o modelo como "sem 0,5×").
List<OpcaoLente> opcoesDeLente({
  required bool temUltraWideSeparada,
  required double zoomMinimo,
  required double zoomMaximo,
  String rotuloGrande = '0,5',
}) {
  final opcoes = <OpcaoLente>[];
  if (temUltraWideSeparada) {
    opcoes.add(OpcaoLente(rotuloGrande, ModoLente.cameraUltraWide, 1.0));
  } else if (zoomMinimo < 0.95) {
    opcoes.add(OpcaoLente(rotuloGrande, ModoLente.zoom, zoomMinimo < 0.5 ? 0.5 : zoomMinimo));
  }
  opcoes.add(const OpcaoLente('1', ModoLente.zoom, 1.0));
  if (zoomMaximo >= 2.0) {
    opcoes.add(const OpcaoLente('2', ModoLente.zoom, 2.0));
  }
  return opcoes;
}

/// Rótulo do botão da grande-angular pelo fator real do aparelho:
/// 0,5× / 0,6× / 0,7×… (uma casa, vírgula, entre 0,5 e 0,9).
String rotuloFator(double fator) {
  final f = fator.isNaN ? 0.6 : fator.clamp(0.5, 0.9).toDouble();
  return '0,${(f * 10).round()}';
}

/// Uma câmera traseira como o Android mostra aos apps (Camera2).
class CameraTraseira {
  final String id;

  /// Zoom mínimo (CONTROL_ZOOM_RATIO_RANGE); abaixo de 1 = grande-angular por zoom.
  final double zoomMinimo;

  /// Distância focal equivalente a 35 mm (0 = desconhecida). Menor = mais aberta.
  final double focalEq;

  const CameraTraseira(this.id, {this.zoomMinimo = 1, this.focalEq = 0});

  factory CameraTraseira.deMapa(Map<Object?, Object?> m) => CameraTraseira(
        '${m['id']}',
        zoomMinimo: (m['zoomMinimo'] as num?)?.toDouble() ?? 1,
        focalEq: (m['focalEq'] as num?)?.toDouble() ?? 0,
      );
}

/// Como chegar na grande-angular neste aparelho.
enum ModoGrande {
  /// Zoom abaixo de 1 na câmera principal (câmera lógica).
  zoom,

  /// Outra câmera traseira, mais aberta, listada para os apps.
  outraCamera,

  /// O aparelho esconde a grande-angular dos apps (ex.: muitos Xiaomi):
  /// o 0,6× abre a câmera do próprio celular e importa as fotos na volta.
  nenhuma,
}

/// Resultado da detecção (guardado entre aberturas).
class GrandeAngular {
  final ModoGrande modo;

  /// Câmera principal e, no modo [ModoGrande.outraCamera], a grande-angular.
  final String? idPrincipal;
  final String? idCamera;

  /// Quanto "abre" em relação à principal (0,6 = 0,6×).
  final double fator;

  const GrandeAngular(this.modo, {this.idPrincipal, this.idCamera, this.fator = 0.6});

  static const nenhuma = GrandeAngular(ModoGrande.nenhuma);

  /// A câmera do app consegue fotografar em grande-angular.
  bool get exposta => modo != ModoGrande.nenhuma;

  String get rotulo => rotuloFator(fator);

  Map<String, Object?> paraMapa() =>
      {'modo': modo.name, 'idPrincipal': idPrincipal, 'idCamera': idCamera, 'fator': fator};

  factory GrandeAngular.deMapa(Map<Object?, Object?> m) => GrandeAngular(
        ModoGrande.values.firstWhere((e) => e.name == m['modo'], orElse: () => ModoGrande.nenhuma),
        idPrincipal: m['idPrincipal'] as String?,
        idCamera: m['idCamera'] as String?,
        fator: (m['fator'] as num?)?.toDouble() ?? 0.6,
      );

  @override
  String toString() => 'GrandeAngular($modo, $idCamera, $fator)';
}

/// Decide pela lista de câmeras traseiras (a primeira é a principal):
/// 1. zoom mínimo da principal < 0,95 → grande-angular por zoom;
/// 2. outra traseira com focal equivalente bem menor (< 80% da principal)
///    → troca para ela (câmeras macro/profundidade têm focal maior e ficam de fora);
/// 3. senão o aparelho não libera a grande-angular para apps.
GrandeAngular avaliarGrandeAngular(List<CameraTraseira> traseiras) {
  if (traseiras.isEmpty) return GrandeAngular.nenhuma;
  final principal = traseiras.first;
  if (principal.zoomMinimo < 0.95) {
    return GrandeAngular(ModoGrande.zoom,
        idPrincipal: principal.id, fator: principal.zoomMinimo < 0.5 ? 0.5 : principal.zoomMinimo);
  }
  if (principal.focalEq > 0) {
    final abertas = traseiras
        .skip(1)
        .where((c) => c.focalEq > 0 && c.focalEq < principal.focalEq * 0.8)
        .toList()
      ..sort((a, b) => a.focalEq.compareTo(b.focalEq));
    if (abertas.isNotEmpty) {
      final g = abertas.first;
      return GrandeAngular(ModoGrande.outraCamera,
          idPrincipal: principal.id, idCamera: g.id, fator: g.focalEq / principal.focalEq);
    }
  }
  return GrandeAngular(ModoGrande.nenhuma, idPrincipal: principal.id);
}

/// Aviso quando o celular não libera a grande-angular para a câmera do app (Tiago, 20/12/2026). O botão da
/// câmera do celular (chip 0,6 no seletor de lentes) abre a câmera do próprio aparelho e as fotos voltam
/// sozinhas para o item.
const avisoSemGrandeAngular = 'Este celular não libera a lente 0,5 para outros apps. Para grande-angular, use o botão '
    'Câmera do celular: as fotos entram sozinhas na vistoria.';

/// Zoom mínimo e máximo da câmera principal, guardados entre aberturas do app: sem isso a câmera abria a principal
/// só para medir e depois trocava para a grande-angular (duas aberturas no lugar de uma).
String zoomParaGuardar(double minimo, double maximo) => '$minimo|$maximo';

/// Lê o que [zoomParaGuardar] gravou; nulo = nada guardado ou estragado (mede de novo).
({double minimo, double maximo})? zoomGuardado(String? texto) {
  final p = (texto ?? '').split('|');
  if (p.length != 2) return null;
  final a = double.tryParse(p[0]), b = double.tryParse(p[1]);
  if (a == null || b == null || !a.isFinite || !b.isFinite || a <= 0 || b < a) return null;
  return (minimo: a, maximo: b);
}
