import 'dart:math';

import 'catalogo.dart';
import 'modelos.dart';

// Regras puras (testáveis) da organização: próximo pendente, grupos do início
// do dia, busca do histórico do imóvel e senha nova da equipe.

/// Item que ainda falta, na ordem dos ambientes e dos itens.
/// Entrada: sem texto ou sem foto. Saída: não verificado ou alteração sem foto.
List<(Ambiente, Item)> itensPendentes(
  List<Ambiente> ambientes,
  Map<String, List<Item>> itensPorAmbiente,
  Map<String, List<String?>> marcacoesPorItem, {
  required bool saida,
}) {
  bool falta(Item i) {
    final semFoto = (marcacoesPorItem[i.id] ?? const []).isEmpty;
    return saida ? (!i.verificado || (i.alterado && semFoto)) : (!i.temTexto || semFoto);
  }

  return [
    for (final a in ambientes)
      for (final i in itensPorAmbiente[a.id] ?? const <Item>[])
        if (falta(i)) (a, i),
  ];
}

enum GrupoAgenda { andamento, hoje, amanha, proximos, concluidas }

String rotuloGrupo(GrupoAgenda g) => switch (g) {
      GrupoAgenda.andamento => 'Em andamento',
      GrupoAgenda.hoje => 'Hoje',
      GrupoAgenda.amanha => 'Amanhã',
      GrupoAgenda.proximos => 'Próximos',
      GrupoAgenda.concluidas => 'Concluídas',
    };

/// Em que grupo do início do dia a vistoria fica. Agendada para um dia que já
/// passou e ainda não feita continua em "Hoje" (é para fazer).
GrupoAgenda grupoDaVistoria(Vistoria v, DateTime agora) {
  if (v.status == StatusVistoria.emAndamento) return GrupoAgenda.andamento;
  if (v.status == StatusVistoria.finalizadaAguardandoEnvio || v.status == StatusVistoria.enviada) {
    return GrupoAgenda.concluidas;
  }
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final dia = DateTime(v.agendadaPara.year, v.agendadaPara.month, v.agendadaPara.day);
  final dias = dia.difference(hoje).inHours ~/ 24;
  if (dias <= 0) return GrupoAgenda.hoje;
  if (dias == 1) return GrupoAgenda.amanha;
  return GrupoAgenda.proximos;
}

/// Vistorias separadas por grupo (na ordem do enum). Concluídas: mais recentes primeiro.
Map<GrupoAgenda, List<Vistoria>> agruparAgenda(Iterable<Vistoria> vistorias, DateTime agora, {String busca = ''}) {
  final b = semAcento(busca.trim());
  final grupos = {for (final g in GrupoAgenda.values) g: <Vistoria>[]};
  for (final v in vistorias) {
    if (b.isNotEmpty && !semAcento(v.endereco).contains(b)) continue;
    grupos[grupoDaVistoria(v, agora)]!.add(v);
  }
  for (final e in grupos.entries) {
    e.value.sort((a, c) => a.agendadaPara.compareTo(c.agendadaPara));
    if (e.key == GrupoAgenda.concluidas) e.value.setAll(0, e.value.reversed.toList());
  }
  return grupos;
}

/// Texto para achar o mesmo imóvel no servidor: o começo do endereço (antes do
/// "·" do complemento), sem acento, até ~20 letras. "Rua das Acácias, 214 · Ap 32" → "rua das acacias, 214".
String buscaDoImovel(String endereco) {
  final base = semAcento(endereco.split(RegExp(r'[·–]')).first).trim().replaceAll(RegExp(r'\s+'), ' ');
  return base.length <= 20 ? base : base.substring(0, 20).trim();
}

/// Senha nova para a equipe: "rv" + 6 letras/números fáceis de ditar (sem 0/O, 1/l/I).
String gerarSenha([Random? aleatorio]) {
  const letras = 'abcdefghjkmnpqrstuvwxyz23456789';
  final r = aleatorio ?? Random.secure();
  return 'rv${List.generate(6, (_) => letras[r.nextInt(letras.length)]).join()}';
}

/// Gestor do escritório (e-mail da Renova): vê "Acessos da equipe" no perfil.
/// O servidor confere de novo (app_eh_gestor) antes de listar ou trocar senha.
bool ehGestor(String? email) => (email ?? '').trim().toLowerCase().endsWith('@renovavistoria.com.br');
