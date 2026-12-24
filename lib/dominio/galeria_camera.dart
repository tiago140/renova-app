/// Regras da importação e da exclusão das fotos da câmera do celular (Tiago, 20/12/2026).
///
/// Regra do dono: foto de vistoria não fica na galeria do celular. Tudo o que a câmera do celular gravou
/// enquanto o vistoriador estava fora do Renova entra na vistoria e sai da galeria; print, WhatsApp e
/// downloads nunca entram nem saem. Uma foto só sai da galeria depois de guardada no cofre do app com a
/// impressão digital (SHA-256) conferida: nunca perder uma foto.
///
/// Puro (sem plugin), para dar para testar.
library;

/// Pastas que NÃO são da câmera, mesmo dentro de DCIM (o Xiaomi grava os prints em DCIM/Screenshots).
const _foraDaCamera = [
  'screenshot',
  'screen',
  'captura',
  'whatsapp',
  'telegram',
  'instagram',
  'facebook',
  'messenger',
  'download',
  'snapseed',
  'editad',
  'edited',
  'collage',
  'restored',
  'bluetooth',
  'recorder',
  'gravador',
];

/// A mídia está na pasta da câmera do celular? [caminhoRelativo] é o RELATIVE_PATH do MediaStore
/// (ex.: "DCIM/Camera/"); [caminhoCompleto] é o caminho do arquivo, usado em Android antigo, sem
/// RELATIVE_PATH; [pasta] é o nome do álbum (BUCKET_DISPLAY_NAME).
///
/// Vale: DCIM/Camera (Xiaomi, Samsung, Motorola, Google), DCIM/100ANDRO, DCIM/100MEDIA, DCIM/OpenCamera e
/// álbum "Camera"/"Câmera". Fica fora tudo o que for print, mensageiro, download ou edição.
bool ehDaCameraDoCelular({String? caminhoRelativo, String? caminhoCompleto, String? pasta}) {
  String norm(String? s) => (s ?? '').replaceAll('\\', '/').toLowerCase();
  final rel = norm(caminhoRelativo);
  final completo = norm(caminhoCompleto);
  final album = norm(pasta);
  final todos = '$rel|$completo|$album';
  if (_foraDaCamera.any(todos.contains)) return false;
  if (album == 'camera' || album == 'câmera' || album == 'camara' || album == 'câmara') return true;
  // RELATIVE_PATH começa em "DCIM/"; o caminho completo tem "/DCIM/" no meio.
  if (rel.startsWith('dcim/')) return true;
  if (rel.isEmpty && completo.contains('/dcim/')) return true;
  return false;
}

/// Folga antes da hora em que o vistoriador saiu do Renova: o relógio da foto (DATE_TAKEN do app de câmera)
/// pode vir uns segundos antes do relógio do Renova. 1 minuto (Tiago, 20/12/2026: "quero a foto do minuto
/// que foi tirado", "aceito 1 min por ambiente"). Foto tirada antes disso nunca entra na vistoria nem sai
/// da galeria: assim uma foto pessoal tirada pouco antes de abrir a câmera fica onde está.
const folgaAntesDaSaida = Duration(seconds: 60);

/// Texto da folga para a telemetria ("folga=60s").
String get folgaTelemetria => 'folga=${folgaAntesDaSaida.inSeconds}s';

/// Maior janela que se olha para trás quando a hora de saída se perdeu (o celular fechou o Renova por trás e
/// não deu para gravar): nunca mais de 12 h.
const janelaMaximaSemSaida = Duration(hours: 12);

/// Desde quando procurar fotos novas da câmera. Usa a hora de saída (gravada no disco antes de abrir a
/// câmera do celular); sem ela, a última importação; sem nenhuma das duas, as últimas [janelaMaximaSemSaida].
/// Sempre com a [folgaAntesDaSaida] e nunca antes de [agora] - [janelaMaximaSemSaida].
DateTime inicioDaJanela({DateTime? saida, DateTime? ultimaImportacao, required DateTime agora}) {
  final piso = agora.subtract(janelaMaximaSemSaida);
  final base = saida ?? ultimaImportacao ?? piso;
  final inicio = base.subtract(folgaAntesDaSaida);
  return inicio.isBefore(piso) ? piso : inicio;
}

