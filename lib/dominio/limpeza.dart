import 'package:path/path.dart' as p;

/// O que pode sair do celular para liberar espaço (regras puras, testáveis).
///
/// Regra de ouro: NADA que o servidor ainda não confirmou sai do celular,
/// seja qual for a idade. E as fotos inteiras ficam na pasta privada do app
/// durante a janela de contestação (o celular pode reenviar ou mostrar).
///
/// Uma vistoria sai do celular (fotos, miniaturas e dados) só quando TUDO vale:
/// - fechada aqui (concluída) e sem ajuste/refazer pendente;
/// - o servidor a diz liberada/encerrada e confirma cada foto;
/// - todas as fotos e o snapshot atual estão confirmados no servidor;
/// - passaram pelo menos [diasMinimos] dias da liberação (data do servidor;
///   padrão 10 = janela de contestação, configurável em rv_ajustes 'app_limpeza').
///   O "Liberar espaço" manual do Perfil dispensa só a espera dos dias.
enum Limpar { nada, tudo }

/// Dias da janela de contestação quando o servidor não informa.
const diasLimpezaPadrao = 1;

Limpar oQueLimpar({
  required bool confirmada,
  required bool vistoriaFechada,
  required bool comAjuste,
  required bool liberadaNoServidor,
  required bool servidorConfirmaAFoto,
  required bool vistoriaTodaNaNuvem,
  required int? diasDesdeLiberacao,
  int diasMinimos = diasLimpezaPadrao,
  bool manual = false,
}) {
  if (!confirmada) return Limpar.nada;
  if (!vistoriaFechada || comAjuste) return Limpar.nada;
  if (!liberadaNoServidor || !servidorConfirmaAFoto || !vistoriaTodaNaNuvem) return Limpar.nada;
  if (!manual && (diasDesdeLiberacao == null || diasDesdeLiberacao < diasMinimos)) return Limpar.nada;
  return Limpar.tudo;
}

/// Backup no celular (Tiago, 22/12/2026): a vistoria sai da tela do vistoriador assim que está 100% no servidor, mas as
/// fotos ficam escondidas no app por este tempo. Deu problema, dá para recuperar daqui.
const tempoBackup = Duration(hours: 24);

/// O que fazer com as fotos de uma vistoria já enviada.
enum AcaoBackup { guardar, apagar, reenviar }

/// [confirmadaEm]: última confirmação do servidor (fotos e textos). [noServidor]: fotos que o servidor diz ter AGORA
/// (nulo = não respondeu: guarda). Faltou uma que seja, reenvia do backup em vez de apagar.
AcaoBackup acaoDoBackup({
  required DateTime? confirmadaEm,
  required DateTime agora,
  required Set<String> fotosNoCelular,
  required Set<String>? noServidor,
  Duration tempo = tempoBackup,
}) {
  if (confirmadaEm == null || agora.difference(confirmadaEm) < tempo || noServidor == null) return AcaoBackup.guardar;
  return noServidor.containsAll(fotosNoCelular) ? AcaoBackup.apagar : AcaoBackup.reenviar;
}

/// Só apaga arquivos dentro da pasta das vistorias do app (nunca fora dela).
bool dentroDaPasta(String pasta, String caminho) {
  final raiz = p.normalize(p.absolute(pasta));
  final alvo = p.normalize(p.absolute(caminho));
  return p.isWithin(raiz, alvo);
}

/// Uma vistoria que o servidor diz que pode sair do celular.
class LiberadaNoServidor {
  final String vistoriaId;

  /// Fotos que o servidor confirma ter.
  final Set<String> fotos;

  /// Dias desde a liberação, pela data do servidor (nulo = sem data).
  final int? diasDesdeLiberacao;

  /// Dias mínimos configurados no servidor (rv_ajustes 'app_limpeza').
  final int diasMinimos;

  const LiberadaNoServidor(this.vistoriaId,
      {this.fotos = const {}, this.diasDesdeLiberacao, this.diasMinimos = diasLimpezaPadrao});

  bool confirma(String fotoId) => fotos.contains(fotoId);
}

/// Resposta do servidor (rv_app_limpeza2): vistorias liberadas/encerradas que
/// podem sair do celular, com as fotos confirmadas e há quantos dias foram
/// liberadas. Linhas estranhas são ignoradas.
Map<String, LiberadaNoServidor> lerLimpezaServidor(Object? json) {
  final r = <String, LiberadaNoServidor>{};
  if (json is! List) return r;
  for (final l in json) {
    if (l is! Map) continue;
    final id = l['vistoria_id'];
    final situacao = l['situacao'];
    if (id is! String || id.isEmpty) continue;
    if (situacao != null && situacao != 'liberada' && situacao != 'encerrada') continue;
    final fotos = l['fotos_confirmadas'];
    final dias = l['dias_desde_liberacao'];
    final minimos = l['dias_minimos'];
    r[id] = LiberadaNoServidor(
      id,
      fotos: {
        if (fotos is List)
          for (final f in fotos)
            if (f is String) f,
      },
      diasDesdeLiberacao: dias is num ? dias.toInt() : null,
      diasMinimos: minimos is num && minimos.toInt() >= 0 ? minimos.toInt() : diasLimpezaPadrao,
    );
  }
  return r;
}

/// "12,3 MB" / "850 KB" para o Perfil.
String formatarEspaco(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  final mb = bytes / (1024 * 1024);
  if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(1).replaceAll('.', ',')} GB';
  return '${mb.toStringAsFixed(mb < 10 ? 1 : 0).replaceAll('.', ',')} MB';
}
