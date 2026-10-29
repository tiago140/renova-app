/// Vistoria em equipe (até 3 vistoriadores na mesma vistoria): regras puras da
/// divisão por ambientes e da preparação da parte de cada membro.
/// Ver painel/EQUIPE_VISTORIA.md.
library;

/// Tempo sem sinal depois do qual o ambiente de alguém pode ser pego por outro
/// (o servidor usa o mesmo valor em rv_equipe_pegar).
const abandonoAmbiente = Duration(minutes: 90);

/// Máximo de vistoriadores numa vistoria (líder + 2).
const maxMembrosEquipe = 3;

String _txt(Object? v) => v == null ? '' : '$v'.trim();

DateTime? _data(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toUtc();

/// "Ana Paula Souza" → "AS"; "bruno.lima@x.com" → "BL"; "carla" → "CA".
String iniciaisDe(String nomeOuEmail) {
  var t = nomeOuEmail.trim();
  if (t.contains('@')) t = t.split('@').first.replaceAll(RegExp(r'[._\-+]+'), ' ');
  final partes = t.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) {
    final p = partes.first;
    return (p.length >= 2 ? p.substring(0, 2) : p).toUpperCase();
  }
  return (partes.first[0] + partes.last[0]).toUpperCase();
}

/// Subpasta do membro no Storage: e-mail com tudo que não é letra/número virando "_".
String pastaDoMembro(String email) => email.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');

/// Membro da equipe (como vem do servidor).
class MembroDaEquipe {
  final String email;
  final String nome;

  const MembroDaEquipe(this.email, this.nome);

  String get iniciais => iniciaisDe(nome.isNotEmpty && nome != email ? nome : email);

  /// Primeiro nome (para frases curtas: "Sala · com Bruno").
  String get primeiroNome {
    final n = nome.isNotEmpty && nome != email ? nome : email.split('@').first.split(RegExp(r'[._]')).first;
    final p = n.trim().split(RegExp(r'\s+')).first;
    return p.isEmpty ? n : p[0].toUpperCase() + p.substring(1);
  }

  factory MembroDaEquipe.deJson(Object? j) {
    if (j is Map) return MembroDaEquipe(_txt(j['email']).toLowerCase(), _txt(j['nome']));
    final e = _txt(j).toLowerCase();
    return MembroDaEquipe(e, e);
  }

  Map<String, Object?> toJson() => {'email': email, 'nome': nome};
}

/// Equipe como vem na agenda (agenda-app → `equipe`).
class EquipeAgenda {
  final String vistoriaId;
  final String lider;
  final List<MembroDaEquipe> membros;

  const EquipeAgenda({required this.vistoriaId, required this.lider, required this.membros});

  static EquipeAgenda? deJson(Object? j) {
    if (j is! Map) return null;
    final id = _txt(j['vistoria_id']);
    if (id.isEmpty) return null;
    return EquipeAgenda(
      vistoriaId: id,
      lider: _txt(j['lider']).toLowerCase(),
      membros: [for (final m in (j['membros'] as List? ?? const [])) MembroDaEquipe.deJson(m)],
    );
  }

  Map<String, Object?> toJson() => {
        'vistoria_id': vistoriaId,
        'lider': lider,
        'membros': [for (final m in membros) m.toJson()],
      };
}

enum SituacaoAmbiente { livre, emAndamento, concluido }

SituacaoAmbiente _situacao(Object? v) => switch (_txt(v)) {
      'em_andamento' => SituacaoAmbiente.emAndamento,
      'concluido' => SituacaoAmbiente.concluido,
      _ => SituacaoAmbiente.livre,
    };

/// Quem está com o ambiente (rv_equipe_divisao).
class DivisaoAmbiente {
  final String chave;
  final String? responsavel;
  final SituacaoAmbiente situacao;
  final DateTime? atualizadoEm;

  const DivisaoAmbiente(this.chave, {this.responsavel, this.situacao = SituacaoAmbiente.livre, this.atualizadoEm});

  factory DivisaoAmbiente.deJson(Map j) => DivisaoAmbiente(
        _txt(j['chave']),
        responsavel: _txt(j['responsavel']).isEmpty ? null : _txt(j['responsavel']).toLowerCase(),
        situacao: _situacao(j['situacao']),
        atualizadoEm: _data(j['atualizado_em']),
      );
}

/// Ambiente da estrutura combinada (rv_equipe_vistoria.estrutura).
class AmbienteEstrutura {
  final String chave;
  final String nome;
  final String complemento;
  final String tipo;
  final int ordem;

