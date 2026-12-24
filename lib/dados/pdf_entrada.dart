import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../dominio/modelos.dart';
import '../dominio/revisao.dart';
import 'agenda_remota.dart';
import 'banco.dart';
import 'sincronizacao.dart';

/// PDF da vistoria inicial guardado no celular (Tiago, 24/12/2026): baixa com a vistoria, abre sem internet e sai sozinho
/// quando a vistoria de saída já está inteira no sistema. É só uma cópia: o original continua no servidor. Mesmas regras
/// de iphone-ios/src/pdfEntrada.ts.
class PdfEntrada {
  PdfEntrada._();

  /// Muda quando um PDF chega ou sai do celular (as telas escutam).
  static final versao = ValueNotifier<int>(0);

  /// Depois disso, com internet, baixa de novo: o escritório pode ter trocado o PDF.
  static const vale = Duration(hours: 6);

  /// Para os testes: troca a pasta, o link do servidor e o cliente de internet.
  @visibleForTesting
  static Directory? pastaDeTeste;
  @visibleForTesting
  static Future<String?> Function(String agendaId)? linkDeTeste;
  @visibleForTesting
  static http.Client Function() novoCliente = http.Client.new;

  static Future<Directory> _pasta() async {
    final d = pastaDeTeste ?? Directory('${(await getApplicationSupportDirectory()).path}/pdfs_entrada');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static String _nome(String agendaId) => agendaId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  static Future<File> _arquivo(String agendaId) async => File('${(await _pasta()).path}/${_nome(agendaId)}.pdf');

  /// O PDF que já está no celular; null = ainda não baixou.
  static Future<File?> guardado(String agendaId) async {
    if (agendaId.trim().isEmpty) return null;
    try {
      final f = await _arquivo(agendaId);
      return await f.exists() && await f.length() > 100 ? f : null;
    } catch (_) {
      return null;
    }
  }

  static final _baixando = <String, Future<File?>>{};

  /// Baixa e guarda. O que já estava guardado só é trocado depois de o novo chegar inteiro.
  static Future<File?> baixar(String agendaId) =>
      _baixando[agendaId] ??= _baixar(agendaId).whenComplete(() {
        // Entre chaves: devolver o que saiu do mapa faria o pedido esperar por ele mesmo.
        _baixando.remove(agendaId);
      });

  static Future<File?> _baixar(String agendaId) async {
    final url = linkDeTeste != null ? await linkDeTeste!(agendaId) : (await AgendaRemota.entradaPdf(agendaId))?.url;
    if (url == null) return null;
    final destino = await _arquivo(agendaId);
    final parcial = File('${destino.path}.parte');
    final c = novoCliente();
    try {
      final r = await c.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) return null;
      final saida = parcial.openWrite();
      var recebidos = 0;
      try {
        // Direto para o arquivo: PDF grande não passa pela memória.
        await for (final pedaco in r.stream.timeout(const Duration(seconds: 40))) {
          recebidos += pedaco.length;
          saida.add(pedaco);
        }
      } finally {
        await saida.close();
      }
      final esperado = r.contentLength;
      if (esperado != null && r.headers['content-encoding'] == null && recebidos != esperado) return null;
      if (!await _ehPdf(parcial)) return null;
      await parcial.rename(destino.path);
      await destino.setLastModified(DateTime.now());
      versao.value++;
      return destino;
    } finally {
      c.close();
      try {
        if (await parcial.exists()) await parcial.delete();
      } catch (_) {}
    }
  }

  static Future<bool> _ehPdf(File f) async {
    final a = await f.open();
    try {
      return String.fromCharCodes(await a.read(1024)).contains('%PDF');
    } finally {
      await a.close();
    }
  }

  static Future<bool> _recente(File f) async => DateTime.now().difference(await f.lastModified()) < vale;

  /// O PDF para abrir agora: o guardado, se é recente; senão o do servidor, com o guardado de reserva (sem internet).
  static Future<File?> pegar(String agendaId) async {
    final g = await guardado(agendaId);
    if (g != null && await _recente(g)) return g;
    try {
      // Com um PDF na mão, o vistoriador não espera a rede ruim: poucos segundos e abre o que já tem.
      final novo = g == null ? await baixar(agendaId) : await baixar(agendaId).timeout(const Duration(seconds: 6));
      return novo ?? g;
    } catch (_) {
      return g;
    }
  }

