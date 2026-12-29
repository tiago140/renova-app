import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/galeria_camera.dart';
import 'package:renova_vistoria/dominio/regra_ditado.dart';

void main() {
  group('ehDaCameraDoCelular', () {
    test('pasta da câmera: Xiaomi, Samsung, Motorola e álbum Camera', () {
      expect(ehDaCameraDoCelular(caminhoRelativo: 'DCIM/Camera/'), isTrue);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'DCIM/100ANDRO/'), isTrue);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'DCIM/OpenCamera/'), isTrue);
      expect(ehDaCameraDoCelular(pasta: 'Camera'), isTrue);
      expect(ehDaCameraDoCelular(pasta: 'Câmera'), isTrue);
      expect(ehDaCameraDoCelular(caminhoCompleto: '/storage/emulated/0/DCIM/Camera/IMG_1.jpg'), isTrue);
    });

    test('print, WhatsApp e download ficam fora (inclusive o print do Xiaomi em DCIM)', () {
      expect(ehDaCameraDoCelular(caminhoRelativo: 'DCIM/Screenshots/'), isFalse);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'Pictures/Screenshots/'), isFalse);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/'),
          isFalse);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'Pictures/WhatsApp/'), isFalse);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'Download/'), isFalse);
      expect(ehDaCameraDoCelular(caminhoRelativo: 'Pictures/Telegram/'), isFalse);
      expect(ehDaCameraDoCelular(pasta: 'Screenshots'), isFalse);
      expect(ehDaCameraDoCelular(caminhoCompleto: '/storage/emulated/0/Pictures/Screenshots/a.png'), isFalse);
    });
  });

  test('sem poder apagar, a varredura não lê os arquivos de novo (bateria)', () {
    expect(valeConferirCofre(gerenciarMidia: false, vaiPedirConfirmacao: false), isFalse);
    expect(valeConferirCofre(gerenciarMidia: false, vaiPedirConfirmacao: true), isTrue);
    expect(valeConferirCofre(gerenciarMidia: true, vaiPedirConfirmacao: false), isTrue);
    expect(valeConferirCofre(gerenciarMidia: null, vaiPedirConfirmacao: false), isTrue);
  });

  // 23/12/2026 (Xiaomi do Reginaldo e do Miguel): só a primeira volta da câmera apagava; as outras deixavam tudo na galeria.
  group('podePedirExclusao', () {
    bool p({bool? g, bool tela = true, bool volta = false, bool pode = false, bool ja = false}) => podePedirExclusao(
        gerenciarMidia: g, naTela: tela, voltaDaCamera: volta, podePedirConfirmacao: pode, jaPediuNestaAbertura: ja);
    test('com "Gerenciar mídia" ligado, vale sempre (o sistema não pergunta)', () {
      expect(p(g: true), isTrue);
      expect(p(g: true, ja: true), isTrue);
    });
    test('sem a liberação, toda volta da câmera pede, mesmo já tendo pedido nesta abertura', () {
      expect(p(g: false, volta: true, pode: true, ja: true), isTrue);
      expect(p(g: null, volta: true, pode: true, ja: true), isTrue);
    });
    test('fora da volta da câmera, sem a liberação, pede uma vez por abertura', () {
      expect(p(g: false, pode: true), isTrue);
      expect(p(g: false, pode: true, ja: true), isFalse);
      expect(p(g: false), isFalse);
    });
    test('com o Renova fora da tela, nunca abre nada por cima da câmera', () {
      expect(p(g: true, tela: false), isFalse);
      expect(p(g: false, tela: false, volta: true, pode: true), isFalse);
    });
  });

  group('inicioDaJanela', () {
    final agora = DateTime(2026, 12, 20, 10);
    test('usa a hora de saída gravada, com 1 min de folga', () {
      final saida = DateTime(2026, 12, 20, 9, 50);
      expect(folgaAntesDaSaida, const Duration(seconds: 60));
      expect(inicioDaJanela(saida: saida, agora: agora), DateTime(2026, 12, 20, 9, 49));
    });
    test('foto pessoal tirada mais de 1 min antes da saída não entra (nem sai da galeria)', () {
      final saida = DateTime(2026, 12, 20, 9, 50);
      final desde = inicioDaJanela(saida: saida, agora: agora);
      MidiaGaleria m(String id, DateTime em) => MidiaGaleria(id: id, criadaEm: em, caminhoRelativo: 'DCIM/Camera/');
      final r = midiasParaImportar([
        m('pessoal_90s', saida.subtract(const Duration(seconds: 90))),
        m('pessoal_61s', saida.subtract(const Duration(seconds: 61))),
        m('relogio_60s', saida.subtract(const Duration(seconds: 60))),
        m('relogio_10s', saida.subtract(const Duration(seconds: 10))),
        m('vistoria', saida.add(const Duration(seconds: 30))),
      ], desde: desde, jaImportadas: {});
      expect(r.map((x) => x.id), ['relogio_60s', 'relogio_10s', 'vistoria']);
    });
    test('telemetria diz a folga em segundos', () {
      expect(folgaTelemetria, 'folga=60s');
    });
    test('saída perdida (Xiaomi fechou o app): última importação', () {
      expect(inicioDaJanela(ultimaImportacao: DateTime(2026, 12, 20, 9), agora: agora), DateTime(2026, 12, 20, 8, 59));
    });
    test('nunca olha mais de 12 h para trás', () {
      expect(inicioDaJanela(saida: DateTime(2026, 12, 18), agora: agora), DateTime(2026, 12, 19, 22));
      expect(inicioDaJanela(agora: agora), DateTime(2026, 12, 19, 22));
    });
  });

  group('midiasParaImportar', () {
    final desde = DateTime(2026, 12, 20, 9);
    MidiaGaleria m(String id, int minuto, {String rel = 'DCIM/Camera/', bool video = false}) =>
        MidiaGaleria(id: id, criadaEm: DateTime(2026, 12, 20, 9, minuto), caminhoRelativo: rel, video: video);

    test('só câmera, na janela, sem repetir, em ordem; vídeo da câmera também entra', () {
      final r = midiasParaImportar([
        m('3', 5),
        m('print', 2, rel: 'DCIM/Screenshots/'),
        m('zap', 3, rel: 'Pictures/WhatsApp/'),
        m('ja', 4),
        m('1', 1),
        m('v', 2, video: true),
        MidiaGaleria(id: 'antes', criadaEm: DateTime(2026, 12, 20, 8, 59), caminhoRelativo: 'DCIM/Camera/'),
      ], desde: desde, jaImportadas: {'ja'});
      expect(r.map((x) => x.id), ['1', 'v', '3']);
    });
  });

  group('podeApagarDaGaleria', () {
    test('só com o arquivo no cofre e o SHA-256 conferido', () {
      expect(podeApagarDaGaleria(const FotoImportada(fotoId: 'a', origemId: '1', hashRegistrado: 'ABC', hashDoArquivo: 'abc')),
          isTrue);
      expect(podeApagarDaGaleria(const FotoImportada(fotoId: 'a', origemId: '1', hashRegistrado: 'abc', hashDoArquivo: null)),
          isFalse);
      expect(podeApagarDaGaleria(const FotoImportada(fotoId: 'a', origemId: '1', hashRegistrado: 'abc', hashDoArquivo: 'xyz')),
          isFalse);
      expect(podeApagarDaGaleria(const FotoImportada(fotoId: 'a', origemId: '', hashRegistrado: 'abc', hashDoArquivo: 'abc')),
          isFalse);
    });
  });

  group('varredura retroativa: ficha da galeria e filtro da câmera', () {
    const conferida = FotoImportada(fotoId: 'f1', origemId: '77', hashRegistrado: 'abc', hashDoArquivo: 'abc');
    const registrada = FichaGaleria(
        id: '77',
        bytes: 3456789,
        criadaEmMs: 1766200000000,
        tomadaEmMs: 1766199998123,
        nome: 'IMG_20261220_093000.jpg',
        caminhoRelativo: 'DCIM/Camera/',
        pasta: 'Camera');

    test('foto da câmera conferida (mesmo id, tamanho, datas e nome) sai da galeria', () {
      const atual = FichaGaleria(
          id: '77',
          bytes: 3456789,
          criadaEmMs: 1766200000000,
          tomadaEmMs: 1766199998123,
          nome: 'IMG_20261220_093000.jpg',
          caminhoRelativo: 'DCIM/Camera/',
          pasta: 'Camera');
      expect(mesmaMidiaDaGaleria(registrada, atual), isTrue);
      expect(decidirVarredura(foto: conferida, registrada: registrada, atual: atual), DecisaoVarredura.apagar);
    });

    test('id reaproveitado pelo Android com data ou tamanho diferentes NÃO apaga', () {
      const outraData = FichaGaleria(
          id: '77',
          bytes: 3456789,
          criadaEmMs: 1766300000000,
          tomadaEmMs: 1766299990000,
          nome: 'IMG_20261220_093000.jpg',
          caminhoRelativo: 'DCIM/Camera/');
      const outroTamanho = FichaGaleria(
          id: '77',
          bytes: 2100000,
          criadaEmMs: 1766200000000,
          tomadaEmMs: 1766199998123,
          nome: 'IMG_20261220_093000.jpg',
          caminhoRelativo: 'DCIM/Camera/');
      const outroNome = FichaGaleria(
          id: '77',
          bytes: 3456789,
          criadaEmMs: 1766200000000,
          tomadaEmMs: 1766199998123,
          nome: 'IMG_20261221_101500.jpg',
          caminhoRelativo: 'DCIM/Camera/');
      for (final atual in [outraData, outroTamanho, outroNome]) {
        expect(mesmaMidiaDaGaleria(registrada, atual), isFalse);
        expect(decidirVarredura(foto: conferida, registrada: registrada, atual: atual),
            DecisaoVarredura.fichaDiferente);
      }
    });

    test('print antigo importado não sai da galeria (mesmo com ficha e cofre conferidos)', () {
      const captura = FichaGaleria(
          id: '90',
          bytes: 800000,
          criadaEmMs: 1766000000000,
          nome: 'Screenshot_2026-12-18.png',
          caminhoRelativo: 'DCIM/Screenshots/',
          pasta: 'Screenshots');
      const fotoPrint = FotoImportada(fotoId: 'p1', origemId: '90', hashRegistrado: 'x', hashDoArquivo: 'x');
      expect(decidirVarredura(foto: fotoPrint, registrada: captura, atual: captura), DecisaoVarredura.foraDaCamera);
      // Importado por versão antiga (sem ficha gravada): também fica.
      expect(decidirVarredura(foto: fotoPrint, registrada: null, atual: captura), DecisaoVarredura.foraDaCamera);
      const zap = FichaGaleria(
          id: '91', bytes: 1, criadaEmMs: 1, caminhoRelativo: 'Android/media/com.whatsapp/WhatsApp/Media/');
      expect(decidirVarredura(foto: fotoPrint, registrada: zap, atual: zap), DecisaoVarredura.foraDaCamera);
    });

    test('foto antiga sem ficha gravada fica (sobrou sem conferência)', () {
      const atual = FichaGaleria(id: '77', bytes: 3456789, criadaEmMs: 1766200000000, caminhoRelativo: 'DCIM/Camera/');
      expect(decidirVarredura(foto: conferida, registrada: null, atual: atual), DecisaoVarredura.semConferencia);
      // Ficha gravada sem tamanho ou sem data também não confere.
      const semTamanho = FichaGaleria(id: '77', criadaEmMs: 1766200000000, caminhoRelativo: 'DCIM/Camera/');
      const semData = FichaGaleria(id: '77', bytes: 3456789, caminhoRelativo: 'DCIM/Camera/');
      expect(mesmaMidiaDaGaleria(semTamanho, atual), isFalse);
      expect(mesmaMidiaDaGaleria(semData, atual), isFalse);
    });

    test('ficha conferida mas cofre sem o arquivo: não apaga', () {
      const semArquivo = FotoImportada(fotoId: 'f1', origemId: '77', hashRegistrado: 'abc', hashDoArquivo: null);
      expect(decidirVarredura(foto: semArquivo, registrada: registrada, atual: registrada),
          DecisaoVarredura.cofreNaoConferiu);
    });

    test('ficha vinda do Android (mapa) e telemetria', () {
      final f = FichaGaleria.deMapa(
          {'id': '5', 'bytes': 10, 'criadaEmMs': 1000, 'tomadaEmMs': null, 'nome': '', 'caminhoRelativo': 'DCIM/Camera/'});
      expect(f!.id, '5');
      expect(f.nome, isNull);
      expect(f.daCamera, isTrue);
      expect(FichaGaleria.deMapa({'bytes': 1}), isNull);
      expect(const ResultadoVarredura(naoConferidas: 1, fichaDiferente: 1, semConferencia: 2).resumo,
          contains('nao_conferidas=1'));
    });
  });

  group('ControleDitado (regra dos 5 s)', () {
    final t0 = DateTime(2026, 12, 20, 10);
    test('para depois de 5 s sem fala, e não antes', () {
      final c = ControleDitado();
      expect(c.tocar(t0), AcaoDitado.ligar);
      expect(c.conferir(t0.add(const Duration(seconds: 4))), AcaoDitado.nada);
      c.fala(t0.add(const Duration(seconds: 4)));
      expect(c.conferir(t0.add(const Duration(seconds: 8))), AcaoDitado.nada);
      expect(c.conferir(t0.add(const Duration(seconds: 9))), AcaoDitado.desligar);
      expect(c.ouvindo, isFalse);
      expect(c.armado, isTrue);
      expect(c.paradasPorSilencio, 1);
    });

    test('parado pelo silêncio, volta sozinho ao tirar a próxima foto', () {
      final c = ControleDitado()..tocar(t0);
      c.conferir(t0.add(const Duration(seconds: 6)));
      expect(c.fotoTirada(t0.add(const Duration(seconds: 20))), AcaoDitado.ligar);
      expect(c.ouvindo, isTrue);
      expect(c.reinicios, 1);
    });

    test('foto com o microfone aberto dá mais 5 s', () {
      final c = ControleDitado()..tocar(t0);
      expect(c.fotoTirada(t0.add(const Duration(seconds: 4))), AcaoDitado.nada);
      expect(c.conferir(t0.add(const Duration(seconds: 8))), AcaoDitado.nada);
    });

    test('toque desliga e desarma: foto não religa', () {
      final c = ControleDitado()..tocar(t0);
      expect(c.tocar(t0.add(const Duration(seconds: 1))), AcaoDitado.desligar);
      expect(c.fotoTirada(t0.add(const Duration(seconds: 2))), AcaoDitado.nada);
    });

    test('sem permissão desarma; erro comum não', () {
      final c = ControleDitado()..tocar(t0);
      c.caiu(MotivoParada.erro);
      expect(c.fotoTirada(t0), AcaoDitado.ligar);
      c.caiu(MotivoParada.semPermissao);
      expect(c.fotoTirada(t0), AcaoDitado.nada);
    });

    test('câmera do app: parado, a foto não religa; ditando, a foto dá mais 5 s', () {
      final c = ControleDitado()..tocar(t0);
      expect(c.fotoTirada(t0.add(const Duration(seconds: 4)), religar: false), AcaoDitado.nada);
      expect(c.conferir(t0.add(const Duration(seconds: 8))), AcaoDitado.nada);
      expect(c.conferir(t0.add(const Duration(seconds: 9))), AcaoDitado.desligar);
      expect(c.fotoTirada(t0.add(const Duration(seconds: 20)), religar: false), AcaoDitado.nada);
      expect(c.ouvindo, isFalse);
    });

    test('câmera do celular: microfone desligado continua desligado, mesmo com foto nova', () {
      final c = ControleDitado();
      expect(c.irParaCameraDoCelular(t0), isFalse);
      expect(c.fotoTirada(t0.add(const Duration(seconds: 30))), AcaoDitado.nada);
      expect(c.armado, isFalse);
      expect(c.ouvindo, isFalse);
    });

    test('ligado no toque: acompanha na câmera do celular, religa na foto e continua armado', () {
      final c = ControleDitado()..tocar(t0);
      c.conferir(t0.add(const Duration(seconds: 6)));
      expect(c.irParaCameraDoCelular(t0.add(const Duration(seconds: 10))), isTrue);
      expect(c.ouvindo, isTrue);
      c.conferir(t0.add(const Duration(seconds: 16)));
      expect(c.fotoTirada(t0.add(const Duration(seconds: 30))), AcaoDitado.ligar);
      expect(c.armado, isTrue);
    });
  });

  group('Gerenciar mídia', () {
    test('grupos: todos os ids, na ordem, sem repetir', () {
      final ids = [for (var i = 0; i < 120; i++) '$i'];
      final g = emGrupos(ids, 50);
      expect(g.map((x) => x.length), [50, 50, 20]);
      expect(g.expand((x) => x), ids);
      expect(emGrupos(const [], 50), isEmpty);
    });
    test('convite só com a chave desligada, com foto para apagar e uma vez', () {
      bool o(bool? g, int n, bool ja) => deveOferecerGerenciarMidia(gerenciarMidia: g, esperando: n, jaOfereceu: ja);
      expect(o(false, 3, false), isTrue);
      expect(o(true, 3, false), isFalse);
      expect(o(null, 3, false), isFalse);
      expect(o(false, 0, false), isFalse);
      expect(o(false, 3, true), isFalse);
    });
  });
}
