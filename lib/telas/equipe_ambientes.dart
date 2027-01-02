import 'package:flutter/material.dart';

import '../dominio/divisao.dart';
import '../tema.dart';
import 'ui.dart';

/// Peças de tela da vistoria em equipe (ver painel/EQUIPE_VISTORIA.md): cor e
/// iniciais de cada vistoriador, faixa "Vistoria em equipe", dono do ambiente
/// com Pegar/Liberar, selo da equipe na agenda.

/// Cor de cada membro (líder primeiro): azul, laranja, verde-água.
const coresMembros = [Color(0xFF255EC9), Color(0xFFF26B1D), Color(0xFF0E8C9B), Color(0xFF7B4FD6)];

Color corDoMembro(int indice) {
  final c = coresMembros[indice.clamp(0, coresMembros.length - 1)];
  return CoresRenova.escuroAtivo ? Color.lerp(c, Colors.white, 0.25)! : c;
}

/// Bolinha com as iniciais do vistoriador, na cor dele.
class AvatarMembro extends StatelessWidget {
  final MembroDaEquipe membro;
  final int indice;
  final double tamanho;
  final bool contorno;

  const AvatarMembro(this.membro, this.indice, {super.key, this.tamanho = 28, this.contorno = false});

  @override
  Widget build(BuildContext context) {
    final cor = corDoMembro(indice);
    return Tooltip(
      message: membro.nome,
      child: Container(
        width: tamanho,
        height: tamanho,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cor,
          shape: BoxShape.circle,
          border: contorno ? Border.all(color: CoresRenova.painel, width: 2) : null,
        ),
        child: Text(
          membro.iniciais,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: tamanho * 0.38, letterSpacing: 0.2),
        ),
      ),
    );
  }
}

/// Avatares sobrepostos (agenda e faixa).
class PilhaAvatares extends StatelessWidget {
  final List<MembroDaEquipe> membros;
  final double tamanho;

  const PilhaAvatares(this.membros, {super.key, this.tamanho = 24});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamanho + (membros.length - 1).clamp(0, 9) * tamanho * 0.62,
        height: tamanho,
        child: Stack(children: [
          for (var i = membros.length - 1; i >= 0; i--)
            Positioned(left: i * tamanho * 0.62, child: AvatarMembro(membros[i], i, tamanho: tamanho, contorno: true)),
        ]),
      );
}

/// Agenda: "Equipe · 3 vistoriadores" com os avatares e quem lidera.
class SeloEquipeAgenda extends StatelessWidget {
  final EquipeAgenda equipe;
  final String? eu;

  const SeloEquipeAgenda(this.equipe, {super.key, this.eu});

  @override
  Widget build(BuildContext context) {
    final lider = equipe.membros.where((m) => m.email == equipe.lider).firstOrNull;
    final souLider = eu != null && eu!.toLowerCase() == equipe.lider;
    return Row(children: [
      PilhaAvatares(equipe.membros, tamanho: 22),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          'Equipe · ${equipe.membros.length} vistoriadores · '
          '${souLider ? 'você lidera' : 'líder: ${lider?.primeiroNome ?? equipe.lider}'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: CoresRenova.azul),
        ),
      ),
    ]);
  }
}

/// Faixa no topo dos Ambientes: equipe, progresso de cada um e a ação do
/// membro (líder: Juntar agora; os outros: Concluir minha parte).
class FaixaEquipe extends StatelessWidget {
  final EstadoEquipe estado;
  final String eu;
  final List<ProgressoMembro> progresso;
  final bool online;
  final int pendentes;
  final bool parteConcluida;
  final VoidCallback? aoJuntar;
  final VoidCallback? aoConcluirParte;
  final VoidCallback? aoReabrirParte;
  final VoidCallback? aoAtualizar;

  const FaixaEquipe({
    super.key,
    required this.estado,
    required this.eu,
    required this.progresso,
    this.online = true,
    this.pendentes = 0,
    this.parteConcluida = false,
    this.aoJuntar,
    this.aoConcluirParte,
    this.aoReabrirParte,
    this.aoAtualizar,
  });