  const AmbienteEstrutura(this.chave, this.nome, {this.complemento = '', this.tipo = '', this.ordem = 0});

  factory AmbienteEstrutura.deJson(Map j) => AmbienteEstrutura(
        _txt(j['chave']),
        _txt(j['nome']),
        complemento: _txt(j['complemento']),
        tipo: _txt(j['tipo']).isEmpty ? _txt(j['nome']) : _txt(j['tipo']),
        ordem: (j['ordem'] as num?)?.toInt() ?? 0,
      );

  Map<String, Object?> toJson() => {'chave': chave, 'nome': nome, 'complemento': complemento, 'tipo': tipo, 'ordem': ordem};
}

/// Progresso de um ambiente na parte de um membro.
class ProgressoAmbiente {
  final int itens;
  final int prontos;
  final int fotos;

  const ProgressoAmbiente({this.itens = 0, this.prontos = 0, this.fotos = 0});

  factory ProgressoAmbiente.deJson(Object? j) => j is Map
      ? ProgressoAmbiente(
          itens: (j['itens'] as num?)?.toInt() ?? 0,
          prontos: (j['prontos'] as num?)?.toInt() ?? 0,
          fotos: (j['fotos'] as num?)?.toInt() ?? 0,
        )
      : const ProgressoAmbiente();
}

/// Resumo da parte enviada por um membro.
class ParteResumo {
  final String membro;
  final DateTime? atualizadoEm;
  final bool concluida;
  final Map<String, ProgressoAmbiente> ambientes;

  const ParteResumo(this.membro, {this.atualizadoEm, this.concluida = false, this.ambientes = const {}});

  factory ParteResumo.deJson(Map j) => ParteResumo(
        _txt(j['membro']).toLowerCase(),
        atualizadoEm: _data(j['atualizado_em']),
        concluida: j['concluida'] == true,
        ambientes: {
          for (final e in ((j['ambientes'] as Map?) ?? const {}).entries) '${e.key}': ProgressoAmbiente.deJson(e.value),
        },
      );
}

/// Estado da equipe (rv_equipe_estado), guardado também no celular para ver sem internet.
class EstadoEquipe {
  final String vistoriaId;
  final String agendaId;
  final String lider;
  final List<MembroDaEquipe> membros;
  final List<AmbienteEstrutura> estrutura;
  final Map<String, DivisaoAmbiente> divisao;
  final Map<String, ParteResumo> partes;
  final DateTime? juntadaEm;
  final Map<String, Object?>? relatorio;

  /// O JSON original (para guardar no celular).
  final Map<String, Object?> bruto;

  const EstadoEquipe({
    required this.vistoriaId,
    this.agendaId = '',
    required this.lider,
    required this.membros,
    this.estrutura = const [],
    this.divisao = const {},
    this.partes = const {},
    this.juntadaEm,
    this.relatorio,
    this.bruto = const {},
  });

  factory EstadoEquipe.deJson(Map<String, Object?> j) => EstadoEquipe(
        vistoriaId: _txt(j['vistoria_id']),
        agendaId: _txt(j['agenda_id']),
        lider: _txt(j['lider']).toLowerCase(),
        membros: [for (final m in (j['membros'] as List? ?? const [])) MembroDaEquipe.deJson(m)],
        estrutura: [for (final a in (j['estrutura'] as List? ?? const [])) if (a is Map) AmbienteEstrutura.deJson(a)],
        divisao: {
          for (final d in (j['divisao'] as List? ?? const []))
            if (d is Map) _txt(d['chave']): DivisaoAmbiente.deJson(d),
        },
        partes: {
          for (final p in (j['partes'] as List? ?? const []))
            if (p is Map) _txt(p['membro']).toLowerCase(): ParteResumo.deJson(p),
        },
        juntadaEm: _data(j['juntada_em']),
        relatorio: (j['relatorio'] as Map?)?.cast<String, Object?>(),
        bruto: j,
      );

  /// Estado inicial, só com o que veio da agenda (antes de falar com o servidor).
  factory EstadoEquipe.daAgenda(EquipeAgenda e, {String agendaId = ''}) => EstadoEquipe.deJson({
        'vistoria_id': e.vistoriaId,
        'agenda_id': agendaId,
        'lider': e.lider,
        'membros': [for (final m in e.membros) m.toJson()],
      });

  bool ehLider(String email) => email.toLowerCase() == lider;

  /// Posição do membro na equipe (cor/avatar): líder 0, depois na ordem do painel.
  int indiceDe(String email) {
    final i = membros.indexWhere((m) => m.email == email.toLowerCase());
    return i < 0 ? membros.length : i;
  }

