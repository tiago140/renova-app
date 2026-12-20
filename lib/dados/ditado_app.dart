import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../dominio/regra_ditado.dart';
import 'banco.dart';
import 'ditado.dart';
import 'preferencias.dart';
import 'relatorio_erros.dart';
import 'retorno_camera.dart';

/// Para onde vai o que for falado: o texto de UM item.
class DestinoDitado {
  /// Item que recebe o texto (id do item).
  final String chave;

  /// Texto atual do item (base do ditado).
  final String Function() texto;

  /// Onde o ditado entra (nulo = no fim).
  final int Function()? cursor;

  /// Aplica o texto inteiro do item (texto de antes + o que foi falado) e grava. Quem cria o destino cuida de
  /// gravar mesmo sem a tela aberta (ex.: direto no banco).
  final void Function(String texto, int cursor) aplicar;

  const DestinoDitado({required this.chave, required this.texto, required this.aplicar, this.cursor});
}

/// Ditado do app inteiro (Tiago, 20/12/2026): um microfone só, fora das telas. Continua ligado na troca de
/// tela (item, grade de fotos, câmera do app, câmera do celular 0,6×) e só para depois de 5 s sem fala
/// ([ControleDitado]). Parado pelo silêncio, volta sozinho na próxima foto. Só o toque no microfone desarma.
///
/// Com a câmera do celular na frente (Android 13+), o áudio é gravado pelo próprio Renova e transcrito no
/// celular ([PonteNativa], plano B), porque o reconhecedor do Google não recebe o microfone com outro app na
/// frente. Antes do Android 13, segue o reconhecedor do Google (plano A).
class DitadoApp extends ChangeNotifier {
  DitadoApp._() {
    PonteNativa.ouvir(_eventoNativo);
  }

  static final instancia = DitadoApp._();

  /// Preferência: o vistoriador deixou o ditado ligado na câmera (abre ouvindo nos próximos itens).
  static const prefCamera = 'camera.ditar';

  final controle = ControleDitado();
  final _google = Ditado(silencioMaximo: const Duration(days: 365)); // quem desliga é a regra dos 5 s
  Timer? _vigia;
  DestinoDitado? _destino;
  SessaoDitado? _sessao;
  String? _chaveSessao;
  bool _nativo = false;
  int _deslocamentoNativo = 0;
  int _maiorTrecho = -1;
  bool _pausadoParaVideo = false;
  bool _abrindo = false;

  /// Último aviso para mostrar na tela (ex.: microfone sem permissão). As telas leem e limpam.
  String? aviso;

  bool get ouvindo => controle.ouvindo;
  bool get armado => controle.armado;
  bool get semInternet => _google.semInternet;

  /// Item que está recebendo o ditado agora.
  String? get chaveAtual => _destino?.chave;

  /// Microfone ouvindo para ESTE item.
  bool ouvindoPara(String chave) => ouvindo && _destino?.chave == chave;

  /// O texto do item como o ditado está montando (para a faixa da câmera).
  String textoDe(String chave) => _chaveSessao == chave && _sessao != null ? _sessao!.texto : '';

  // ---------- Destino ----------

  /// A tela do item (ou a câmera/grade, sem a tela do item) diz para onde vai o ditado. Trocar de item com o
  /// microfone aberto: o que já foi falado fica no item anterior, e o resto vai para o novo.
  void destino(DestinoDitado d) {
    final antes = _destino;
    _destino = d;
    if (antes?.chave != d.chave) {
      _sessao = null;
      _chaveSessao = null;
    }
    notifyListeners();
  }

  /// O item [chave] deixa de receber o ditado (o vistoriador trocou de item ou saiu). O que já foi falado
  /// fica nele; o microfone continua até os 5 s de silêncio, e o próximo destino recebe o resto.
  void liberar(String? chave) {
    if (chave == null || _destino?.chave != chave) return;
    _destino = null;
    _sessao = null;
    _chaveSessao = null;
    notifyListeners();
  }

  /// Sem a tela do item por baixo (câmera ou grade abertas da lista de ambientes, do Concluir...): o ditado
  /// grava direto no banco. Se a tela do item já é o destino deste item, não muda nada. Medidor e chaves não
  /// têm descrição: fica sem destino.
  static Future<void> garantirDestino(Banco banco, String itemId) async {
    if (instancia.chaveAtual == itemId) return;
    final inicial = await banco.descricaoDoItem(itemId);
    if (inicial == null || instancia.chaveAtual == itemId) return;
    var atual = inicial;
    instancia.destino(DestinoDitado(
      chave: itemId,
      texto: () => atual,
      aplicar: (t, _) {
        atual = t;
        unawaited(banco.gravarDescricao(itemId, t).catchError((Object e, StackTrace p) {
          RelatorioErros.instancia.registrar(e, p, origem: 'ditado');
        }));
      },
    ));
  }

