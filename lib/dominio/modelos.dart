/// Entidades da vistoria, na mesma estrutura do app atual:
/// Vistoria → Ambientes → Itens (com subitens) → Fotos.
library;

enum TipoVistoria { entrada, saida, constatacao, revistoria }

String rotuloTipo(TipoVistoria t) => switch (t) {
      TipoVistoria.entrada => 'Entrada',
      TipoVistoria.saida => 'Saída',
      TipoVistoria.constatacao => 'Constatação',
      TipoVistoria.revistoria => 'Revistoria',
    };

/// Tipo vindo do painel (ENTRADA, SAIDA, CONSTATACAO, REVISTORIA).
TipoVistoria tipoDoPainel(String? t) => switch ((t ?? '').toUpperCase()) {
      'SAIDA' || 'SAÍDA' => TipoVistoria.saida,
      'CONSTATACAO' || 'CONSTATAÇÃO' => TipoVistoria.constatacao,
      'REVISTORIA' => TipoVistoria.revistoria,
      _ => TipoVistoria.entrada,
    };

enum StatusVistoria { agendada, emAndamento, finalizadaAguardandoEnvio, enviada }

String rotuloStatus(StatusVistoria s) => switch (s) {
      StatusVistoria.agendada => 'AGENDADA',
      StatusVistoria.emAndamento => 'EM ANDAMENTO',
      StatusVistoria.finalizadaAguardandoEnvio => 'FINALIZADO AGUARDANDO ENVIO',
      StatusVistoria.enviada => 'ENVIADO',
    };

class Vistoria {
  final String id;
  final String endereco;
  final TipoVistoria tipo;
  final DateTime agendadaPara;
  final String solicitante;
  final String vistoriador;

  /// Local do imóvel para a trava de conclusão (geofence). Nulo = sem coordenadas.
  final double? latitude;
  final double? longitude;
  final int raioMetros;

  /// Exceção liberada pelo gestor no painel: permite concluir fora do raio.
  final bool excecaoLocal;
  final DateTime? inicio;
  final DateTime? fim;
  final StatusVistoria status;

  /// Descritivo do imóvel no cabeçalho do laudo.
  final String tipoImovel;
  final double? metragem;

  /// Faxinado para a vistoria? Nulo = não informado.
  final bool? faxinado;

  /// Chaves (obrigatório ao concluir, ver [faltasDasChaves]): com chaves
  /// (quantidade, foto e onde estão; a descrição é opcional) ou sem chaves com
  /// o motivo (fechadura com senha, portaria…). Nulo = não informado.
  final bool? comChaves;
  final int quantidadeChaves;
  final String descricaoChaves;
  final String motivoSemChaves;

  /// Onde as chaves ficaram ("Entregues na imobiliária", "Ficaram no imóvel"…).
  /// Vazio = não informado (vistorias antigas).
  final String localChaves;

  /// Distância do imóvel quando foi concluída fora do endereço (registro, não trava).
  final double? distanciaConclusao;

  /// Agendamento do painel que originou a vistoria, e as observações dele.
  final String? agendaId;
  final String observacoes;

  /// Vistoria de origem (no servidor) indicada pelo painel para montar a saída
  /// ou a revistoria: JSON de OrigemIndicada (dados/entrada_saida.dart). Nulo = nenhuma.
  final String? origemRemota;

  /// Código da vistoria no painel Renova ("RV-2026-00042"), vindo da agenda. Nulo = sem código.
  final String? codigoRv;

  /// Garantia da locação (fianca, titulo, credaluga, garantidora…), da agenda ou escolhida
  /// no app. Algumas pedem pintura nova em Teto, Paredes, Portas e Janelas. '' = nenhuma.
  final String garantia;

  const Vistoria({
    required this.id,
    required this.endereco,
    required this.tipo,
    required this.agendadaPara,
    this.solicitante = '',
    this.vistoriador = '',
    this.latitude,
    this.longitude,
    this.raioMetros = 300,
    this.excecaoLocal = false,
    this.inicio,
    this.fim,
    this.status = StatusVistoria.agendada,
    this.tipoImovel = '',
    this.metragem,
    this.faxinado,
    this.comChaves,
    this.quantidadeChaves = 0,
    this.descricaoChaves = '',
    this.motivoSemChaves = '',
    this.localChaves = '',
    this.distanciaConclusao,
    this.agendaId,
    this.observacoes = '',
    this.origemRemota,
    this.codigoRv,
    this.garantia = '',
  });

