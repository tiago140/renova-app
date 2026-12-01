import 'package:flutter/foundation.dart';

import '../dominio/modelos.dart';
import '../dominio/revisao.dart';
import 'agenda_remota.dart';
import 'banco.dart';

/// O sistema tem sobreposição ao app: quando a equipe muda o agendamento no painel
/// (endereço, data/hora, tipo, imobiliária, observações, vistoriador), o celular segue o
/// sistema na próxima atualização da agenda.
///
/// - Vistoria ainda não começada (agendada, sem início): os campos locais são trocados
///   pelos do sistema, sem perguntar.
/// - Vistoria já começada: nada é trocado (para não bagunçar fotos e textos); o app mostra
///   um aviso com o que mudou, para o vistoriador conferir com o escritório.
/// - Agendamento que saiu da agenda do vistoriador (passado para outro ou cancelado pela Renova/vistoriador):
///   some do celular na sincronização quando não tem foto (gerência do escritório, Tiago 30/11/2026); se já tem
///   foto, só o aviso, para nunca perder trabalho de campo.

/// Um aviso de mudança para mostrar no app.
class MudancaAgenda {
  final String agendaId;
  final String? vistoriaId;

  /// Campos que mudaram ("endereço", "data e hora"…). Vazio quando saiu da agenda.
  final List<String> campos;

  /// true = o celular já está com os dados novos (vistoria não começada).
  final bool aplicada;

  /// true = o agendamento não está mais na agenda deste vistoriador.
  final bool saiuDaAgenda;

  const MudancaAgenda({
    required this.agendaId,
    this.vistoriaId,
    this.campos = const [],
    this.aplicada = false,
    this.saiuDaAgenda = false,
  });

  /// Texto curto para o selo/aviso.
  String get texto {
    if (saiuDaAgenda) {
      return 'Esta vistoria saiu da sua agenda (passada para outro vistoriador ou cancelada). Fale com o escritório antes de continuar.';
    }
    final lista = juntarCampos(campos);
    return aplicada
        ? 'Atualizada pelo escritório: $lista.'
        : 'O escritório mudou $lista depois que a vistoria começou. Confira antes de enviar.';
  }
}

/// "endereço", "endereço e data e hora", "endereço, tipo e imobiliária".
String juntarCampos(List<String> c) {
  if (c.isEmpty) return '';
  if (c.length == 1) return c.first;
  return '${c.sublist(0, c.length - 1).join(', ')} e ${c.last}';
}

String _norm(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

bool _mesmoMinuto(DateTime a, DateTime b) {
  final x = a.toLocal(), y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day && x.hour == y.hour && x.minute == y.minute;
}

/// Puro (testado): o que o sistema mudou em relação à vistoria do celular.
List<String> camposMudados(Vistoria v, AgendaItem a) {
  final campos = <String>[];
  if (_norm(v.endereco) != _norm(a.enderecoCompleto)) campos.add('endereço');
  if (!_mesmoMinuto(v.agendadaPara, a.dataHora)) campos.add('data e hora');
  if (v.tipo != tipoDoPainel(a.tipo.codigo)) campos.add('tipo');
  if (a.imobiliaria.isNotEmpty && _norm(v.solicitante) != _norm(a.imobiliaria)) campos.add('imobiliária');
  if (_norm(v.observacoes) != _norm(a.obs)) campos.add('observações');
  return campos;
}

/// Puro (testado): a vistoria ainda pode seguir o sistema sem perguntar?
bool podeSeguirSistema(Vistoria v) => v.inicio == null && v.status == StatusVistoria.agendada;

/// Puro (testado): decide o que fazer com cada vistoria ligada à agenda.
/// [deServidor] = a lista veio agora do servidor (não do cache): só então dá para
/// dizer que um agendamento saiu da agenda. [hoje] = início do dia de hoje.
List<MudancaAgenda> planejarSobreposicao(
  List<Vistoria> locais,
  List<AgendaItem> itens, {
  required bool deServidor,
  required DateTime hoje,
}) {
  final porId = {for (final a in itens) a.id: a};
  final ontem = DateTime(hoje.year, hoje.month, hoje.day).subtract(const Duration(days: 1));
  final r = <MudancaAgenda>[];
  for (final v in locais) {
    final agendaId = v.agendaId;
    if (agendaId == null || concluidaNoApp(v)) continue;
    final a = porId[agendaId];
    if (a == null) {
      // A agenda do app cobre de ontem até +14 dias: fora disso não dá para saber.
      if (deServidor && !v.agendadaPara.isBefore(ontem)) {
        r.add(MudancaAgenda(agendaId: agendaId, vistoriaId: v.id, saiuDaAgenda: true));
      }
      continue;
    }
    final campos = camposMudados(v, a);
    if (campos.isEmpty) continue;
    r.add(MudancaAgenda(agendaId: agendaId, vistoriaId: v.id, campos: campos, aplicada: podeSeguirSistema(v)));
  }
  return r;
}

/// Aplica no banco local as mudanças das vistorias não começadas e devolve todos os
/// avisos (por agendamento).
Future<Map<String, MudancaAgenda>> aplicarSobreposicao(Banco banco, ResultadoAgenda agenda, {DateTime? agora}) async {
  final locais = await banco.vistorias();
  final plano = planejarSobreposicao(locais, agenda.itens, deServidor: !agenda.doCache, hoje: agora ?? DateTime.now());
  final porId = {for (final a in agenda.itens) a.id: a};
  final avisos = <String, MudancaAgenda>{};
  for (final m in plano) {
    var aviso = m;
    final a = porId[m.agendaId];
    // Cancelou/removeu no painel (ou passou para outro vistoriador): a vistoria some do celular na sincronização.
    // Só quando não tem foto; com foto, cai no aviso abaixo para o vistoriador falar com o escritório antes.
    if (m.saiuDaAgenda && m.vistoriaId != null) {
      try {
        await banco.excluirVistoriaVazia(m.vistoriaId!);
        continue;
      } on StateError {
        // tem foto: mantém o aviso, não apaga
      }
    }
    if (m.aplicada && a != null && m.vistoriaId != null) {
      final n = await banco.atualizarDaAgenda(
        m.vistoriaId!,
        endereco: a.enderecoCompleto,
        tipo: tipoDoPainel(a.tipo.codigo),
        agendadaPara: a.dataHora,
        solicitante: a.imobiliaria,
        observacoes: a.obs,
        metragem: a.m2,
        latitude: a.lat,
        longitude: a.lng,
      );
      // Começou entre a leitura e a gravação: vira só aviso.
      if (n == 0) aviso = MudancaAgenda(agendaId: m.agendaId, vistoriaId: m.vistoriaId, campos: m.campos);
    }
    avisos[m.agendaId] = aviso;
  }
  return avisos;
}

/// Últimos avisos por agendamento (a tela "No celular" e a Agenda mostram o mesmo).
final avisosSobreposicao = ValueNotifier<Map<String, MudancaAgenda>>(const {});

/// Baixa a agenda (ou usa a cópia salva), aplica a sobreposição e publica os avisos.
/// Falso se não deu para ler nada.
Future<bool> atualizarSobreposicao(Banco banco, {ResultadoAgenda? agenda}) async {
  try {
    final r = agenda ?? await AgendaRemota.buscar();
    avisosSobreposicao.value = await aplicarSobreposicao(banco, r);
    return true;
  } catch (e) {
    debugPrint('Sobreposição da agenda: $e');
    return false;
  }
}
