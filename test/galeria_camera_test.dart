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

  group('inicioDaJanela', () {
    final agora = DateTime(2026, 12, 20, 10);
    test('usa a hora de saída gravada, com 2 min de folga', () {
      final saida = DateTime(2026, 12, 20, 9, 50);
      expect(inicioDaJanela(saida: saida, agora: agora), DateTime(2026, 12, 20, 9, 48));
    });
    test('saída perdida (Xiaomi fechou o app): última importação', () {
      expect(inicioDaJanela(ultimaImportacao: DateTime(2026, 12, 20, 9), agora: agora), DateTime(2026, 12, 20, 8, 58));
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
  });
}