  bool get chavesInformadas => comChaves != null;

  /// Itens "de sistema" para as fotos das chaves (mesmo cofre das fotos).
  String get itemChaves => 'chaves:$id';

  bool get temLocal => latitude != null && longitude != null;
}

/// Opções rápidas de "Onde estão as chaves" (dá para escrever outra).
/// As mesmas na entrada e na saída, com chaves ou sem (12/11/2026).
const locaisChaves = [
  'Com o locatário',
  'Com o locador',
  'Com a imobiliária',
  'Com a portaria',
];

/// Fotos mínimas das chaves (com chaves) para concluir a vistoria.
const fotosMinimasChaves = 1;

/// Uma falta das chaves: trava a conclusão (obrigatório desde 25/11/2026). [descricao] vai na lista do que
/// falta; [curto] entra no "Falta: a quantidade, a foto e onde estão".
enum FaltaChaves {
  informar('Chaves: falta dizer se tem chaves (com ou sem)', 'dizer se tem chaves'),
  quantidade('Chaves: falta a quantidade', 'a quantidade'),
  foto('Chaves: falta a foto', 'a foto'),
  local('Chaves: falta dizer onde estão', 'onde estão'),
  motivo('Chaves: sem chaves, falta o motivo', 'o motivo');

  final String descricao;
  final String curto;
  const FaltaChaves(this.descricao, this.curto);
}

/// Puro: o que falta nas chaves (vazio = pronto); com falta a vistoria NÃO conclui (25/11/2026). Com chaves:
/// quantidade (> 0), ao menos 1 foto e onde estão. Sem chaves: o motivo.
/// Nulo = ainda não respondeu se tem chaves.
List<FaltaChaves> faltasDasChaves({
  required bool? comChaves,
  int quantidade = 0,
  int fotos = 0,
  String local = '',
  String motivo = '',
}) {
  if (comChaves == null) return const [FaltaChaves.informar];
  if (!comChaves) return [if (motivo.trim().isEmpty) FaltaChaves.motivo];
  return [
    if (quantidade <= 0) FaltaChaves.quantidade,
    if (fotos < fotosMinimasChaves) FaltaChaves.foto,
    if (local.trim().isEmpty) FaltaChaves.local,
  ];
}

const _numerosChaves = {
  'um': 1, 'uma': 1, 'dois': 2, 'duas': 2, 'tres': 3, 'três': 3, 'quatro': 4, 'cinco': 5, 'seis': 6,
  'sete': 7, 'oito': 8, 'nove': 9, 'dez': 10, 'onze': 11, 'doze': 12, 'treze': 13, 'catorze': 14,
  'quatorze': 14, 'quinze': 15, 'dezesseis': 16, 'dezessete': 17, 'dezoito': 18, 'dezenove': 19, 'vinte': 20,
};
// o número antes destes não é chave ("um controle do portão", "um chaveiro com três chaves")
final _naoChave = RegExp(r'^(controles?|cart(ao|ão|oes|ões)|tags?|chaveiros?|molhos?|argolas?|cadeados?|'
    r'crach[aá]s?|senhas?|pares?|portas?|port(ao|ão|oes|ões)|fechaduras?)$');

/// Puro: quantas chaves a descrição diz ("cinco simples" 5, "uma simples e
/// uma gorja" 2, "duas chaves e um controle" 2); nulo quando não há número.
/// A mesma regra do laudo (tools/laudo_pdf.py contar_chaves).
int? contarChavesNaDescricao(String descricao) {
  final ws = RegExp(r'[0-9]+|[A-Za-zÀ-ÿ-]+').allMatches(descricao).map((m) => m.group(0)!.toLowerCase()).toList();
  var total = 0;
  var achou = false;
  for (var i = 0; i < ws.length; i++) {
    final v = int.tryParse(ws[i]) ?? _numerosChaves[ws[i]];
    if (v == null || v > 99) continue;
    final prox = i + 1 < ws.length ? ws[i + 1] : '';
    if (_naoChave.hasMatch(prox)) continue;
    total += v;
    achou = true;
  }
  return achou ? total : null;
}

