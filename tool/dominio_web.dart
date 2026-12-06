// Ponte do domínio para o app do iPhone (webapp Renova Campo).
// Compila as MESMAS regras do app Android (lib/dominio) para JavaScript:
//   dart compile js -O2 -o dominio.js tool/dominio_web.dart
// O webapp chama globalThis.rvDominio(op, argsJson) e recebe JSON de volta.
// Nada aqui tem regra própria: só converte JSON <-> classes do domínio.
import 'dart:convert';
import 'dart:js_interop';

import 'package:renova_vistoria/dominio/coerencia.dart';
import 'package:renova_vistoria/dominio/comparacao_saida.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/copiar_item.dart';
import 'package:renova_vistoria/dominio/estrutura.dart';
import 'package:renova_vistoria/dominio/fechamento.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/marcas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/revisao.dart';
import 'package:renova_vistoria/dominio/nome_digitado.dart';
import 'package:renova_vistoria/dominio/organizacao.dart';
import 'package:renova_vistoria/dominio/redator.dart';
import 'package:renova_vistoria/dominio/reparos.dart';

@JS('rvDominio')
external set _rvDominio(JSFunction f);

Fichas? _fichas;
ModelosPainel? _modelos;
const _redator = Redator();

void main() {
  _rvDominio = ((JSString op, JSString args) {
    try {
      final a = (jsonDecode(args.toDart) as Map).cast<String, Object?>();
      return jsonEncode({'ok': _chamar(op.toDart, a)}).toJS;
    } catch (e, st) {
      return jsonEncode({'erro': '$e', 'pilha': '$st'.split('\n').take(6).join('\n')}).toJS;
    }
  }).toJS;
}

String _s(Object? v) => v == null ? '' : '$v';
int _n(Object? v, [int padrao = 0]) => v is num ? v.toInt() : (int.tryParse(_s(v)) ?? padrao);
bool _b(Object? v) => v == true || v == 1 || v == '1' || v == 'true';
List<Map<String, Object?>> _l(Object? v) => [for (final x in (v as List? ?? const [])) (x as Map).cast<String, Object?>()];

Item _item(Map<String, Object?> j) => Item(
      id: _s(j['id']),
      ambienteId: _s(j['ambiente_id']),
      nome: _s(j['nome']),
      quantidade: _n(j['quantidade'], 1) < 1 ? 1 : _n(j['quantidade'], 1),
      material: _s(j['material']),
      pintura: _s(j['pintura']),
      cor: _s(j['cor']),
      estado: _s(j['estado']),
      descricao: _s(j['descricao']),
      ordem: _n(j['ordem']),
      subitem: _b(j['subitem']),
      cantos: _b(j['cantos']),
      paiId: j['pai_id'] == null ? null : _s(j['pai_id']),
      ficha: _s(j['ficha']),
      entradaItemId: j['entrada_item_id'] == null ? null : _s(j['entrada_item_id']),
      entradaTexto: _s(j['entrada_texto']),
      situacao: _s(j['situacao']),
      classificacao: _s(j['classificacao']),
      reparo: _s(j['reparo']),
    );

Ambiente _amb(Map<String, Object?> j) => Ambiente(
      id: _s(j['id']),
      vistoriaId: _s(j['vistoria_id']),
      nome: _s(j['nome']),
      complemento: _s(j['complemento']),
      observacao: _s(j['observacao']),
      ordem: _n(j['ordem']),
      faxina: j['faxina'] == null ? null : _b(j['faxina']),
      faxinaTexto: _s(j['faxina_texto']),
    );

({List<Ambiente> ambientes, Map<String, List<Item>> itens, Map<String, List<String?>> marcacoes}) _estrutura(Map<String, Object?> a) {
  final ambientes = [for (final x in _l(a['ambientes'])) _amb(x)]..sort((x, y) => x.ordem.compareTo(y.ordem));
  final itens = <String, List<Item>>{};
  for (final x in _l(a['itens'])) {
    final i = _item(x);
    (itens[i.ambienteId] ??= []).add(i);
  }
  for (final l in itens.values) {
    l.sort((x, y) => x.ordem.compareTo(y.ordem));
  }
  final marcacoes = <String, List<String?>>{
    for (final e in ((a['marcacoes'] as Map?) ?? const {}).entries)
      '${e.key}': [for (final m in (e.value as List? ?? const [])) m == null ? null : '$m'],
  };
  return (ambientes: ambientes, itens: itens, marcacoes: marcacoes);
}

Map<String, Object?> _comp(Componente c) => c.paraJson();

