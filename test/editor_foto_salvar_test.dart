import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/telas/editor_foto_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  testWidgets('salvar em segundo plano: foto nova marcada com o defeito, original oculta', (tester) async {
    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final tmp = await Directory.systemTemp.createTemp('edicao_');
      addTearDown(() => tmp.delete(recursive: true));
      final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      addTearDown(banco.db.close);
      final cofre = CofreFotos(raiz: tmp, registro: banco);
      final servicos = Servicos(
        banco,
        cofre,
        ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync()),
        Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync()),
      );

      final foto = img.Image(width: 320, height: 240);
      img.fill(foto, color: img.ColorRgb8(200, 200, 190));
      final original = await cofre.guardar(
        dados: img.encodeJpg(foto),
        id: 'orig',
        vistoriaId: 'v1',
        ambiente: 'Sala',
        item: 'Parede',
        itemId: 'i1',
        lente: '1x',
        marcacao: 'Tomada',
        nitidez: 12,
      );

      final edicao = Edicao(
        bytes: File(original.caminho).readAsBytesSync(),
        tamanhoOriginal: const Size(320, 240),
        giro: 0,
        marcas: const [
          Marca(
            tipo: Ferramenta.defeito,
            cor: Color(0xFFE53935),
            espessura: 3,
            pontos: [Offset(160, 100), Offset(190, 100)],
            texto: 'Infiltração',
          ),
        ],
      );
      final futura = salvarEdicao(servicos, original, edicao);
      // Enquanto grava, a prévia está disponível para as telas.
      expect(edicoesEmAndamento.value.keys, contains('orig'));
      final nova = (await futura)!;
      expect(edicoesEmAndamento.value, isEmpty);

      expect(nova.origem, 'edicao');
      expect(nova.origemId, 'orig');
      expect(nova.marcacao, 'Defeito: umidade');
      expect(nova.capturadaEm, original.capturadaEm);
      expect(nova.nitidez, 12);
      expect(nova.assinatura, isNotNull);
      expect(nova.sha256, sha256.convert(File(nova.caminho).readAsBytesSync()).toString());
      expect(img.decodeJpg(File(nova.caminho).readAsBytesSync())!.width, 320);

      final visiveis = await banco.fotosDoItem('i1');
      expect(visiveis.map((f) => f.id), [nova.id]);
      final todas = await banco.fotosDoItem('i1', comOcultas: true);
      expect(todas.firstWhere((f) => f.id == 'orig').oculta, isTrue);
    });
  }, timeout: const Timeout(Duration(seconds: 60)));
}