/// Puro: a descrição conta mais chaves do que a quantidade marcada (o
/// vistoriador escreveu "cinco simples" e deixou 1)? Devolve o número da
/// descrição para corrigir com um toque; nulo quando está coerente.
int? quantidadeChavesSugerida(int quantidade, String descricao) {
  final n = contarChavesNaDescricao(descricao);
  return (n != null && n > quantidade) ? n : null;
}

/// O mesmo que [faltasDasChaves], com o que está salvo na vistoria e as
/// [fotos] do item das chaves ([Vistoria.itemChaves]).
List<FaltaChaves> faltasChaves(Vistoria v, int fotos) => faltasDasChaves(
      comChaves: v.comChaves,
      quantidade: v.quantidadeChaves,
      fotos: fotos,
      local: v.localChaves,
      motivo: v.motivoSemChaves,
    );

/// Puro: "Falta: a quantidade, a foto e onde estão." (vazio = nada falta).
String resumoFaltaChaves(List<FaltaChaves> faltas) {
  if (faltas.isEmpty) return '';
  final partes = [for (final f in faltas) f.curto];
  final texto = partes.length == 1
      ? partes.single
      : '${partes.sublist(0, partes.length - 1).join(', ')} e ${partes.last}';
  return 'Falta: $texto.';
}

class Ambiente {
  final String id;
  final String vistoriaId;
  final String nome;
  final String complemento;
  final String observacao;
  final int ordem;

  /// Saída: faxina necessária no ambiente (nulo = não informado) e o texto dela.
  final bool? faxina;
  final String faxinaTexto;

  /// Saída com a estrutura da entrada travada: ambiente criado só para descrever uma alteração (sem reparo).
  final bool extra;

  const Ambiente({
    required this.id,
    required this.vistoriaId,
    required this.nome,
    this.complemento = '',
    this.observacao = '',
    required this.ordem,
    this.faxina,
    this.faxinaTexto = '',
    this.extra = false,
  });

  String get titulo => complemento.isEmpty ? nome : '$nome – $complemento';
}

class Item {
  final String id;
  final String ambienteId;
  final String nome;
  final int quantidade;
  final String material;
  final String pintura;
  final String cor;
  final String estado;
  final String descricao;
  final int ordem;

  /// Subitem (pia e gabinete, box…): fica separado do texto de Paredes.
  final bool subitem;

  /// Pede as 4 fotos dos cantos (fotos em X), conforme o modelo do painel.
  final bool cantos;

  /// Item principal a que o subitem pertence (Paredes → Planejados; Piso → Vaso).
  final String? paiId;

  /// Respostas da ficha do item (JSON): material, pintura, cor, tinta, defeitos…
  final String ficha;

  /// Saída: o item da entrada e o texto dele (para comparar).
  final String? entradaItemId;
  final String entradaTexto;

  /// Saída: '' (não verificado), 'igual' (sem alteração), 'alterado' ou 'novo'.
  /// Revistoria: 'aprovado' ou 'reprovado' (o reparo pedido na saída foi feito?).
  final String situacao;

  /// Saída: dano, desgaste, alteracao, manutencao ou faxina (ver [Classificacao]).
  final String classificacao;

  /// Saída: reparo pedido ("Fazer pintura"…).
  final String reparo;

  const Item({
    required this.id,
    required this.ambienteId,
    required this.nome,
    this.quantidade = 1,
    this.material = '',
    this.pintura = '',
    this.cor = '',
    this.estado = '',
    this.descricao = '',
    required this.ordem,
    this.subitem = false,
    this.cantos = false,
    this.paiId,
    this.ficha = '',
    this.entradaItemId,
    this.entradaTexto = '',
    this.situacao = '',
    this.classificacao = '',
    this.reparo = '',
  });

  bool get temTexto => descricao.trim().isNotEmpty;

  bool get alterado => situacao == 'alterado' || situacao == 'novo';

  /// Saída: item já verificado (sem alteração, ou alteração descrita).
  bool get verificado =>
      situacao == 'igual' || situacao == 'aprovado' || ((alterado || reprovado) && temTexto);

  bool get reprovado => situacao == 'reprovado';