Object? _chamar(String op, Map<String, Object?> a) {
  switch (op) {
    case 'init':
      _fichas = Fichas.deJson(_s(a['fichas']));
      if (_s(a['marcas']).isNotEmpty) Marcas.instancia = Marcas.deJson(_s(a['marcas']));
      if (_s(a['modelos']).isNotEmpty) _modelos = ModelosPainel.deJson(_s(a['modelos']));
      return {'versao': _fichas!.versao, 'fichas': _fichas!.fichas.length, 'modelos': _modelos != null};

    case 'ambiente':
      final m = _modelos!;
      final nome = _s(a['nome']);
      final principal = a['principal'] == null ? null : _s(a['principal']);
      return {
        'tipo': m.tipoParecido(nome),
        'itens': [for (final i in m.itensIniciais(nome, ModeloAmbiente.painel)) {'nome': i.nome, 'cantos': i.cantos}],
        'subitens': m.subitensPara(nome, principal: principal),
        'checklist': m.checklistPara(nome, principal),
      };

    case 'igual':
      return Componente.deJson((a['a'] as Map).cast<String, Object?>()).igualA(Componente.deJson((a['b'] as Map).cast<String, Object?>()));

    case 'situacoes':
      return [for (final x in lerSituacoes(a['dados'])) x.paraJson()];

    case 'refazer':
      final pedidos = lerPedidosRefazer(a['dados'], vistoriaId: _s(a['vistoria']));
      final e = _estrutura(a);
      return {
        'pedidos': [for (final p in pedidos) {...p.paraJson(), 'estado': p.estado.name}],
        'liberados': itensLiberados(pedidos, e.itens),
        'emAberto': pedidosEmAberto(pedidos),
      };

    case 'trocas':
      TrocasAprendidas.usar([
        for (final p in (a['pares'] as List? ?? const []))
          if (p is List && p.length >= 2) ('${p[0]}', '${p[1]}'),
      ]);
      return {'quantas': TrocasAprendidas.quantas};

    case 'ficha':
      return _ficha(a);

    case 'marcas':
      final m = Marcas.instancia;
      final cats = categoriasDoItem(_s(a['fichaId']), _s(a['item']));
      if (m == null || cats == null) return <String>[];
      return m.sugerir(cats, _s(a['texto']), limite: 8, destaques: destaquesDaFicha[_s(a['fichaId'])] ?? const []);

    case 'peca':
      final nome = _s(a['nome']);
      final p = perfilDaPeca(nome, ficha: _s(a['ficha']), item: _s(a['item']));
      return {
        'rotuloTipo': p.rotuloTipo,
        'tipos': p.tipos,
        'materiais': materiaisDaPeca(nome, ficha: _s(a['ficha']), item: _s(a['item'])),
        'marcas': Marcas.instancia == null || p.marcas.isEmpty ? <String>[] : Marcas.instancia!.sugerir(p.marcas, _s(a['texto']), limite: _b(a['todas']) ? 400 : 8),
        'completo': p.completo,
        'funciona': p.funciona,
        'rotuloVariante': p.rotuloVariante,
        'variantes': p.variantes,
        'conservacoes': conservacoesPara(nome),
        'completudes': completudeComponente,
        'funcionamentos': funcionamentosPara(nome),
        'problemas': problemasComuns(nome),
        'iluminacao': ehIluminacao(nome),
        'estruturaFixa': ehEstruturaFixa(nome),
        'lampadas': tiposLampada,
        'semLampada': semLampada,
      };

    case 'componentes':
      final antes = componentesDe(respostasDeJson(_s(a['ficha'])));
      final depois = [for (final c in _l(a['lista'])) Componente.deJson(c)];
      final r = comComponentes(respostasDeJson(_s(a['ficha'])), depois);
      return {
        'ficha': respostasParaJson(r),
        'frase': fraseComponentes(depois),
        'texto': textoComComponentesTrocados(_s(a['texto']), antes, depois),
        'lista': [for (final c in componentesDe(r)) _comp(c)],
      };

    case 'corrigir':
      final r = _redator.corrigirSemInternet(_s(a['texto']));
      return {'texto': r.texto, 'alteracoes': r.alteracoes, 'avisos': r.avisos};

    case 'nome':
      return nomeSemCaixaAlta(_s(a['nome']));

    case 'coerencia':
      return coerenciaDoItem(_item((a['item'] as Map).cast<String, Object?>()), _fichas!, garantia: _s(a['garantia']));

    case 'pendencias':
      final e = _estrutura(a);
      final saida = _b(a['saida']);
      final lista = saida
          ? pendenciasSaida(e.ambientes, e.itens, e.marcacoes)
          : pendencias(e.ambientes, e.itens, e.marcacoes, fichas: _fichas, garantia: _s(a['garantia']));
      return [
        for (final p in lista)
          {
            'ambiente_id': p.ambiente.id,
            'item_id': p.item?.id,
            'falta': p.falta.name,
            'detalhe': p.detalhe,
            'descricao': p.descricao,
            'importante': p.importante,
          },
      ];

    case 'reparos':
      final e = _estrutura(a);
      final lista = sugestaoDeReparos(e.ambientes, e.itens, e.marcacoes, fichas: _fichas, incluirRemovidos: _b(a['incluirRemovidos']));
      return [
        for (final r in lista)
          {
            'numero': r.numero,
            'ambiente_id': r.ambiente.id,
            'ambiente': r.ambiente.titulo,
            'item_id': r.item.id,
            'item': r.item.nome,
            'defeito': r.defeito,
            'reparo': r.reparo,
            'origem': r.origem,
            'chave': r.chave,
            'reparoSugerido': r.reparoSugerido,
            'removido': r.removido,
            'editado': r.editado,
          },
      ];

    case 'numeracao':
      final e = _estrutura(a);
      return numeracao(e.ambientes, e.itens);

    case 'ajustarReparo':
      return respostasParaJson(ajustarReparo(respostasDeJson(_s(a['ficha'])), _s(a['chave']),
          reparo: a['reparo'] == null ? null : _s(a['reparo']), removido: a['removido'] == null ? null : _b(a['removido'])));

    case 'reparoManual':
      return respostasParaJson(reparoManual(respostasDeJson(_s(a['ficha'])),
          indice: a['indice'] == null ? null : _n(a['indice']),
          descricao: a['descricao'] == null ? null : _s(a['descricao']),
          reparo: a['reparo'] == null ? null : _s(a['reparo'])));

    case 'classificar':
      final t = _s(a['texto']);
      final item = _s(a['item']);
      return {
        'classificacao': classificacaoSugerida(t, item: item),
        'estrutura': sugereEstrutura(t, item: item),
        'reparoLocador': reparoLocadorPara(t),
        'reparo': t.trim().isEmpty ? '' : reparoParaTexto(t, item),
        'classificacoes': [
          for (final c in Classificacao.values) {'id': c.name, 'rotulo': c.rotulo, 'artigo': c.artigo},
        ],
      };

    case 'pecasSaida':
      // Saída × entrada pelas peças: o que falta, queimou, piorou ou trocou de marca.
      final entrada = componentesDe(respostasDeJson(_s(a['fichaEntrada'])));
      final atuais = _l(a['pecas']);
      final pecas = [
        for (var i = 0; i < entrada.length; i++)
          i < atuais.length
              ? PecaNaSaida(entrada[i],
                  presentes: _n(atuais[i]['presentes'], entrada[i].quantidade),
                  queimadas: _n(atuais[i]['queimadas']),
                  estado: _s(atuais[i]['estado']),
                  marca: _s(atuais[i]['marca']))
              : PecaNaSaida(entrada[i], presentes: entrada[i].quantidade, queimadas: entrada[i].queimadas, estado: entrada[i].conservacao, marca: entrada[i].marca),
      ];
      return {
        'entrada': [for (final c in entrada) _comp(c)],
        'apontamentos': apontamentosDasPecas(pecas, nomeItem: _s(a['item'])),
      };

    case 'copiar':
      // Copiar a estrutura (material, pintura, cor…) de um item igual de outro ambiente.
      final origem = estruturaDasRespostas(respostasDeJson(_s(a['origem'])));
      return respostasParaJson(aplicarCopia(respostasDeJson(_s(a['ficha'])), origem));

    case 'fotosMinimas':
      return fotosMinimasDoItem(_s(a['nome']));

    case 'garantia':
      final g = _s(a['garantia']);
      return {'pedePinturaNova': garantiaPedePinturaNova(g), 'nome': nomeDaGarantia(g), 'proibida': palavraProibidaNaGarantia(_s(a['texto']), g)};
  }
  throw ArgumentError('operação desconhecida: $op');
}