  MembroDaEquipe membro(String email) =>
      membros.firstWhere((m) => m.email == email.toLowerCase(), orElse: () => MembroDaEquipe(email, email));

  int get quantidade => membros.length;
}

/// Pedido feito no celular que ainda não chegou ao servidor (sem internet).
class PedidoEquipe {
  final String chave;
  final String acao; // pegar | liberar
  final DateTime em;

  const PedidoEquipe(this.chave, this.acao, this.em);

  factory PedidoEquipe.deJson(Map j) =>
      PedidoEquipe(_txt(j['chave']), _txt(j['acao']), _data(j['em']) ?? DateTime.now().toUtc());

  Map<String, Object?> toJson() => {'chave': chave, 'acao': acao, 'em': em.toUtc().toIso8601String()};
}

/// Junta pedidos: o último pedido de cada ambiente é o que vale.
List<PedidoEquipe> acrescentarPedido(List<PedidoEquipe> pendentes, PedidoEquipe novo) =>
    [for (final p in pendentes) if (p.chave != novo.chave) p, novo];

/// Dono do ambiente visto deste celular: o pedido local mais recente (otimista)
/// manda; senão, o que o servidor disse. Nulo = livre.
String? donoDe(EstadoEquipe e, String chave, {List<PedidoEquipe> pendentes = const [], String? eu}) {
  for (final p in pendentes.reversed) {
    if (p.chave != chave) continue;
    if (p.acao == 'pegar' && eu != null) return eu.toLowerCase();
    if (p.acao == 'liberar') return null;
  }
  final d = e.divisao[chave];
  if (d == null || d.situacao == SituacaoAmbiente.livre) return null;
  return d.responsavel;
}

/// O que acontece ao tocar "Pegar" neste ambiente.
enum PodePegar { livre, jaEMeu, abandonado, comOutro, forcarComoLider }

PodePegar podePegar(EstadoEquipe e, String chave, String eu, {List<PedidoEquipe> pendentes = const [], DateTime? agora}) {
  final me = eu.toLowerCase();
  final dono = donoDe(e, chave, pendentes: pendentes, eu: me);
  if (dono == null) return PodePegar.livre;
  if (dono == me) return PodePegar.jaEMeu;
  final d = e.divisao[chave];
  final quando = agora ?? DateTime.now().toUtc();
  final ultimoSinal = [d?.atualizadoEm, e.partes[dono]?.atualizadoEm].whereType<DateTime>().fold<DateTime?>(
      null, (a, b) => a == null || b.isAfter(a) ? b : a);
  if (d?.situacao == SituacaoAmbiente.emAndamento &&
      (ultimoSinal == null || quando.difference(ultimoSinal) > abandonoAmbiente)) {
    return PodePegar.abandonado;
  }
  return e.ehLider(me) ? PodePegar.forcarComoLider : PodePegar.comOutro;
}

/// Pode mexer no ambiente: só quem está com ele. Ninguém é travado de vez — o
/// livre se pega com um toque.
bool podeEditarAmbiente(EstadoEquipe e, String chave, String eu, {List<PedidoEquipe> pendentes = const []}) =>
    donoDe(e, chave, pendentes: pendentes, eu: eu) == eu.toLowerCase();

/// Progresso de cada membro: ambientes com ele, itens prontos/total e se concluiu a parte.
class ProgressoMembro {
  final MembroDaEquipe membro;
  final int ambientes;
  final int prontos;
  final int itens;
  final bool concluiu;

  const ProgressoMembro(this.membro, {this.ambientes = 0, this.prontos = 0, this.itens = 0, this.concluiu = false});

  double get fracao => itens == 0 ? 0 : prontos / itens;
}

/// Puro: progresso por membro a partir da divisão e das partes enviadas.
/// [local] = progresso deste celular (vale mais que o do servidor para mim).
List<ProgressoMembro> progressoDosMembros(
  EstadoEquipe e, {
  String? eu,
  List<PedidoEquipe> pendentes = const [],
  Map<String, ProgressoAmbiente> local = const {},
  Iterable<String>? chaves,
}) {
  final todas = chaves ?? {...e.estrutura.map((a) => a.chave), ...e.divisao.keys};
  return [
    for (final m in e.membros)
      () {
        var amb = 0, prontos = 0, itens = 0;
        for (final c in todas) {
          if (donoDe(e, c, pendentes: pendentes, eu: eu) != m.email) continue;
          amb++;
          final p = (eu != null && m.email == eu.toLowerCase() && local.containsKey(c))
              ? local[c]!
              : (e.partes[m.email]?.ambientes[c] ?? const ProgressoAmbiente());
          prontos += p.prontos;
          itens += p.itens;
        }
        return ProgressoMembro(m, ambientes: amb, prontos: prontos, itens: itens, concluiu: e.partes[m.email]?.concluida ?? false);
      }(),
  ];
}

