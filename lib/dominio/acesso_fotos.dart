/// Regra do acesso às fotos do celular para a "Câmera do celular" (0,6×), só Android.
///
/// Defeito de 20/12/2026 (versões 331 e 336, Xiaomi do Tiago): o app pedia fotos E vídeos ao plugin da
/// galeria, mas o manifesto só declara READ_MEDIA_IMAGES (os vídeos ficam como estão, decisão do Tiago).
/// Sem a permissão de vídeo, o plugin nunca respondia "autorizado": no Android 14+ respondia "limitado" e
/// no Android 13 "negado", mesmo com as fotos liberadas, e o app mandava para as configurações toda vez.
///
/// Defeito de 21/12/2026 (versão 339, o MESMO Xiaomi, com as fotos liberadas na visão do Tiago): o
/// manifesto declara READ_MEDIA_IMAGES **e READ_MEDIA_VISUAL_USER_SELECTED**, então o Android 14+ oferece
/// "Selecionar fotos". Nesse modo o Android concede SÓ READ_MEDIA_VISUAL_USER_SELECTED e NEGA
/// READ_MEDIA_IMAGES; o plugin (photo_manager 3.12.0, PermissionDelegate34.getAuthValue) responde
/// "limitado". O app lia os dois como "sem acesso" e abria as configurações ("Informações do app") a cada
/// toque no 0,6×, sem nunca abrir a câmera.
///
/// Regra agora (21/12/2026, ordem do Tiago: "retorne para a versão que isso funcionava"):
/// - o 0,6× / "Celular" **nunca bloqueia e nunca abre as configurações antes da câmera**. A câmera do
///   celular abre em total, parcial, desconhecido e também em negado (aí pede a permissão UMA vez antes e,
///   mesmo recusada, abre assim mesmo: nunca travar o vistoriador no meio de uma vistoria);
/// - o aviso é DEPOIS e só quando houve problema de verdade: voltou da câmera sem nenhuma foto nova E o
///   acesso é parcial ou negado. Aí o aviso fica FIXO no item, com "Abrir permissões" e
///   "Importar da galeria" (a galeria pelo seletor do sistema funciona mesmo em "Selecionar fotos");
/// - a permissão das fotos concedida no Android (READ_MEDIA_IMAGES; READ_EXTERNAL_STORAGE até o Android 12)
///   continua sendo a fonte da verdade do acesso total.
///
/// Puro (sem plugin), para dar para testar.
library;

/// O que o app pode fazer com as fotos do celular.
enum AcessoFotos {
  /// Vê todas as fotos: a câmera do celular abre e as fotos entram na volta.
  total,

  /// Android 14+: "Selecionar fotos" / "Permitir acesso limitado". O Android concede só
  /// READ_MEDIA_VISUAL_USER_SELECTED e o app NÃO enxerga as fotos novas da câmera.
  parcial,

  /// Sem permissão nenhuma.
  negado,

  /// Não deu para conferir (falha do plugin e do Android).
  desconhecido,
}

/// Resposta do plugin da galeria, pedindo SÓ imagens.
enum EstadoGaleria { autorizado, limitado, negado }

/// O que o Android e o plugin responderam DE VERDADE, junto. Vai inteiro para a telemetria
/// (rv_app_desempenho, tipo `acesso_fotos`): é o que diz o estado real do aparelho.
class LeituraFotos {
  /// READ_MEDIA_IMAGES (READ_EXTERNAL_STORAGE até o Android 12). Nulo = não deu para ler.
  final bool? nativaImagens;

  /// READ_MEDIA_VISUAL_USER_SELECTED (Android 14+): concedida sozinha = modo "Selecionar fotos".
  /// Nulo = não deu para ler (ou Android anterior ao 14).
  final bool? nativaSelecionadas;

  /// Resposta do plugin pedindo só imagens. Nulo = falhou ou não foi consultado.
  final EstadoGaleria? plugin;

  /// Falso quando o plugin nem chegou a ser consultado (o Android já tinha respondido "concedida").
  final bool pluginConsultado;

  const LeituraFotos({
    this.nativaImagens,
    this.nativaSelecionadas,
    this.plugin,
    this.pluginConsultado = true,
  });

  AcessoFotos get acesso => decidirAcessoFotos(
        nativaConcedida: nativaImagens,
        nativaSelecionadas: nativaSelecionadas,
        plugin: plugin,
      );

  String get pluginTexto => switch (plugin) {
        EstadoGaleria.autorizado => 'autorizado',
        EstadoGaleria.limitado => 'limitado',
        EstadoGaleria.negado => 'negado',
        null => pluginConsultado ? 'falhou' : 'nao_consultado',
      };

