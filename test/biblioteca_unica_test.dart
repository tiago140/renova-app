// Biblioteca única (Tiago, 02/11/2026): o servidor da Nova usa as mesmas marcas e
// fichas do app. Se falhar, rode: python3 tools/sincronizar_bibliotecas.py
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final servidor = File('../backend/supabase/functions/_compartilhado/marcas.ts');

  test('marcas do servidor = marcas do app', () {
    if (!servidor.existsSync()) return; // fora do repositório completo
    final ts = servidor.readAsStringSync();
    final app = jsonDecode(File('assets/marcas.json').readAsStringSync()) as Map<String, dynamic>;
    final nomes = [for (final m in (app['marcas'] as List).cast<Map<String, dynamic>>()) m['n'] as String];
    final noServidor = RegExp(r'\{"nome":("(?:[^"\\]|\\.)*")').allMatches(ts).map((m) => jsonDecode(m.group(1)!) as String).toSet();
    expect(noServidor.length, nomes.length, reason: 'rode tools/sincronizar_bibliotecas.py');
    expect(noServidor, containsAll(nomes));
  });

  test('fichas do servidor = fichas do app', () {
    if (!servidor.existsSync()) return;
    final ts = servidor.readAsStringSync();
    final fichas = (jsonDecode(File('assets/fichas_itens.json').readAsStringSync()) as Map<String, dynamic>)['fichas']
        as Map<String, dynamic>;
    final linha = RegExp(r'const FICHAS_NOMES: \[string, string\[\], string\[\]\]\[\] = (.*);').firstMatch(ts)!.group(1)!;
    final doServidor = [for (final f in jsonDecode(linha) as List) (f as List).first as String];
    expect(doServidor, fichas.keys.toList(), reason: 'rode tools/sincronizar_bibliotecas.py');
  });
}