/// Ambientes da estrutura combinada que este celular ainda não tem.
List<AmbienteEstrutura> ambientesFaltando(EstadoEquipe e, Iterable<String> locais) {
  final tem = locais.toSet();
  return [for (final a in e.estrutura) if (!tem.contains(a.chave)) a];
}

/// O que este celular manda para a estrutura combinada (ambientes locais).
List<Map<String, Object?>> estruturaParaPublicar(List<Map<String, Object?>> ambientes) => [
      for (final a in ambientes)
        {
          'chave': a['id'],
          'nome': a['nome'],
          'complemento': a['complemento'] ?? '',
          'tipo': a['tipo'] ?? a['nome'],
          'ordem': a['ordem'],
        },
    ];

bool _temConteudo(Map<String, Object?> item) =>
    _txt(item['descricao']).isNotEmpty || _txt(item['situacao']).isNotEmpty;

/// Puro: prepara a PARTE deste membro a partir do snapshot completo do celular
/// (exportarVistoria):
/// - itens e fotos levam `autor_email` (ranking por vistoriador);
/// - entram os ambientes do membro, os que ele mexeu (conteúdo — o servidor
///   decide e registra conflito; nada se perde) e, para o líder, todos (esqueleto);
/// - `parte` diz de quem é, quais ambientes são dele e se ele concluiu.
Map<String, Object?> prepararParte(
  Map<String, Object?> snapshot, {
  required EstadoEquipe estado,
  required String eu,
  List<PedidoEquipe> pendentes = const [],
  bool concluida = false,
}) {
  final me = eu.toLowerCase();
  final lider = estado.ehLider(me);
  List<Map<String, Object?>> lista(String k) =>
      [for (final l in (snapshot[k] as List? ?? const [])) Map<String, Object?>.of((l as Map).cast<String, Object?>())];
  final ambientes = lista('ambientes');
  final itens = lista('itens');
  final fotos = lista('fotos');

  final fotosPorItem = <String, int>{};
  for (final f in fotos) {
    final k = _txt(f['item_id']);
    fotosPorItem[k] = (fotosPorItem[k] ?? 0) + 1;
  }
  final conteudo = <String>{
    for (final i in itens)
      if (_temConteudo(i) || (fotosPorItem[_txt(i['id'])] ?? 0) > 0) _txt(i['ambiente_id']),
  };
  final meus = <String>{
    for (final a in ambientes)
      if (donoDe(estado, _txt(a['id']), pendentes: pendentes, eu: me) == me) _txt(a['id']),
  };
  final incluidos = <String>{
    for (final a in ambientes)
      if (lider || meus.contains(_txt(a['id'])) || conteudo.contains(_txt(a['id']))) _txt(a['id']),
  };
  final itensParte = [
    for (final i in itens)
      if (incluidos.contains(_txt(i['ambiente_id']))) i..['autor_email'] = me,
  ];
  final idsItens = {for (final i in itens) _txt(i['id'])};
  final idsParte = {for (final i in itensParte) _txt(i['id'])};
  final fotosParte = [
    for (final f in fotos)
      // Foto de item de ambiente que ficou de fora não vai; foto fora de item (medidor, chaves) vai sempre.
      if (idsParte.contains(_txt(f['item_id'])) || !idsItens.contains(_txt(f['item_id']))) f..['autor_email'] = me,
  ];
  return {
    ...snapshot,
    'ambientes': [for (final a in ambientes) if (incluidos.contains(_txt(a['id']))) a],
    'itens': itensParte,
    'fotos': fotosParte,
    'parte': {
      'membro': me,
      'lider': lider,
      'meus': meus.toList()..sort(),
      'concluida': concluida,
    },
  };
}

/// Ambientes em que este celular tem conteúdo mas o dono é outro (vai aparecer
/// como conflito no painel): para avisar, nunca para travar.
List<String> conflitosLocais(
  EstadoEquipe e,
  String eu,
  Map<String, ProgressoAmbiente> local, {
  List<PedidoEquipe> pendentes = const [],
}) =>
    [
      for (final c in local.entries)
        if ((c.value.prontos > 0 || c.value.fotos > 0) &&
            donoDe(e, c.key, pendentes: pendentes, eu: eu) != null &&
            donoDe(e, c.key, pendentes: pendentes, eu: eu) != eu.toLowerCase())
          c.key,
    ];