  /// Vistoria de saída concluída e INTEIRA no sistema (textos e todas as fotos confirmados): o PDF da entrada sai do
  /// celular. Com ajuste pedido pelo escritório, fica (ou baixa de novo ao abrir).
  static Future<Set<String>> _jaNoSistema(Banco banco, List<Vistoria> vistorias,
      Future<bool> Function(String vistoriaId) todaNoSistema) async {
    final pedidos = await banco.pedidosPorVistoria();
    return {
      for (final v in vistorias)
        if (v.agendaId case final id? when concluidaNoApp(v) && (pedidos[v.id] ?? const []).isEmpty)
          if (await todaNoSistema(v.id)) id,
    };
  }

  /// Apaga as cópias que já não servem. Devolve as agendas limpas.
  static Future<List<String>> apagarEnviados(Banco banco, {Future<bool> Function(String vistoriaId)? todaNoSistema}) async {
    final prontas =
        await _jaNoSistema(banco, await banco.vistorias(), todaNoSistema ?? Sincronizacao.instancia.vistoriaTodaNaNuvem);
    final fora = <String>[];
    for (final id in prontas) {
      final f = await _arquivo(id);
      if (!await f.exists()) continue;
      await f.delete();
      fora.add(id);
    }
    if (fora.isNotEmpty) versao.value++;
    return fora;
  }

  static bool _preparando = false;

  /// Com internet: deixa no celular os PDFs das minhas vistorias de hoje e de amanhã e das que estão em andamento, um por
  /// vez, e tira os que já não servem.
  static Future<void> preparar(Banco banco, List<AgendaItem> agenda,
      {Future<bool> Function(String vistoriaId)? todaNoSistema, DateTime? hoje}) async {
    if (_preparando) return;
    _preparando = true;
    try {
      final toda = todaNoSistema ?? Sincronizacao.instancia.vistoriaTodaNaNuvem;
      await apagarEnviados(banco, todaNoSistema: toda);
      final vistorias = await banco.vistorias();
      final prontas = await _jaNoSistema(banco, vistorias, toda);
      final emUso = {for (final v in vistorias) if (!prontas.contains(v.agendaId)) ?v.agendaId};
      // Saiu da agenda e não tem vistoria no celular: não serve mais.
      final vivos = {for (final a in agenda) _nome(a.id), for (final id in emUso) _nome(id)};
      if (agenda.isNotEmpty) {
        await for (final e in (await _pasta()).list()) {
          if (e is! File || !e.path.endsWith('.pdf')) continue;
          final nome = e.uri.pathSegments.last.replaceFirst(RegExp(r'\.pdf$'), '');
          if (!vivos.contains(nome)) await e.delete();
        }
      }
      final h = hoje ?? DateTime.now();
      final depoisDeAmanha = DateTime(h.year, h.month, h.day + 2);
      for (final a in agenda) {
        if (!a.minha || prontas.contains(a.id) || !a.temPdfEntrada || a.entradaMontar) continue;
        if (!emUso.contains(a.id) && !a.dia.isBefore(depoisDeAmanha)) continue;
        final g = await guardado(a.id);
        if (g != null && await _recente(g)) continue;
        try {
          await baixar(a.id);
        } catch (_) {
          // Sem internet ou sem espaço: tenta de novo na próxima leitura da agenda.
        }
      }
    } catch (e) {
      debugPrint('PdfEntrada: $e');
    } finally {
      _preparando = false;
    }
  }
}

/// O que se sabe do PDF de uma agenda: olha a agenda salva e o que já está no celular.
typedef SituacaoPdf = ({bool tem, SeloEntrada? selo, bool noCelular});

Future<SituacaoPdf> situacaoDoPdf(String agendaId) async {
  final cache = await AgendaRemota.lerCache();
  final a = cache?.itens.where((x) => x.id == agendaId).firstOrNull;
  final no = await PdfEntrada.guardado(agendaId) != null;
  return (tem: (a?.temPdfEntrada ?? false) || no, selo: a?.seloEntrada, noCelular: no);
}