  Item copyWith({
    String? nome,
    int? quantidade,
    String? material,
    String? pintura,
    String? cor,
    String? estado,
    String? descricao,
    String? ficha,
    String? situacao,
    String? classificacao,
    String? reparo,
  }) =>
      Item(
        id: id,
        ambienteId: ambienteId,
        nome: nome ?? this.nome,
        quantidade: quantidade ?? this.quantidade,
        material: material ?? this.material,
        pintura: pintura ?? this.pintura,
        cor: cor ?? this.cor,
        estado: estado ?? this.estado,
        descricao: descricao ?? this.descricao,
        ordem: ordem,
        subitem: subitem,
        cantos: cantos,
        paiId: paiId,
        ficha: ficha ?? this.ficha,
        entradaItemId: entradaItemId,
        entradaTexto: entradaTexto,
        situacao: situacao ?? this.situacao,
        classificacao: classificacao ?? this.classificacao,
        reparo: reparo ?? this.reparo,
      );
}

/// Classificação de cada alteração na saída (base do parecer comparativo).
enum Classificacao {
  dano('Dano · cobrar', 'Lei 8.245/91, art. 23, III'),
  desgaste('Desgaste natural · não cobrável do locatário', 'Lei 8.245/91, art. 23, III'),
  alteracao('Alteração do locatário · verificar', 'Lei 8.245/91, art. 23, VI; art. 36'),
  // Só estrutura, infiltração, umidade e problemas da construção (avaliado pelo vistoriador).
  manutencao('A cargo do locador · estrutura', 'Lei 8.245/91, art. 22, I e IV'),
  faxina('Faxina', 'Lei 8.245/91, art. 23, III');

  final String rotulo;
  final String artigo;
  const Classificacao(this.rotulo, this.artigo);

  static Classificacao? de(String? nome) => Classificacao.values.asNameMap()[nome];
}

enum TipoMedidor { energia, agua, gas }

String rotuloMedidor(TipoMedidor t) => switch (t) {
      TipoMedidor.energia => 'Energia',
      TipoMedidor.agua => 'Água',
      TipoMedidor.gas => 'Gás',
    };

class Medidor {
  final String vistoriaId;
  final TipoMedidor tipo;

  /// Ligado/Desligado em botão (sem digitar). Nulo = ainda não informado.
  final bool? ligado;
  final String numero;
  final String leitura;

  /// O imóvel não tem este medidor (comum no gás): dispensa as fotos.
  final bool naoPossui;

  /// Sem acesso ao medidor (caixa trancada, visor ilegível…): dispensa o nº e
  /// a leitura, mas pede o motivo ([motivoSemAcesso]). As fotos continuam
  /// pedidas (a caixa trancada, o visor apagado).
  final bool semAcesso;
  final String motivoSemAcesso;

  const Medidor({
    required this.vistoriaId,
    required this.tipo,
    this.ligado,
    this.numero = '',
    this.leitura = '',
    this.naoPossui = false,
    this.semAcesso = false,
    this.motivoSemAcesso = '',
  });

  /// Chave usada para ligar as fotos do medidor (mesmo cofre das fotos dos itens).
  String get itemId => 'medidor:$vistoriaId:${tipo.name}';
}

/// Fotos mínimas de cada medidor para a vistoria poder ser enviada.
const fotosMinimasMedidor = 2;

/// Puro: erro do nº do medidor (nulo = ok). Precisa ter algum algarismo
/// ("Y17S023422"): "-", "x" ou "não tem" não valem.
String? erroNumeroMedidor(String numero) {
  final n = numero.trim();
  if (n.isEmpty) return 'Obrigatório';
  if (!RegExp(r'\d').hasMatch(n)) return 'Digite o nº que está no medidor';
  return null;
}

/// Puro: erro da leitura (nulo = ok). Precisa ter os números do visor.
String? erroLeituraMedidor(String leitura) {
  final l = leitura.trim();
  if (l.isEmpty) return 'Obrigatória';
  if (!RegExp(r'\d').hasMatch(l)) return 'Digite os números do visor';
  return null;
}

/// Uma falta dos medidores que trava a conclusão; [tipo] leva direto ao
/// medidor (nulo = nenhum medidor informado).
class FaltaMedidor {
  final TipoMedidor? tipo;
  final String descricao;

  const FaltaMedidor(this.tipo, this.descricao);
}