/// Uma mídia vista na galeria.
class MidiaGaleria {
  final String id;
  final DateTime criadaEm;
  final String? caminhoRelativo;
  final String? caminhoCompleto;
  final String? pasta;
  final bool video;

  const MidiaGaleria({
    required this.id,
    required this.criadaEm,
    this.caminhoRelativo,
    this.caminhoCompleto,
    this.pasta,
    this.video = false,
  });

  bool get daCamera =>
      ehDaCameraDoCelular(caminhoRelativo: caminhoRelativo, caminhoCompleto: caminhoCompleto, pasta: pasta);
}

/// O que importar: só da câmera, dentro da janela, ainda não importado (em NENHUMA vistoria), em ordem de
/// captura.
List<MidiaGaleria> midiasParaImportar(Iterable<MidiaGaleria> vistas,
    {required DateTime desde, required Set<String> jaImportadas}) {
  final lista = vistas
      .where((m) => m.daCamera && !m.criadaEm.isBefore(desde) && !jaImportadas.contains(m.id))
      .toList()
    ..sort((a, b) => a.criadaEm.compareTo(b.criadaEm));
  return lista;
}

/// Uma foto importada da galeria, como está no cofre do app.
class FotoImportada {
  final String fotoId;
  final String origemId;

  /// SHA-256 gravado quando a foto foi guardada.
  final String hashRegistrado;

  /// SHA-256 do arquivo que está agora no cofre (nulo = arquivo não existe ou não deu para ler).
  final String? hashDoArquivo;

  const FotoImportada(
      {required this.fotoId, required this.origemId, required this.hashRegistrado, required this.hashDoArquivo});
}

/// Pode apagar da galeria? Só se o arquivo do cofre existe e a impressão digital bate com a registrada.
bool podeApagarDaGaleria(FotoImportada f) =>
    f.origemId.isNotEmpty &&
    f.hashRegistrado.isNotEmpty &&
    f.hashDoArquivo != null &&
    f.hashDoArquivo!.toLowerCase() == f.hashRegistrado.toLowerCase();

/// Ficha de uma mídia na galeria, lida do catálogo do Android (MediaStore). Gravada no app quando a foto é
/// importada e lida de novo na varredura: o id do catálogo sozinho não basta, porque se o Android reconstruir
/// o catálogo um id antigo pode passar a apontar para OUTRA foto (conferente, 20/12/2026).
class FichaGaleria {
  final String id;

  /// Tamanho do arquivo na galeria, em bytes (SIZE).
  final int? bytes;

  /// DATE_ADDED, em milissegundos.
  final int? criadaEmMs;

  /// DATE_TAKEN, em milissegundos (nem todo celular preenche).
  final int? tomadaEmMs;

  /// Nome do arquivo (DISPLAY_NAME).
  final String? nome;
  final String? caminhoRelativo;
  final String? caminhoCompleto;
  final String? pasta;

  const FichaGaleria({
    required this.id,
    this.bytes,
    this.criadaEmMs,
    this.tomadaEmMs,
    this.nome,
    this.caminhoRelativo,
    this.caminhoCompleto,
    this.pasta,
  });

  /// Mesmo filtro da importação: só a pasta da câmera (DCIM e álbum Camera); print e mensageiro nunca.
  bool get daCamera =>
      ehDaCameraDoCelular(caminhoRelativo: caminhoRelativo, caminhoCompleto: caminhoCompleto, pasta: pasta);

