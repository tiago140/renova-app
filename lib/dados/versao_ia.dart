import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

import 'ia_remota.dart' show dimensoesJpeg, ladoMenorParaLadoMaior;

// Versão da IA (Tiago, 20/11/2026): cópia de cada foto com ~1024 px no lado maior, gravada no servidor ao lado dela
// (`{foto}.ia.jpg`). A revisão da NOVA no painel lê essa versão em vez de pedir ao Supabase para reduzir a foto — a
// redução do Supabase é cobrada por foto (100 por mês no plano; em novembro foram 4.892). É gerada só na hora do
// envio, direto da foto guardada: não ocupa espaço no celular. Sem ela (foto antiga, falha), a NOVA usa a original.

/// Lado maior (px) da versão da IA — o mesmo do nível 3 da revisão (LADO_NIVEL3 do painel-ia).
const ladoVersaoIa = 1024;

/// Qualidade JPEG da versão da IA.
const qualidadeVersaoIa = 80;

/// Puro (testável): `{vistoria}/{foto}.jpg` → `{vistoria}/{foto}.ia.jpg` (mesma regra do painel-ia, `versaoIa`).
String versaoIaNoServidor(String caminhoServidor) => '${p.withoutExtension(caminhoServidor)}.ia.jpg';

/// Gera a versão da IA da foto em [caminho]. Nula se não der (arquivo sumiu, foto ilegível).
Future<Uint8List?> gerarVersaoIa(String caminho) async {
  try {
    final arquivo = File(caminho);
    if (!await arquivo.exists()) return null;
    final f = await arquivo.open();
    Uint8List cabecalho;
    try {
      cabecalho = await f.read(256 * 1024);
    } finally {
      await f.close();
    }
    final lado = ladoMenorParaLadoMaior(dimensoesJpeg(cabecalho), ladoVersaoIa);
    final bytes = await FlutterImageCompress.compressWithFile(
      caminho,
      minWidth: lado,
      minHeight: lado,
      quality: qualidadeVersaoIa,
      format: CompressFormat.jpeg,
      keepExif: false,
    );
    return bytes == null || bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}
