/// Regra do acesso às fotos do celular para a "Câmera do celular" (0,6×), só Android.
///
/// Defeito de 20/12/2026 (versões 331 e 336, Xiaomi do Tiago): o app pedia fotos E vídeos ao plugin da
/// galeria, mas o manifesto só declara READ_MEDIA_IMAGES (os vídeos ficam como estão, decisão do Tiago).
/// Sem a permissão de vídeo, o plugin nunca respondia "autorizado": no Android 14+ respondia "limitado" e
/// no Android 13 "negado", mesmo com as fotos liberadas, e o app mandava para as configurações toda vez.
///
/// Regra agora:
/// - a permissão das fotos concedida no Android (READ_MEDIA_IMAGES; READ_EXTERNAL_STORAGE até o Android 12)
///   é a fonte da verdade: concedida = acesso total, a câmera do celular abre;
/// - "limitado" de verdade (o vistoriador escolheu "só algumas fotos") continua sem acesso total;
/// - se a conferência falhar por qualquer motivo, o resultado é [AcessoFotos.desconhecido]: a câmera do
///   celular abre mesmo assim (nunca travar o vistoriador, nunca entrar em laço de configurações).
///
/// Puro (sem plugin), para dar para testar.
library;

/// O que o app pode fazer com as fotos do celular.
enum AcessoFotos {
  /// Vê todas as fotos: abre a câmera do celular e importa na volta.
  total,

  /// Android 14+: "Permitir acesso limitado" (só algumas fotos). Não enxerga as fotos novas da câmera.
  parcial,

  /// Sem permissão.
  negado,

  /// Não deu para conferir (falha do plugin e do Android). Abre a câmera mesmo assim, com aviso.
  desconhecido,
}

/// Resposta do plugin da galeria, pedindo SÓ imagens.
enum EstadoGaleria { autorizado, limitado, negado }

/// Decide o acesso. [nativaConcedida]: a permissão das fotos no Android (nulo = não deu para ler).
/// [plugin]: resposta do plugin pedindo só imagens (nulo = falhou ou não foi consultado).
AcessoFotos decidirAcessoFotos({required bool? nativaConcedida, required EstadoGaleria? plugin}) {
  // Fonte da verdade: com a permissão das fotos concedida, o app enxerga todas as fotos.
  if (nativaConcedida == true) return AcessoFotos.total;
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

/// Pode abrir a câmera do celular? Só não abre quando se SABE que falta a permissão.
bool abreCameraDoCelular(AcessoFotos acesso) => acesso == AcessoFotos.total || acesso == AcessoFotos.desconhecido;

/// Deve mandar o vistoriador às configurações? Só quando se sabe que falta a permissão.
bool mandaParaConfiguracoes(AcessoFotos acesso) => acesso == AcessoFotos.parcial || acesso == AcessoFotos.negado;

/// Aviso ao vistoriador (nulo = nada a avisar).
String? avisoAcessoFotos(AcessoFotos acesso) => switch (acesso) {
      AcessoFotos.total => null,
      AcessoFotos.parcial => 'O Renova só pode ver algumas fotos. Escolha "Permitir todas" em Fotos e vídeos.',
      AcessoFotos.negado => 'Permita o acesso às fotos: escolha "Permitir todas" em Fotos e vídeos.',
      AcessoFotos.desconhecido => 'Não deu para conferir a permissão das fotos. A câmera vai abrir; '
          'se as fotos não entrarem sozinhas, importe depois pela galeria.',
    };

/// Confere o acesso sem nunca lançar erro. Ordem:
/// 1. lê a permissão no Android; concedida = total, sem pedir nada;
/// 2. senão, [pedir] (plugin, só imagens; mostra a pergunta do sistema se ainda couber);
/// 3. lê de novo a permissão no Android (o vistoriador pode ter acabado de permitir) e decide.
/// Qualquer falha em [nativa] ou [pedir] vira "não deu para ler" (nulo).
Future<AcessoFotos> conferirAcessoFotos({
  required Future<bool?> Function() nativa,
  required Future<EstadoGaleria?> Function() pedir,
}) async {
  Future<bool?> lerNativa() async {
    try {
      return await nativa();
    } catch (_) {
      return null;
    }
  }

  if (await lerNativa() == true) return AcessoFotos.total;
  EstadoGaleria? plugin;
  try {
    plugin = await pedir();
  } catch (_) {
    plugin = null;
  }
  return decidirAcessoFotos(nativaConcedida: await lerNativa(), plugin: plugin);
}