  /// Sem dado de pessoa nem de cliente: só o estado das permissões do aparelho.
  Map<String, Object?> paraTelemetria({int? importadas, String? momento}) => {
        'nativa_imagens': nativaImagens,
        'visual_user_selected': nativaSelecionadas,
        'plugin': pluginTexto,
        'acesso': acesso.name,
        'importadas': ?importadas,
        'momento': ?momento,
      };
}

/// Decide o acesso.
/// [nativaConcedida]: READ_MEDIA_IMAGES no Android (nulo = não deu para ler).
/// [nativaSelecionadas]: READ_MEDIA_VISUAL_USER_SELECTED (Android 14+; nulo = não deu para ler).
/// [plugin]: resposta do plugin pedindo só imagens (nulo = falhou ou não foi consultado).
AcessoFotos decidirAcessoFotos({
  required bool? nativaConcedida,
  required EstadoGaleria? plugin,
  bool? nativaSelecionadas,
}) {
  // Fonte da verdade: com READ_MEDIA_IMAGES concedida, o app enxerga todas as fotos.
  if (nativaConcedida == true) return AcessoFotos.total;
  // "Selecionar fotos" do Android 14+: só a de seleção concedida. É o caso do Xiaomi do Tiago.
  if (nativaSelecionadas == true) return AcessoFotos.parcial;
  if (nativaConcedida == false) {
    return plugin == EstadoGaleria.limitado ? AcessoFotos.parcial : AcessoFotos.negado;
  }
  // Sem a leitura do Android: vale o plugin (que agora só olha imagens).
  return switch (plugin) {
    EstadoGaleria.autorizado => AcessoFotos.total,
    EstadoGaleria.limitado => AcessoFotos.parcial,
    EstadoGaleria.negado => AcessoFotos.negado,
    null => AcessoFotos.desconhecido,
  };
}

/// A câmera do celular SEMPRE abre, em qualquer acesso (regra de 21/12/2026). O vistoriador não fica
/// preso: no pior caso ele tira as fotos e importa pela galeria pelo aviso que aparece na volta.
/// Existe como função (e não sumiu do caminho) para o teste garantir que nenhuma versão volte a travar.
bool abreCameraDoCelular(AcessoFotos acesso) => true;

/// Pedir a permissão UMA vez antes de abrir? Só quando os dois lados dizem que não há nada concedido.
/// Mesmo recusada, a câmera abre em seguida.
bool pedePermissaoAntes(AcessoFotos acesso) => acesso == AcessoFotos.negado;

/// Aviso FIXO no item, DEPOIS da câmera do celular, e só quando houve problema de verdade: nenhuma foto
/// nova entrou ([novas] == 0) e o acesso é parcial ou negado. Nulo = não avisa nada.
String? avisoDepoisDaCamera({required AcessoFotos acesso, required int novas}) {
  if (novas > 0) return null;
  return switch (acesso) {
    AcessoFotos.parcial => 'O Android está em "Selecionar fotos": o Renova não enxerga as fotos novas da '
        'câmera do celular.',
    AcessoFotos.negado => 'O Renova está sem acesso às fotos do celular: as fotos da câmera do celular não '
        'entram sozinhas.',
    AcessoFotos.total || AcessoFotos.desconhecido => null,
  };
}

/// Confere o acesso sem nunca lançar erro e SEM abrir configurações. Ordem:
/// 1. lê as permissões no Android; READ_MEDIA_IMAGES concedida = total, sem pedir nada ao plugin;
/// 2. senão, [pedir] (plugin, só imagens; mostra a pergunta do sistema se ainda couber);
/// 3. lê de novo as permissões no Android (o vistoriador pode ter acabado de permitir) e decide.
/// Qualquer falha em [nativa] ou [pedir] vira "não deu para ler" (nulo).
Future<LeituraFotos> conferirAcessoFotos({
  required Future<({bool? imagens, bool? selecionadas})> Function() nativa,
  required Future<EstadoGaleria?> Function() pedir,
}) async {
  Future<({bool? imagens, bool? selecionadas})> lerNativa() async {
    try {
      return await nativa();
    } catch (_) {
      return (imagens: null, selecionadas: null);
    }
  }

  final antes = await lerNativa();
  if (antes.imagens == true) {
    return LeituraFotos(
      nativaImagens: true,
      nativaSelecionadas: antes.selecionadas,
      pluginConsultado: false,
    );
  }
  EstadoGaleria? plugin;
  try {
    plugin = await pedir();
  } catch (_) {
    plugin = null;
  }
  final depois = await lerNativa();
  return LeituraFotos(
    nativaImagens: depois.imagens,
    nativaSelecionadas: depois.selecionadas,
    plugin: plugin,
  );
}