  static int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : (v is String ? int.tryParse(v) : null));
  static String? _texto(Object? v) => v == null || '$v'.isEmpty ? null : '$v';

  /// Lê o mapa que vem do Android (ou do banco do app). Sem id: nulo.
  static FichaGaleria? deMapa(Map<Object?, Object?> m) {
    final id = _texto(m['id']);
    if (id == null) return null;
    return FichaGaleria(
      id: id,
      bytes: _int(m['bytes']),
      criadaEmMs: _int(m['criadaEmMs']),
      tomadaEmMs: _int(m['tomadaEmMs']),
      nome: _texto(m['nome']),
      caminhoRelativo: _texto(m['caminhoRelativo']),
      caminhoCompleto: _texto(m['caminhoCompleto']),
      pasta: _texto(m['pasta']),
    );
  }

  Map<String, Object?> paraMapa() => {
        'id': id,
        'bytes': bytes,
        'criadaEmMs': criadaEmMs,
        'tomadaEmMs': tomadaEmMs,
        'nome': nome,
        'caminhoRelativo': caminhoRelativo,
        'caminhoCompleto': caminhoCompleto,
        'pasta': pasta,
      };
}

/// O item que está hoje na galeria com aquele id é a MESMA foto que o app importou? Exige: mesmo id, mesmo
/// tamanho em bytes, a mesma data (criação e, se gravada, a de tomada; pelo menos uma das duas) e, quando os
/// dois lados têm nome, o mesmo nome. Faltou dado na ficha gravada: não dá para conferir (falso).
bool mesmaMidiaDaGaleria(FichaGaleria registrada, FichaGaleria atual) {
  if (registrada.id.isEmpty || registrada.id != atual.id) return false;
  final b = registrada.bytes;
  if (b == null || b <= 0 || atual.bytes != b) return false;
  var datas = 0;
  if (registrada.criadaEmMs != null) {
    if (atual.criadaEmMs != registrada.criadaEmMs) return false;
    datas++;
  }
  if (registrada.tomadaEmMs != null) {
    if (atual.tomadaEmMs != registrada.tomadaEmMs) return false;
    datas++;
  }
  if (datas == 0) return false;
  final n1 = registrada.nome, n2 = atual.nome;
  if (n1 != null && n2 != null && n1 != n2) return false;
  return true;
}

/// O que a varredura faz com uma foto importada que ainda está na galeria.
enum DecisaoVarredura {
  /// Conferida (pasta da câmera, mesma ficha e SHA-256 do cofre): sai da galeria.
  apagar,

  /// Não está na pasta da câmera (print, mensageiro, download): nunca sai da galeria.
  foraDaCamera,

  /// Foto antiga, importada antes de o app gravar a ficha da galeria: não dá para conferir, fica.
  semConferencia,

  /// A ficha não bate (o id pode ter sido reaproveitado para outra foto): fica.
  fichaDiferente,

  /// O cofre não conferiu a impressão digital: fica.
  cofreNaoConferiu,
}

/// Decide uma foto da varredura. [registrada]: ficha gravada na importação (nula nas fotos antigas);
/// [atual]: ficha lida agora do catálogo. A ordem garante que print e mensageiro nunca saem, mesmo
/// conferidos.
DecisaoVarredura decidirVarredura(
    {required FotoImportada foto, required FichaGaleria? registrada, required FichaGaleria atual}) {
  if (!atual.daCamera) return DecisaoVarredura.foraDaCamera;
  if (registrada == null) return DecisaoVarredura.semConferencia;
  if (!registrada.daCamera) return DecisaoVarredura.foraDaCamera;
  if (!mesmaMidiaDaGaleria(registrada, atual)) return DecisaoVarredura.fichaDiferente;
  if (!podeApagarDaGaleria(foto)) return DecisaoVarredura.cofreNaoConferiu;
  return DecisaoVarredura.apagar;
}