/// Fotos que o "Não possui" pede: a prova de que o medidor não existe (Tiago, 30/11/2026).
const fotosMinimasNaoPossui = 1;

/// Puro: o que falta num medidor (vazio = pronto). "Não possui" dispensa o nº
/// e a leitura, mas pede 1 foto do local comprovando que não há medidor;
/// "Sem acesso" dispensa o nº e a leitura, mas pede o motivo.
List<FaltaMedidor> faltasDoMedidor(Medidor m, int fotos) {
  final nome = 'Medidor de ${rotuloMedidor(m.tipo).toLowerCase()}';
  if (m.naoPossui) {
    return [
      if (fotos < fotosMinimasNaoPossui)
        FaltaMedidor(m.tipo, '$nome: marcado "Não possui", falta 1 foto do local comprovando que não há medidor'),
    ];
  }
  final dados = [
    if (erroNumeroMedidor(m.numero) != null) 'o nº do medidor',
    if (erroLeituraMedidor(m.leitura) != null) 'a leitura',
  ];
  return [
    if (fotos < fotosMinimasMedidor)
      FaltaMedidor(m.tipo, '$nome: $fotos de $fotosMinimasMedidor fotos (ou marque "Não possui")'),
    if (m.semAcesso && m.motivoSemAcesso.trim().isEmpty)
      FaltaMedidor(m.tipo, '$nome: sem acesso, falta escrever o motivo'),
    if (!m.semAcesso && dados.isNotEmpty)
      FaltaMedidor(m.tipo, '$nome: falta ${dados.join(' e ')} (ou marque "Sem acesso")'),
  ];
}

/// O que falta nos medidores para enviar a vistoria (vazio = pode enviar),
/// medidor a medidor: 2 fotos, o nº e a leitura (ou o motivo do "Sem acesso").
/// "Não possui" dispensa tudo. Sem nenhum medidor cadastrado, falta tudo.
/// [fotos] = quantas fotos cada medidor tem, pela chave [Medidor.itemId].
List<FaltaMedidor> faltasDosMedidores(List<Medidor> medidores, int Function(String itemId) fotos) {
  if (medidores.isEmpty) return const [FaltaMedidor(null, 'Medidores de energia, água e gás: nenhum informado')];
  return [for (final m in medidores) ...faltasDoMedidor(m, fotos(m.itemId))];
}

/// Medidor obrigatório no INÍCIO (Tiago, 17/12/2026; por vistoriador): cada medidor precisa de ao menos 1 foto: a do
/// medidor ou, quando não há medidor/leitura ("Não possui", "Sem acesso"), a que comprova isso. Puro.
List<FaltaMedidor> faltasInicioMedidores(List<Medidor> medidores, int Function(String itemId) fotos) {
  const todos = TipoMedidor.values;
  return [
    for (final t in todos)
      if (() {
        final m = medidores.where((x) => x.tipo == t).firstOrNull;
        final id = m?.itemId;
        return id == null ? true : fotos(id) < 1;
      }())
        FaltaMedidor(t, 'Medidor de ${rotuloMedidor(t).toLowerCase()}: falta a foto do medidor (ou a foto que comprova que não há leitura)'),
  ];
}

/// O mesmo que [faltasDosMedidores], só o texto.
List<String> faltasMedidores(List<Medidor> medidores, int Function(String itemId) fotos) =>
    [for (final f in faltasDosMedidores(medidores, fotos)) f.descricao];

/// Puro: resumo curto do que falta num medidor, para selos e lembretes
/// ("1/2 fotos", "falta nº e leitura", "falta o motivo"); nulo = pronto.
String? resumoFaltaMedidor(Medidor m, int fotos) {
  if (m.naoPossui) return fotos < fotosMinimasNaoPossui ? 'falta a foto do local' : null;
  if (fotos < fotosMinimasMedidor) return '$fotos/$fotosMinimasMedidor fotos';
  if (m.semAcesso) return m.motivoSemAcesso.trim().isEmpty ? 'falta o motivo' : null;
  final semNumero = erroNumeroMedidor(m.numero) != null;
  final semLeitura = erroLeituraMedidor(m.leitura) != null;
  if (semNumero && semLeitura) return 'falta nº e leitura';
  if (semNumero) return 'falta o nº';
  if (semLeitura) return 'falta a leitura';
  return null;
}