  @override
  Widget build(BuildContext context) {
    final souLider = estado.ehLider(eu);
    final rel = estado.relatorio;
    final conflitos = (rel?['conflitos'] as List?)?.length ?? 0;
    return Cartao(
      cor: CoresRenova.azulSuave,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.groups_rounded, color: CoresRenova.azul, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Vistoria em equipe · ${estado.quantidade} vistoriadores',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: CoresRenova.tinta)),
          ),
          if (aoAtualizar != null)
            IconButton(
              tooltip: 'Atualizar',
              visualDensity: VisualDensity.compact,
              onPressed: aoAtualizar,
              icon: Icon(online ? Icons.sync_rounded : Icons.cloud_off_rounded, size: 20, color: CoresRenova.apagado),
            ),
        ]),
        const SizedBox(height: 4),
        for (final p in progresso) _linha(p),
        if (!online || pendentes > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              online
                  ? '$pendentes ${pendentes == 1 ? 'pedido' : 'pedidos'} subindo…'
                  : 'Sem internet: você segue trabalhando; ${pendentes > 0 ? 'os pedidos sobem' : 'tudo sobe'} quando voltar.',
              style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
            ),
          ),
        if (estado.juntadaEm != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Juntada às ${_hora(estado.juntadaEm!)}'
              '${conflitos > 0 ? ' · $conflitos ${conflitos == 1 ? 'divergência' : 'divergências'} para o painel' : ''}',
              style: TextStyle(fontSize: 12, color: conflitos > 0 ? CoresRenova.aviso : CoresRenova.ok, fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: souLider
              ? OutlinedButton.icon(
                  onPressed: aoJuntar,
                  icon: const Icon(Icons.merge_rounded, size: 18),
                  label: const Text('Juntar agora'),
                )
              : parteConcluida
                  ? Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                      Selo('MINHA PARTE CONCLUÍDA', cor: CoresRenova.ok, icone: Icons.check_rounded),
                      // Só enquanto o líder não fechou a vistoria.
                      if (estado.juntadaEm == null) TextButton(onPressed: aoReabrirParte, child: const Text('Reabrir minha parte')),
                    ])
                  : FilledButton.icon(
                      onPressed: aoConcluirParte,
                      icon: const Icon(Icons.task_alt_rounded, size: 18),
                      label: const Text('Concluir minha parte'),
                    ),
        ),
      ]),
    );
  }

  Widget _linha(ProgressoMembro p) {
    final i = estado.indiceDe(p.membro.email);
    final cor = corDoMembro(i);
    final voce = p.membro.email == eu.toLowerCase();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        AvatarMembro(p.membro, i, tamanho: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(
                  '${p.membro.primeiroNome}${voce ? ' (você)' : ''}${estado.ehLider(p.membro.email) ? ' · líder' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: CoresRenova.tinta),
                ),
              ),
              if (p.concluiu) ...[
                const SizedBox(width: 6),
                Icon(Icons.check_circle_rounded, size: 15, color: CoresRenova.ok),
              ],
            ]),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: p.fracao,
                minHeight: 5,
                color: cor,
                backgroundColor: cor.withValues(alpha: 0.15),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 92,
          child: Text(
            p.ambientes == 0
                ? 'sem ambiente'
                : '${p.ambientes} amb. · ${p.prontos}/${p.itens}',
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 11.5, color: CoresRenova.apagado),
          ),
        ),
      ]),
    );
  }

  static String _hora(DateTime d) {
    final l = d.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }
}

/// No cabeçalho do ambiente: de quem é (avatar) e Pegar / Liberar.
class DonoDoAmbiente extends StatelessWidget {
  final EstadoEquipe estado;
  final String eu;
  final String? dono;
  final VoidCallback aoPegar;
  final VoidCallback aoLiberar;

  const DonoDoAmbiente({
    super.key,
    required this.estado,
    required this.eu,
    required this.dono,
    required this.aoPegar,
    required this.aoLiberar,
  });

  @override
  Widget build(BuildContext context) {
    final d = dono;
    if (d == null) {
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(0, 34),
          ),
          onPressed: aoPegar,
          icon: const Icon(Icons.pan_tool_alt_rounded, size: 16),
          label: const Text('Pegar', style: TextStyle(fontSize: 13)),
        ),
      );
    }
    final m = estado.membro(d);
    final meu = d == eu.toLowerCase();
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: meu ? aoLiberar : aoPegar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AvatarMembro(m, estado.indiceDe(d), tamanho: 28),
          const SizedBox(width: 4),
          Icon(meu ? Icons.lock_open_rounded : Icons.lock_outline_rounded, size: 16, color: CoresRenova.apagado),
        ]),
      ),
    );
  }
}

/// Linha discreta sob o título do ambiente: "Com Bruno · 4/9 itens · 6 fotos".
String rotuloDono(EstadoEquipe e, String? dono, String eu, ProgressoAmbiente? doServidor) {
  if (dono == null) return 'Livre — toque em Pegar para fazer este ambiente';
  if (dono == eu.toLowerCase()) return 'Com você';
  final m = e.membro(dono);
  final p = doServidor;
  return p == null || p.itens == 0
      ? 'Com ${m.primeiroNome} · só leitura'
      : 'Com ${m.primeiroNome} · ${p.prontos}/${p.itens} itens · ${p.fotos} fotos';
}