  /// O texto do item mudou por fora do ditado (digitou, a Nova trocou): o ditado continua dali.
  void textoMudouPorFora(String? chave, String texto, int cursor) {
    final s = _sessao;
    if (s == null || chave == null || chave != _chaveSessao || s.texto == texto) return;
    s.recomecar(texto, cursor);
  }

  // ---------- Ligar / desligar ----------

  /// Toque no microfone. [lembrar]: na câmera, o app lembra a escolha para os próximos itens.
  Future<bool> tocar({bool lembrar = false}) async {
    final acao = controle.tocar(DateTime.now());
    if (lembrar) Preferencias.instancia.gravarBool(prefCamera, controle.armado);
    if (acao == AcaoDitado.ligar) return _abrir();
    await _fechar(MotivoParada.toque);
    return false;
  }

  /// A câmera abriu: se o vistoriador deixou o ditado ligado na câmera, liga.
  Future<void> armarSeLembrado() async {
    if (!Preferencias.instancia.lerBool(prefCamera)) return;
    if (controle.armar(DateTime.now()) == AcaoDitado.ligar) await _abrir();
  }

  /// Foto tirada (câmera do app). A câmera do celular avisa sozinha pelo serviço ("fotoNova").
  void fotoTirada() {
    if (_pausadoParaVideo) return;
    final acao = controle.fotoTirada(DateTime.now());
    if (acao == AcaoDitado.ligar) {
      _telemetria('reinicio_foto');
      unawaited(_abrir());
    }
  }

  /// O vídeo grava o som: o ditado pausa e volta quando o vídeo termina (continua armado).
  Future<void> pausarParaVideo() async {
    if (!controle.ouvindo) return;
    _pausadoParaVideo = true;
    controle.caiu(MotivoParada.video);
    await _pararMotor();
    notifyListeners();
  }

  Future<void> retomarAposVideo() async {
    if (!_pausadoParaVideo) return;
    _pausadoParaVideo = false;
    if (controle.armado && controle.armar(DateTime.now()) == AcaoDitado.ligar) await _abrir();
  }

  /// A câmera fechou em modo vídeo: o ditado fica parado (armado) e a próxima foto liga de novo.
  void cancelarPausaDeVideo() => _pausadoParaVideo = false;

  // ---------- Câmera do celular ----------

  /// Indo para a câmera do celular: com o ditado armado, passa para o plano B (o Renova grava o áudio). Se o
  /// microfone estava aberto, continua aberto; se tinha parado pelo silêncio, liga na próxima foto.
  Future<void> entrandoNaCameraDoCelular() async {
    if (!controle.armado) return;
    final estavaOuvindo = controle.ouvindo;
    await _pararMotor();
    if (await PonteNativa.ditadoNativoDisponivel()) {
      _nativo = true;
      _deslocamentoNativo = _maiorTrecho + 1;
      if (await PonteNativa.armarDitadoNativo(ouvir: estavaOuvindo)) {
        controle.ouvindo = estavaOuvindo;
        if (estavaOuvindo) controle.ultimaFala = DateTime.now();
        _telemetria('plano_b');
        notifyListeners();
        return;
      }
      _nativo = false;
    }
    // Android antigo: o reconhecedor do Google (pode não ouvir com outro app na frente); a foto nova da
    // câmera do celular chega pelo serviço e religa ("fotoNova").
    if (estavaOuvindo) await _abrirGoogle();
  }

  /// Voltou ao Renova: o plano B desliga e, se estava ouvindo, o reconhecedor do Google assume.
  Future<void> voltouDaCameraDoCelular() async {
    if (!_nativo) return;
    _nativo = false;
    await PonteNativa.desarmarDitadoNativo();
    if (controle.armado && controle.ouvindo) {
      controle.ultimaFala = DateTime.now();
      await _abrirGoogle();
    } else {
      notifyListeners();
    }
  }

  // ---------- Motor ----------

  Future<bool> _abrir() async {
    if (_abrindo) return controle.ouvindo;
    _abrindo = true;
    try {
      if (RetornoCamera.ativa && await PonteNativa.ditadoNativoDisponivel()) {
        _nativo = true;
        _deslocamentoNativo = _maiorTrecho + 1;
        if (await PonteNativa.armarDitadoNativo()) {
          notifyListeners();
          return true;
        }
        _nativo = false;
      }
      return await _abrirGoogle();
    } finally {
      _abrindo = false;
    }
  }

