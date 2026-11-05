import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/laudo_renova.dart';

void main() {
  test('acha os links do laudo e o código no PDF', () {
    final pdf = latin1.encode('%PDF-1.4 /Title (Vistoria de entrada REVIST-2026-00004) '
        '/URI (https://portal.renovavistoria.com.br/painel/l/oWY6zFk9lfEtbKZjscIug7NfI-k98ZrR?v=fotos) '
        '/URI (https://portal.renovavistoria.com.br/painel/l/oWY6zFk9lfEtbKZjscIug7NfI-k98ZrR) '
        '/URI (https://portal.renovavistoria.com.br/painel/l/Jnh2OA0YDEr6ky-k-K-T9HtW9ScjXEg6)');
    final r = referenciaLaudoRenova(pdf, 'laudo.pdf');
    expect(r.tokens, ['oWY6zFk9lfEtbKZjscIug7NfI-k98ZrR', 'Jnh2OA0YDEr6ky-k-K-T9HtW9ScjXEg6']);
    expect(r.codigo, 'REVIST-2026-00004');
    expect(r.vazia, isFalse);
  });

  test('sem nada no PDF, usa o código do nome do arquivo', () {
    final r = referenciaLaudoRenova(latin1.encode('%PDF-1.7 outro sistema'), 'Imob - Laudo_revist-2026-00123.pdf');
    expect(r.tokens, isEmpty);
    expect(r.codigo, 'REVIST-2026-00123');
  });

  test('laudo de outra empresa não tem referência', () {
    expect(referenciaLaudoRenova(latin1.encode('%PDF-1.7 GTECH vistoria.aspx'), 'entrada.pdf').vazia, isTrue);
  });
}
