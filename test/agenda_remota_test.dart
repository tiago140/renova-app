import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/sessao.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _resposta = '''
[
  {"id":"pl-2","dia":"2026-10-26","inicio":"2026-10-26T14:00","tipo":"SAIDA",
   "imobiliaria":"RE/MAX LÍDER","endereco":"RUA WILLIAM NEUMANN, Nº 780","bairro":"VILA VAKULA",
   "cidade":"","obs":"Chaves na portaria","m2":438,"mobiliado":true,"vistoriador":"Eduardo Luiz",
   "lat":-23.5,"lng":-47.4},
  {"id":"pl-1","dia":"2026-10-26","inicio":"2026-10-26T09:00","tipo":"ENTRADA",
   "imobiliaria":"AE PATRIMÔNIO","endereco":"RUA ANTENOR FRAGA DA MOTTA, 359","bairro":"JARDIM WANEL VILLE V",
   "cidade":"Sorocaba","obs":"","m2":null,"mobiliado":false,"vistoriador":"","lat":null,"lng":null},
  {"id":"pl-3","dia":"2026-10-25","inicio":"Manhã","tipo":"CONSTATACAO","m2":"72,5","mobiliado":false},
  {"id":"pl-4","dia":"2026-10-27","inicio":"2026-10-27T08:30","tipo":"REVISTORIA","m2":120,"mobiliado":true},
  {"id":"","dia":"2026-10-27","tipo":"ENTRADA"},
  {"id":"pl-x","dia":"data ruim","tipo":"ENTRADA"},
  "lixo"
]
''';