  Future<bool> _abrirGoogle() async {
    await _pararMotor();
    final ok = await _google.iniciar(aoResultado: _resultado, aoParar: _googleParou);
    if (!ok) {
      controle.caiu(MotivoParada.semPermissao);
      aviso = 'Reconhecimento de voz indisponível. Permita o microfone ou use o microfone do teclado.';
      _telemetria('sem_permissao');
      notifyListeners();
      return false;
    }
    _vigia = Timer.periodic(const Duration(milliseconds: 500), (_) => _conferir());
    notifyListeners();
    return true;
  }

  void _conferir() {
    if (_nativo) return; // o plano B confere os 5 s ele mesmo, no Android
    if (controle.conferir(DateTime.now()) == AcaoDitado.desligar) {
      _telemetria('silencio_5s');
      unawaited(_pararMotor());
      notifyListeners();
    }
  }

  /// O reconhecedor do Google parou por conta própria (sem permissão ou idioma). Silêncio normal ele mesmo
  /// reabre; aqui só chega o que não tem volta.
  void _googleParou() {
    if (_parandoDeProposito || !controle.ouvindo || _nativo) return;
    _vigia?.cancel();
    controle.caiu(MotivoParada.erro);
    _telemetria('caiu');
    notifyListeners();
  }

  Future<void> _fechar(MotivoParada motivo) async {
    controle.caiu(motivo);
    await _pararMotor();
    if (_nativo) {
      _nativo = false;
      await PonteNativa.desarmarDitadoNativo();
    }
    notifyListeners();
  }

  bool _parandoDeProposito = false;

  Future<void> _pararMotor() async {
    _vigia?.cancel();
    _parandoDeProposito = true;
    try {
      await _google.parar();
    } catch (_) {
    } finally {
      _parandoDeProposito = false;
    }
  }

  void _resultado(int trecho, String palavras) {
    if (palavras.trim().isEmpty) return;
    controle.fala(DateTime.now());
    final d = _destino;
    if (d == null) return;
    var s = _sessao;
    if (s == null || _chaveSessao != d.chave) {
      final base = d.texto();
      s = _sessao = SessaoDitado(base, d.cursor?.call() ?? base.length);
      _chaveSessao = d.chave;
    }
    if (trecho > _maiorTrecho) _maiorTrecho = trecho;
    final antes = s.texto;
    s.resultado(trecho, palavras);
    if (s.texto == antes) return;
    try {
      d.aplicar(s.texto, s.cursor);
    } catch (e, p) {
      RelatorioErros.instancia.registrar(e, p, origem: 'ditado');
    }
    notifyListeners();
  }

  void _eventoNativo(String evento, Map<String, Object?> dados) {
    switch (evento) {
      case 'ditado':
        final t = dados['trecho'];
        _resultado(_deslocamentoNativo + (t is int ? t : 0), '${dados['palavras'] ?? ''}');
      case 'ditadoOuvindo':
      case 'ditadoReiniciou':
        if (evento == 'ditadoReiniciou') _telemetria('reinicio_foto_celular');
        controle.ouvindo = true;
        controle.ultimaFala = DateTime.now();
        notifyListeners();
      case 'ditadoParou':
        final motivo = '${dados['motivo']}';
        if (motivo == 'silencio') {
          controle.ouvindo = false;
          controle.paradasPorSilencio++;
          _telemetria('silencio_5s_celular');
        } else if (motivo == 'sem_permissao') {
          controle.caiu(MotivoParada.semPermissao);
        } else if (motivo != 'renova') {
          controle.caiu(MotivoParada.erro);
        }
        notifyListeners();
      case 'ditadoNativoIndisponivel':
        _nativo = false;
        if (controle.armado) unawaited(_abrirGoogle());
      case 'fotoNova':
        // Câmera do celular. No plano B o próprio serviço religa; no plano A, religa aqui.
        if (!_nativo) fotoTirada();
    }
  }

  /// Contagens do ditado (sem dado pessoal), juntas: no máximo um registro a cada 30 min, pelo canal que o
  /// app já usa (app_erros, origem "telemetria").
  final _contagens = <String, int>{};
  DateTime? _ultimoEnvio;

  void _telemetria(String evento) {
    if (kIsWeb || !Platform.isAndroid) return;
    _contagens[evento] = (_contagens[evento] ?? 0) + 1;
    final agora = DateTime.now();
    final u = _ultimoEnvio;
    if (u != null && agora.difference(u) < const Duration(minutes: 30) && evento != 'sem_permissao') return;
    _ultimoEnvio = agora;
    final resumo = (_contagens.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        .map((e) => '${e.key}=${e.value}')
        .join(' ');
    _contagens.clear();
    RelatorioErros.instancia.registrar('telemetria ditado: $resumo', null, origem: 'telemetria');
  }
}
