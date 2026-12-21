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
/// Saída do modo "Selecionar fotos" (21/12/2026, telemetria da 340 no Xiaomi do Tiago:
/// `{"acesso":"parcial","plugin":"limitado","nativa_imagens":false,"visual_user_selected":true,
/// "importadas":0}` e `galeria_volta_camera: listadas=0` — a câmera abre, ele tira fotos e o app não vê
/// nenhuma). Ficar em parcial não serve: o app NÃO consegue cumprir a função dele. Então:
/// - na primeira abertura de cada versão, estando parcial, o app pede a permissão de novo com uma tela
///   curta ([frasePedirTodasAsFotos]); se o Android não mostrar mais o diálogo ("bloqueada": negada para
///   sempre), aí sim leva às configurações com o caminho escrito ([caminhoPermitirTudo]);
/// - enquanto estiver parcial, voltar da câmera sem nenhuma foto abre DIRETO o seletor do sistema
///   (presentLimited) para ele marcar as fotos novas ([abrirSeletorNaVolta]), além do aviso fixo.
///
/// Por que a declaração de READ_MEDIA_VISUAL_USER_SELECTED **tem de ficar** no AndroidManifest (conferido
/// em 21/12/2026, não suponha o contrário): o app tem targetSdk >= 34, e nesse caso o Android 14+ oferece
/// "Selecionar fotos" DECLARANDO OU NÃO essa permissão (developer.android.com/about/versions/14/changes/
/// partial-photo-video-access, tabela de compatibilidade: targetSdk 34 sem a permissão declarada =
/// "Selected Photos Access enabled: Yes", só que com a UX "controlada pelo sistema"). Sem a declaração o
/// Android passa a CONCEDER READ_MEDIA_IMAGES temporariamente ao escolher "Selecionar fotos" — o app leria
/// `total`, não mostraria aviso nenhum, a telemetria mentiria e o seletor do sistema (presentLimited, que
/// precisa da permissão declarada) pararia de funcionar: fica pior do que hoje. Com ela declarada, o
/// Android nega READ_MEDIA_IMAGES e o app enxerga o estado de verdade (`parcial`) e sabe o que fazer.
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

/// Frase única da tela curta que pede para sair de "Selecionar fotos" (uma frase, nada de explicação longa:
/// o vistoriador está em campo).
const frasePedirTodasAsFotos =
    'O Renova precisa ver todas as fotos para trazer as da câmera do celular para a vistoria.';

/// Caminho escrito, para quando o Android não mostra mais o diálogo (negada para sempre).
const caminhoPermitirTudo = 'Permissões → Fotos e vídeos → "Permitir tudo"';

/// Pedir de novo a permissão (agora é tudo-ou-nada) na abertura do app? Só em "Selecionar fotos" e uma vez
/// por versão do app: estando parcial, o vistoriador tira fotos e o app não enxerga nenhuma, então não dá
/// para deixar como está — mas também não se pergunta a cada abertura.
bool precisaPedirTodasAsFotos({required AcessoFotos acesso, required bool jaPediuNestaVersao}) =>
    !jaPediuNestaVersao && acesso == AcessoFotos.parcial;

/// Depois do pedido: levar às configurações (com o caminho escrito)? Só quando o Android não mostra mais o
/// diálogo ("bloqueada" = negada para sempre, ou nem deu para pedir) e o acesso continua sem ser total.
/// Com "negada" (ele viu o diálogo e escolheu de novo "Selecionar fotos") não arrasta ninguém para
/// configurações: fica o aviso fixo no item, com os botões.
bool levaAsConfiguracoes({required String resposta, required AcessoFotos depois}) =>
    depois != AcessoFotos.total && (resposta == 'bloqueada' || resposta == 'falhou');

/// Voltou da câmera do celular sem nenhuma foto nova e o acesso é parcial: abre DIRETO o seletor do sistema
/// (presentLimited, que funciona em "Selecionar fotos") para ele marcar as fotos que acabou de tirar, em vez
/// de só avisar. O aviso fixo com os botões continua aparecendo do mesmo jeito.
bool abrirSeletorNaVolta({required AcessoFotos acesso, required int importadas}) =>
    acesso == AcessoFotos.parcial && importadas == 0;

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
