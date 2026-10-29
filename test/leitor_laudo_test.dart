import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:renova_vistoria/dados/leitor_laudo.dart';
import 'package:renova_vistoria/dados/sessao.dart';

// Dados fictícios (nenhum laudo real).
final _laudo = {
  'tipo': 'entrada',
  'data': '10/01/2025 09:00',
  'empresa': 'Imobiliária Exemplo',
  'codigoImovel': '0001',
  'endereco': 'Rua das Flores, 100 - Centro - Cidade/SP',
  'tipoImovel': 'Casa',
  'locatario': 'Fulano de Tal',
  'vistoriador': '',
  'ambientes': [
    {
      'numero': '1',
      'nome': 'Sala',
      'itens': [
        {'numero': '1.1', 'nome': 'Teto', 'texto': 'de gesso com pintura em látex velho', 'subitem': false, 'pai': ''},
        {'numero': '1.1.1', 'nome': 'Plafon', 'texto': 'em bom estado', 'subitem': true, 'pai': '1.1'},
      ],
    },
    {'numero': '2', 'nome': 'Imóvel', 'itens': []},
  ],
  'medidores': [
    {'tipo': 'energia', 'ligado': true, 'numero': '', 'leitura': '0012345', 'naoPossui': false},
    {'tipo': 'agua', 'ligado': true, 'numero': 'X12Y3456', 'leitura': '', 'naoPossui': false},
    {'tipo': 'gas', 'ligado': null, 'numero': '', 'leitura': '', 'naoPossui': true},
  ],
  'chaves': {'quantidade': 3, 'descricao': '3 chaves da porta principal'},
  'consideracoes': '[glossário]',
  'avisos': ['Água: o valor na leitura (X12Y3456) parece o número de série do medidor; a leitura não foi informada.'],
  'confianca': 'alta',
};