void main() {
  test('vistoria já concluída no sistema chega marcada e fica no cache', () {
    final a = AgendaItem.fromJson({'id': 'x', 'dia': '2027-01-02', 'feita': true});
    expect(a.feita, isTrue);
    expect(AgendaItem.fromJson(a.toJson()).feita, isTrue);
    expect(AgendaItem.fromJson({'id': 'y', 'dia': '2027-01-02'}).feita, isFalse);
  });

  group('TipoAgenda', () {
    test('lê os códigos do painel e variações com acento', () {
      expect(TipoAgenda.ler('ENTRADA'), TipoAgenda.entrada);
      expect(TipoAgenda.ler('SAIDA'), TipoAgenda.saida);
      expect(TipoAgenda.ler('Saída'), TipoAgenda.saida);
      expect(TipoAgenda.ler('REVISTORIA'), TipoAgenda.revistoria);
      expect(TipoAgenda.ler('CONSTATAÇÃO'), TipoAgenda.constatacao);
      expect(TipoAgenda.ler(null), TipoAgenda.entrada);
    });

    test('rótulos e cores combinados com o dono', () {
      expect(TipoAgenda.entrada.rotulo, 'Entrada');
      expect(TipoAgenda.saida.rotulo, 'Saída');
      expect(TipoAgenda.constatacao.rotulo, 'Constatação');
      expect(TipoAgenda.revistoria.rotulo, 'Revistoria');
      expect(TipoAgenda.entrada.cor, const Color(0xFF137A45));
      expect(TipoAgenda.saida.cor, const Color(0xFFB42318));
      expect(TipoAgenda.constatacao.cor, const Color(0xFF255EC9));
      expect(TipoAgenda.revistoria.cor, const Color(0xFFF26B1D));
      expect(TipoAgenda.constatacao.codigo, 'CONSTATACAO');
    });
  });

  group('lerAgenda', () {
    final itens = lerAgenda(_resposta);

    test('ignora itens sem id, com data inválida ou que não são objetos', () {
      expect(itens.map((i) => i.id), ['pl-3', 'pl-1', 'pl-2', 'pl-4']);
    });

    test('ordena por dia e horário (texto sem hora vai para o começo do dia)', () {
      expect(itens.first.horario, 'Manhã');
      expect(itens[1].horario, '09:00');
      expect(itens[2].horario, '14:00');
      expect(itens[3].dataHora, DateTime(2026, 10, 27, 8, 30));
    });

    test('preenche os campos', () {
      final i = itens.firstWhere((i) => i.id == 'pl-2');
      expect(i.dia, DateTime(2026, 10, 26));
      expect(i.tipo, TipoAgenda.saida);
      expect(i.imobiliaria, 'RE/MAX LÍDER');
      expect(i.endereco, 'RUA WILLIAM NEUMANN, Nº 780');
      expect(i.local, 'VILA VAKULA');
      expect(i.enderecoCompleto, 'RUA WILLIAM NEUMANN, Nº 780, VILA VAKULA');
      expect(i.obs, 'Chaves na portaria');
      expect(i.m2, 438);
      expect(i.mobiliado, isTrue);
      expect(i.vistoriador, 'Eduardo Luiz');
      expect(i.temCoordenadas, isTrue);
      expect(itens.firstWhere((i) => i.id == 'pl-1').temCoordenadas, isFalse);
      expect(itens.firstWhere((i) => i.id == 'pl-3').m2, 72.5);
    });

    test('aceita nomes de coluna crus do painel (empresa, imovel, geo_lat)', () {
      final l = lerAgenda('[{"id":"a","dia":"2026-10-30","empresa":"X","imovel":"Rua Y","geo_lat":1,"geo_lng":2}]');
      expect(l.single.imobiliaria, 'X');
      expect(l.single.endereco, 'Rua Y');
      expect(l.single.lat, 1);
    });

    test('origem da saída/revistoria (indicada pelo painel ou achada pelo endereço)', () {
      final l = lerAgenda('[{"id":"s","dia":"2026-10-30","tipo":"SAIDA","origem":{"id":"u-1","tipo":"Entrada",'
          '"data":"2026-03-02T12:00:00Z","vistoriador":"Fulano","endereco":"Rua Y, 1"}},'
          '{"id":"r","dia":"2026-10-30","tipo":"REVISTORIA","origem":{"tipo":"saida"}},'
          '{"id":"e","dia":"2026-10-30","tipo":"ENTRADA"}]');
      final o = l.firstWhere((i) => i.id == 's').origem!;
      expect(o.id, 'u-1');
      expect(o.tipo, 'entrada');
      expect(o.tipoVistoria, TipoVistoria.entrada);
      expect(o.vistoriador, 'Fulano');
      expect(o.endereco, 'Rua Y, 1');
      expect(o.rotulo, startsWith('Entrada de 02/03/2026'));
      expect(l.firstWhere((i) => i.id == 'r').origem, isNull, reason: 'sem id não vale');
      expect(l.firstWhere((i) => i.id == 'e').origem, isNull);
      final volta = lerAgenda(jsonEncode([for (final i in l) i.toJson()]));
      expect(volta.firstWhere((i) => i.id == 's').origem!.toJson(), o.toJson());
      expect(volta.firstWhere((i) => i.id == 'e').toJson().containsKey('origem'), isFalse);
    });

    test('código RV do painel (codigo; codigo_rv também serve)', () {
      final l = lerAgenda('[{"id":"a","dia":"2026-10-30","codigo":" RV-2026-00042 "},'
          '{"id":"b","dia":"2026-10-30","codigo_rv":"RV-2026-00043"},'
          '{"id":"c","dia":"2026-10-30"}]');
      expect(l.map((i) => i.codigo), ['RV-2026-00042', 'RV-2026-00043', '']);
      final volta = lerAgenda(jsonEncode([for (final i in l) i.toJson()]));
      expect(volta.map((i) => i.codigo), ['RV-2026-00042', 'RV-2026-00043', '']);
      expect(volta.last.toJson().containsKey('codigo'), isFalse, reason: 'sem código o cache fica igual ao de antes');
    });

    test('cache antigo (sem código) continua abrindo', () {
      const antigo = '{"versao":1,"email":"a@b.com","salvoEm":"2026-10-25T08:12:00.000",'
          '"itens":[{"id":"x","dia":"2026-10-30","inicio":"09:00","tipo":"ENTRADA","endereco":"Rua Y"}]}';
      final r = lerArquivoCache(antigo, email: 'a@b.com')!;
      expect(r.itens.single.codigo, '');
      expect(r.itens.single.endereco, 'Rua Y');
    });

    test('JSON inesperado dá FormatException', () {
      expect(() => lerAgenda('{"erro":"x"}'), throwsFormatException);
      expect(() => lerAgenda('não é json'), throwsFormatException);
      expect(lerAgenda('[]'), isEmpty);
    });

    test('toJson → lerAgenda volta igual', () {
      final volta = lerAgenda(jsonEncode([for (final i in itens) i.toJson()]));
      expect(volta.map((i) => i.toJson()).toList(), itens.map((i) => i.toJson()).toList());
    });
  });

  group('aviso de tamanho e móveis', () {
    test('grande e mobiliado', () {
      expect(avisoTamanho(438, true), 'Imóvel grande: 438 m² · mobiliado — reserve mais tempo');
    });

    test('só grande (limite 200 m²)', () {
      expect(avisoTamanho(200, false), 'Imóvel grande: 200 m² — reserve mais tempo');
      expect(avisoTamanho(2000, false), 'Imóvel grande: 2.000 m² — reserve mais tempo');
      expect(avisoTamanho(199.5, false), isNull);
    });

    test('só com móveis', () {
      expect(avisoTamanho(120, true), 'Imóvel com móveis (120 m²) — reserve mais tempo para conferir a mobília');
      expect(avisoTamanho(null, true), 'Imóvel com móveis — reserve mais tempo para conferir a mobília');
    });

    test('nada a avisar', () {
      expect(avisoTamanho(null, false), isNull);
      expect(avisoTamanho(80, false), isNull);
    });

    test('resumo neutro', () {
      expect(resumoTamanho(80, false), '80 m² · sem móveis');
      expect(resumoTamanho(72.5, true), '72,5 m² · com móveis');
      expect(resumoTamanho(null, true), 'Com móveis');
      expect(resumoTamanho(null, false), isNull);
      expect(resumoTamanho(0, false), isNull);
    });

    test('no item', () {
      final i = lerAgenda(_resposta).firstWhere((i) => i.id == 'pl-2');
      expect(i.avisoPorte, 'Imóvel grande: 438 m² · mobiliado — reserve mais tempo');
      expect(i.imovelGrande, isTrue);
    });
  });

  group('horário', () {
    test('formatos do painel', () {
      expect(horarioDe('2026-10-19T09:00'), '09:00');
      expect(horarioDe('2026-10-19T09:00:00'), '09:00');
      expect(horarioDe('9h30'), '09:30');
      expect(horarioDe('8:15'), '08:15');
      expect(horarioDe('14h'), '14:00');
      expect(horarioDe('Manhã'), 'Manhã');
      expect(horarioDe('2026-10-19'), '');
      expect(horarioDe(''), '');
    });
  });

  group('dias', () {
    final hoje = DateTime(2026, 10, 25, 15, 30);

    test('rótulos relativos', () {
      expect(rotuloDia(DateTime(2026, 10, 25), hoje: hoje), 'Hoje');
      expect(rotuloDia(DateTime(2026, 10, 26), hoje: hoje), 'Amanhã');
      expect(rotuloDia(DateTime(2026, 10, 24), hoje: hoje), 'Ontem');
      expect(rotuloDia(DateTime(2026, 10, 28), hoje: hoje), 'qua., 28/10');
    });

    test('agrupa mantendo a ordem', () {
      final g = agruparPorDia(lerAgenda(_resposta));
      expect(g.keys, [DateTime(2026, 10, 25), DateTime(2026, 10, 26), DateTime(2026, 10, 27)]);
      expect(g[DateTime(2026, 10, 26)]!.map((i) => i.id), ['pl-1', 'pl-2']);
    });
  });

  group('cache', () {
    test('salva e lê de volta só para o mesmo e-mail', () {
      final itens = lerAgenda(_resposta);
      final quando = DateTime(2026, 10, 25, 8, 12);
      final arquivo = jsonEncode(montarCache(' Eduardo@Gmail.com ', itens, quando));
      final r = lerArquivoCache(arquivo, email: 'eduardo@gmail.com')!;
      expect(r.doCache, isTrue);
      expect(r.atualizadoEm, quando);
      expect(r.itens.map((i) => i.id), itens.map((i) => i.id));
      expect(lerArquivoCache(arquivo, email: 'outro@gmail.com'), isNull);
      expect(lerArquivoCache('corrompido', email: 'eduardo@gmail.com'), isNull);
    });
  });

  group('sessão (funções puras)', () {
    test('e-mail', () {
      expect(normalizarEmail('  Fulano@Renova.COM.br '), 'fulano@renova.com.br');
      expect(emailValido('a@b.co'), isTrue);
      expect(emailValido('sem-arroba'), isFalse);
      expect(emailValido('a@b'), isFalse);
      expect(nomeDoEmail('pedro.henrique@x.com'), 'Pedro Henrique');
      expect(nomeDoEmail('eduardoluizvanzo38@gmail.com'), 'Eduardoluizvanzo');
    });

    test('mensagens de erro em português', () {
      expect(mensagemErroLogin(const AuthApiException('Token has expired or is invalid', code: 'otp_expired')),
          contains('Código errado ou vencido'));
      expect(mensagemErroLogin(const AuthApiException('email rate limit exceeded', statusCode: '429')),
          contains('Aguarde um minuto'));
      expect(mensagemErroLogin(AuthRetryableFetchException()), contains('Sem internet'));
      expect(mensagemErroLogin(const AuthApiException('Error sending magic link email', statusCode: '500')),
          contains('não conseguiu enviar o e-mail'));
      expect(mensagemErroLogin(const PostgrestException(message: 'Could not find the function', code: 'PGRST202')),
          contains('não está preparado'));
    });
  });
}