/// Vale conferir o SHA-256 (ler o arquivo inteiro) de cada foto que ainda está na galeria? Só se der para apagar agora:
/// com "Gerenciar mídia" liberado, ou se esta varredura vai mostrar a confirmação do sistema. Sem isso a conferência
/// era jogada fora e se repetia a cada volta ao app (22/12/2026: 26 mil releituras num dia, num celular só; bateria).
/// Puro: a varredura pode usar o pedido de exclusão do sistema (createDeleteRequest)? É o ÚNICO caminho que apaga
/// foto de outro app no Android 11+: a exclusão direta (contentResolver.delete) é recusada mesmo com "Gerenciar
/// mídia" ligado. Com a liberação o pedido não mostra janela nenhuma, então vale sempre; sem ela, o sistema
/// pergunta: a cada volta da câmera (Tiago, 23/12/2026) e uma vez por abertura do app. Fora da tela, nunca.
bool podePedirExclusao({
  required bool? gerenciarMidia,
  required bool naTela,
  required bool voltaDaCamera,
  required bool podePedirConfirmacao,
  required bool jaPediuNestaAbertura,
}) =>
    naTela && (gerenciarMidia == true || voltaDaCamera || (podePedirConfirmacao && !jaPediuNestaAbertura));

/// [gerenciarMidia] nulo = o celular não respondeu: confere, como antes.
bool valeConferirCofre({required bool? gerenciarMidia, required bool vaiPedirConfirmacao}) =>
    vaiPedirConfirmacao || gerenciarMidia != false;

/// Resultado de uma varredura (vai na telemetria, sem dado pessoal).
class ResultadoVarredura {
  /// Saíram da galeria nesta varredura.
  final int apagadas;

  /// Conferidas, mas continuam na galeria (o vistoriador recusou a confirmação, ou o celular não deixou).
  final int sobraram;

  /// Ainda na galeria e não conferidas: a ficha da galeria não bate com a gravada (id reaproveitado?) ou o
  /// cofre não conferiu a impressão digital. Não apaga: nunca perder foto.
  final int naoConferidas;

  /// Dessas, quantas pela ficha da galeria diferente.
  final int fichaDiferente;

  /// Sobraram sem conferência: fotos antigas, importadas antes de o app gravar a ficha da galeria.
  final int semConferencia;

  /// Fora da pasta da câmera (print, mensageiro): ficam na galeria.
  final int foraDaCamera;

  /// "Gerenciar mídia" ligado? Nulo = o celular não respondeu.
  final bool? gerenciarMidia;

  const ResultadoVarredura({
    this.gerenciarMidia,
    this.apagadas = 0,
    this.sobraram = 0,
    this.naoConferidas = 0,
    this.fichaDiferente = 0,
    this.semConferencia = 0,
    this.foraDaCamera = 0,
  });

  bool get vazio =>
      apagadas == 0 && sobraram == 0 && naoConferidas == 0 && semConferencia == 0 && foraDaCamera == 0;

  String get resumo => 'apagadas=$apagadas sobraram=$sobraram nao_conferidas=$naoConferidas '
      'ficha_diferente=$fichaDiferente sem_conferencia=$semConferencia fora_da_camera=$foraDaCamera';
}

/// Em que ordem tentar de novo uma foto que ficou na galeria: a cada abertura do app, a cada volta da câmera
/// e a cada envio concluído. Depois de [maxTentativasSemPedir] tentativas silenciosas sem sucesso, a próxima
/// usa a confirmação do sistema (Android 11+), uma vez por abertura do app.
const maxTentativasSemPedir = 2;

/// Puro: divide [ids] em grupos de até [tamanho], na ordem.
List<List<String>> emGrupos(List<String> ids, int tamanho) => [
      for (var i = 0; i < ids.length; i += tamanho < 1 ? 1 : tamanho)
        ids.sublist(i, (i + (tamanho < 1 ? 1 : tamanho)).clamp(0, ids.length)),
    ];

/// Puro: vale convidar o vistoriador a ligar "Gerenciar mídia"? Só quando o celular disse que está desligada
/// ([gerenciarMidia] falso; nulo = não respondeu), com foto para apagar e uma vez por abertura do app.
bool deveOferecerGerenciarMidia({required bool? gerenciarMidia, required int esperando, required bool jaOfereceu}) =>
    gerenciarMidia == false && esperando > 0 && !jaOfereceu;
