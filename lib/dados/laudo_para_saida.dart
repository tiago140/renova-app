import '../dominio/modelos.dart';
import '../dominio/reparos.dart';
import 'entrada_saida.dart';
import 'leitor_laudo.dart';

/// Laudo lido (PDF) → ambientes e itens da entrada para montar a saída.
List<AmbienteEntrada> estruturaDoLaudo(LaudoLido laudo) => [
      for (final a in laudo.ambientes)
        AmbienteEntrada(a.nome, [
          for (final i in a.itens)
            ItemEntrada(numero: i.numero, nome: i.nome, texto: i.texto, paiNumero: i.subitem ? i.pai : ''),
        ]),
    ];

/// Laudo lido → o que a saída guarda da entrada (chaves, medidores, origem).
ResumoEntrada resumoDoLaudo(LaudoLido laudo) => ResumoEntrada(
      origem: 'laudo',
      data: DateTime.tryParse(laudo.data),
      vistoriador: laudo.vistoriador,
      empresa: laudo.empresa,
      quantidadeChaves: laudo.chaves.quantidade,
      descricaoChaves: laudo.chaves.descricao,
      medidores: [
        for (final m in laudo.medidores)
          if (TipoMedidor.values.asNameMap()[m.tipo] case final t?)
            MedidorEntrada(tipo: t, ligado: m.ligado, numero: m.numero, leitura: m.leitura, naoPossui: m.naoPossui),
      ],
    );

/// Texto de item que diz que nada mudou na saída ("Sem alteração", "Conforme
/// entrada"…): não vira item da revistoria.
final _semApontamento = RegExp(
    r'^(sem (nenhuma )?altera|sem apontamento|sem avaria|nada consta|nao se aplica|'
    r'conforme (a )?(vistoria de )?entrada|igual (a )?(vistoria de )?entrada|ok\.?$)');

final _faxina = RegExp(r'^(faxina|limpeza|realizar (a )?faxina)');

String _semAcento(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[áàâãä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[íìîï]'), 'i')
    .replaceAll(RegExp('[óòôõö]'), 'o')
    .replaceAll(RegExp('[úùûü]'), 'u')
    .replaceAll('ç', 'c')
    .trim();

/// Laudo da SAÍDA lido (PDF) → ambientes e itens da revistoria, como
/// `Banco.montarRevistoriaDaSaida`: em cada ambiente, primeiro a faxina (um item
/// "Faxina" com o texto do laudo) e depois cada item apontado, com o texto do
/// laudo para conferir o reparo. Sem subitens; item sem texto ou "sem
/// alteração" fica de fora, e ambiente sem nada também.
List<AmbienteEntrada> estruturaRevistoriaDoLaudo(LaudoLido laudo) => [
      for (final a in laudo.ambientes)
        if (_itensRevistoria(a) case final itens when itens.isNotEmpty) AmbienteEntrada(a.nome, itens),
    ];

List<ItemEntrada> _itensRevistoria(AmbienteLido a) {
  final faxinas = <String>[];
  final apontados = <ItemEntrada>[];
  for (final i in a.itens) {
    final texto = i.texto.trim();
    final nome = _semAcento(i.nome);
    final t = _semAcento(texto);
    if (_faxina.hasMatch(nome) || _faxina.hasMatch(t)) {
      // Texto curto ("Necessária", "Faxina sim") = o texto padrão; "não necessária" fica de fora.
      if (texto.isNotEmpty && !_semApontamento.hasMatch(t) && !t.startsWith('nao ')) {
        faxinas.add(t.length <= 25 ? textoFaxinaPadrao : texto);
      }
      continue;
    }
    if (texto.isEmpty || _semApontamento.hasMatch(t)) continue;
    apontados.add(ItemEntrada(nome: i.nome.isEmpty ? 'Item' : i.nome, texto: texto));
  }
  return [
    if (faxinas.isNotEmpty) ItemEntrada(nome: 'Faxina', texto: faxinas.toSet().join(' ')),
    ...apontados,
  ];
}

/// Laudo da saída lido → o que a revistoria guarda da origem.
ResumoEntrada resumoRevistoriaDoLaudo(LaudoLido laudo) => ResumoEntrada(
      origem: 'laudo',
      data: DateTime.tryParse(laudo.data),
      vistoriador: laudo.vistoriador,
      empresa: laudo.empresa,
    );