void main() {
  group('montarPedidoLeitura', () {
    test('manda o PDF em base64 e o nome', () {
      final pdf = utf8.encode('%PDF-1.4 teste');
      final r = montarPedidoLeitura(pdf: pdf, nomeArquivo: ' entrada.pdf ');
      expect(r, {'pdfBase64': base64Encode(pdf), 'nomeArquivo': 'entrada.pdf'});
    });

    test('recusa arquivo vazio, que não é PDF ou grande demais', () {
      expect(() => montarPedidoLeitura(pdf: const [], nomeArquivo: 'x'), throwsA(isA<ErroLeitor>()));
      expect(() => montarPedidoLeitura(pdf: utf8.encode('PK zip'), nomeArquivo: 'x.zip'),
          throwsA(isA<ErroLeitor>().having((e) => e.mensagem, 'mensagem', contains('não é um PDF'))));
      final grande = List<int>.filled(LeitorLaudo.maxBytesPdf + 1, 0)..setAll(0, utf8.encode('%PDF'));
      expect(() => montarPedidoLeitura(pdf: grande, nomeArquivo: 'x'), throwsA(isA<ErroLeitor>()));
    });
  });

  group('lerRespostaLeitura / LaudoLido.fromJson', () {
    test('lê todos os campos', () {
      final l = lerRespostaLeitura(jsonEncode({'id': 'abc', 'salvo': true, 'laudo': _laudo, 'modelo': 'claude-opus-5-5'}));
      expect(l.id, 'abc');
      expect(l.salvo, isTrue);
      expect(l.tipo, 'entrada');
      expect(l.data, '10/01/2025 09:00');
      expect(l.codigoImovel, '0001');
      expect(l.tipoImovel, 'Casa');
      expect(l.ambientes, hasLength(2));
      expect(l.ambientes.first.itens.last.subitem, isTrue);
      expect(l.ambientes.first.itens.last.pai, '1.1');
      expect(l.ambientes.last.itens, isEmpty);
      expect(l.totalItens, 2);
      expect(l.medidor('energia')!.leitura, '0012345');
      expect(l.medidor('energia')!.ligado, isTrue);
      expect(l.medidor('agua')!.numero, 'X12Y3456');
      expect(l.medidor('gas')!.naoPossui, isTrue);
      expect(l.medidor('gas')!.ligado, isNull);
      expect(l.chaves.quantidade, 3);
      expect(l.confianca, 'alta');
      expect(l.avisos, hasLength(1));
    });

    test('sem id: não salvo', () {
      final l = lerRespostaLeitura(jsonEncode({'id': null, 'salvo': false, 'laudo': _laudo}));
      expect(l.id, isNull);
      expect(l.salvo, isFalse);
    });

    test('tolerante: campos ausentes, tipos errados, leitura com série, ligado em texto', () {
      final l = LaudoLido.fromJson({
        'tipo': 'VISTORIA',
        'codigo_imovel': 77,
        'ambientes': [
          {'nome': 'Cozinha', 'itens': [{'nome': 'Piso', 'subitem': 'true'}, 'lixo']},
          'lixo',
        ],
        'medidores': [
          {'tipo': 'Água', 'ligado': 'LIGADO', 'leitura': 'Y17S023422'},
          {'tipo': 'energia', 'ligado': 'nao', 'leitura': '000 200'},
          {'tipo': 'vapor'},
        ],
        'chaves': {'quantidade': -1},
        'avisos': ['', 3, 'ok'],
        'confianca': 'total',
      });
      expect(l.tipo, 'outro');
      expect(l.codigoImovel, '77');
      expect(l.ambientes, hasLength(1));
      expect(l.ambientes.single.itens.single.subitem, isTrue);
      expect(l.medidores, hasLength(2));
      expect(l.medidores.first.tipo, 'agua');
      expect(l.medidores.first.ligado, isTrue);
      expect(l.medidores.first.numero, 'Y17S023422');
      expect(l.medidores.first.leitura, '');
      expect(l.medidores.last.ligado, isFalse);
      expect(l.medidores.last.leitura, '000200');
      expect(l.chaves.quantidade, isNull);
      expect(l.avisos, ['ok']);
      expect(l.confianca, 'media');
    });

    test('toJson → fromJson mantém o laudo', () {
      final a = LaudoLido.fromJson(_laudo);
      final b = LaudoLido.fromJson(jsonDecode(jsonEncode(a.toJson())) as Map);
      expect(jsonEncode(b.toJson()), jsonEncode(a.toJson()));
    });

    test('lança ErroLeitor fora do formato', () {
      expect(() => lerRespostaLeitura('<html>'), throwsA(isA<ErroLeitor>()));
      expect(() => lerRespostaLeitura('{"id":"x"}'), throwsA(isA<ErroLeitor>()));
    });
  });

  test('LaudoResumo.fromJson (linha da RPC app_buscar_laudos)', () {
    final r = LaudoResumo.fromJson({
      'id': 'u1',
      'nome_arquivo': 'entrada.pdf',
      'tipo': 'entrada',
      'endereco': 'Rua das Flores, 100',
      'codigo_imovel': '0001',
      'data_laudo': '10/01/2025',
      'confianca': 'alta',
      'criado_em': '2026-10-25T12:00:00+00:00',
      'meu': false,
    });
    expect(r.id, 'u1');
    expect(r.nomeArquivo, 'entrada.pdf');
    expect(r.codigoImovel, '0001');
    expect(r.criadoEm, DateTime.utc(2026, 10, 25, 12));
    expect(r.meu, isFalse);
  });

  group('mensagemErroLeitor', () {
    test('mensagem da função (pt-BR) com o código; a do gateway vira texto por código', () {
      expect(mensagemErroLeitor(413, '{"erro":"PDF grande demais (máx. ~15 MB). Mande o texto do laudo."}'),
          'PDF grande demais (máx. ~15 MB). Mande o texto do laudo. (erro 413)');
      expect(mensagemErroLeitor(401, '{"msg":"Invalid JWT"}'), startsWith('Acesso negado'));
      expect(mensagemErroLeitor(504, ''), startsWith('Tempo esgotado'));
      expect(mensagemErroLeitor(500, '{}'), contains('erro 500'));
    });
  });

  group('LeitorLaudo (HTTP simulado)', () {
    tearDown(() => LeitorLaudo.criarCliente = http.Client.new);

    test('ler sem login: usa a chave anon e devolve a leitura sem gravar', () async {
      late http.Request pedido;
      LeitorLaudo.criarCliente = () => MockClient((r) async {
            pedido = r;
            return http.Response.bytes(utf8.encode(jsonEncode({'id': null, 'salvo': false, 'laudo': _laudo})), 200,
                headers: {'content-type': 'application/json; charset=utf-8'});
          });
      final l = await LeitorLaudo.ler(pdf: utf8.encode('%PDF-1.4 x'), nomeArquivo: 'e.pdf');
      expect(pedido.url.path, '/functions/v1/ler-laudo');
      expect(pedido.headers['Authorization'], 'Bearer ${Sessao.chaveAnon}');
      expect((jsonDecode(pedido.body) as Map)['nomeArquivo'], 'e.pdf');
      expect(l.salvo, isFalse);
      expect(l.ambientes, hasLength(2));
    });

    test('erro do servidor vira ErroLeitor em português', () async {
      LeitorLaudo.criarCliente = () => MockClient((r) async => http.Response.bytes(
          utf8.encode('{"erro":"A IA não aceitou este arquivo (PDF protegido, corrompido ou grande demais)."}'), 502));
      expect(
        () => LeitorLaudo.ler(pdf: utf8.encode('%PDF-1.4 x'), nomeArquivo: 'e.pdf'),
        throwsA(isA<ErroLeitor>().having((e) => e.mensagem, 'mensagem', contains('não aceitou'))),
      );
    });

    test('falha de rede vira ErroLeitor', () async {
      LeitorLaudo.criarCliente = () => MockClient((r) async => throw http.ClientException('falhou'));
      expect(() => LeitorLaudo.ler(pdf: utf8.encode('%PDF-1.4 x'), nomeArquivo: 'e.pdf'), throwsA(isA<ErroLeitor>()));
    });

    test('buscar e abrir pedem login', () async {
      expect(() => LeitorLaudo.buscar('rua'), throwsA(isA<ErroLeitor>()));
      expect(() => LeitorLaudo.abrir('u1'), throwsA(isA<ErroLeitor>()));
    });
  });
}