Map<String, Object?> _ficha(Map<String, Object?> a) {
  final fs = _fichas!;
  final nome = _s(a['item']);
  final ambiente = _s(a['ambiente']);
  final saida = _b(a['saida']);
  final f = fs.fichaPara(nome);
  var r = respostasDeJson(_s(a['ficha']));

  if (a['definir'] is Map) {
    final d = (a['definir'] as Map).cast<String, Object?>();
    final id = _s(d['id']);
    final v = d['valor'];
    final novo = {...r};
    final vazio = v == null || (v is String && v.isEmpty) || (v is List && v.isEmpty) || (v is Map && v.isEmpty);
    if (vazio) {
      novo.remove(id);
    } else {
      novo[id] = v;
    }
    r = limparAoTrocarAcabamento(novo, id);
  }
  if (_b(a['carregar']) && !saida) {
    r = comTipoPeloNome(f, nome, r);
    if (r.isEmpty && garantiaPedePinturaNova(_s(a['garantia'])) && fichasDaPinturaNova.contains(f.id)) r = {'pintura': 'nova'};
  }

  final aparelho = '${r['aparelho'] ?? ''}';
  List<Opcao> ops(Campo c) => f.opcoesPara(c, nome, aparelhoEscolhido: aparelho, respostas: r, ambiente: ambiente);
  bool semOpcaoAqui(Campo c) {
    if (c.tipo != TipoCampo.escolha && c.tipo != TipoCampo.multi) return false;
    if (c.opcoes.isEmpty) return false;
    final v = r[c.id];
    if (v != null && !(v is String && v.isEmpty) && !(v is List && v.isEmpty)) return false;
    return ops(c).isEmpty;
  }

  List<Map<String, String>> cores(List<CorPaleta> l) => [for (final c in coresDaFicha(f.id, l)) {'nome': c.nome, 'hex': c.hex}];

  final campos = <Map<String, Object?>>[];
  for (final c in f.campos) {
    if (!(f.mostrar(c, r) && (!ehCampoDeComponentes(f, c) || temContagemAntiga(c, r)) && f.campoServe(c, nome, aparelhoEscolhido: aparelho) && !semOpcaoAqui(c))) continue;
    final m = <String, Object?>{
      'id': c.id,
      'rotulo': c.rotulo,
      'ajuda': c.ajuda,
      'tipo': c.tipo.name,
      'outro': c.outro,
      'semTeste': c.semTeste,
      'defeito': c.defeito,
      'unidade': c.unidade,
      'valor': r[c.id],
    };
    if (c.tipo == TipoCampo.escolha || c.tipo == TipoCampo.multi) {
      m['opcoes'] = [for (final o in ops(c)) {'valor': o.valor, 'negativo': o.negativo, 'dica': o.dica}];
      m['conhecidas'] = [for (final o in c.opcoes) o.valor];
    } else if (c.tipo == TipoCampo.contagem) {
      m['opcoes'] = [for (final o in c.opcoes) {'valor': o.valor, 'negativo': o.negativo}];
    } else if (c.tipo == TipoCampo.cor) {
      final paleta = f.paletaDe(c, r) ?? paletaTinta;
      m['comMarcas'] = paleta == paletaTinta;
      m['paletas'] = paleta == paletaTinta
          ? {for (final e in fs.paletas.entries) e.key: cores(e.value)}
          : {'': cores(f.coresDaPaleta(paleta).isEmpty ? (fs.paletas['Genéricas'] ?? const []) : f.coresDaPaleta(paleta))};
    } else if (c.id == 'marca') {
      m['marcas'] = Marcas.instancia != null && categoriasDoItem(f.id, nome) != null;
    }
    campos.add(m);
  }

  final usaFicha = f.id != 'generica' && f.campos.isNotEmpty;
  final item = a['itemJson'] is Map ? _item((a['itemJson'] as Map).cast<String, Object?>()) : null;
  String base;
  if (!usaFicha) {
    base = item == null ? '' : _redator.corrigir(_redator.compor(item.copyWith(descricao: ''))).texto;
  } else {
    final fr = fs.comporFrase(f, r);
    base = fr.isEmpty ? '' : _redator.corrigir(fr).texto;
  }
  final comps = componentesDe(r);
  var sug = _modelos == null || ambiente.isEmpty ? const <String>[] : _modelos!.checklistPara(ambiente, _b(a['subitem']) ? null : nome);
  if (sug.isEmpty) sug = sugestoesComponentes(f, f, nomeItem: nome);
  if (sug.isEmpty) sug = sugestoesComponentes(f, fs.generica, nomeItem: nome);
  final fichaJson = respostasParaJson(r);
  return {
    'fichaId': f.id,
    'fichaNome': f.nome,
    'usaFicha': usaFicha,
    'ficha': fichaJson,
    'respostas': r,
    'campos': campos,
    'frase': saida ? '' : juntarFraseEComponentes(base, comps),
    'componentes': [for (final c in comps) _comp(c)],
    'fraseComponentes': fraseComponentes(comps),
    'sugestoesComponentes': sug,
    'defeitos': [...defeitosDe(r, ficha: f), ...defeitosDosComponentes(comps)],
    'coerencia': item == null ? <String>[] : coerenciaDoItem(item.copyWith(ficha: fichaJson), fs, garantia: _s(a['garantia'])),
  };
}
