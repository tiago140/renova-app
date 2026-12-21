import 'dart:io';

import 'package:flutter/material.dart';

import '../dados/importador_galeria.dart';
import '../dados/preferencias.dart';
import '../dados/relatorio_erros.dart';
import '../dados/retorno_camera.dart';
import '../dados/telemetria.dart';
import '../dominio/acesso_fotos.dart';
import '../tema.dart';

/// Tira o aparelho do modo "Selecionar fotos" do Android 14+ (21/12/2026, Xiaomi do Tiago na versão 340:
/// a câmera do celular abria, ele tirava as fotos e o app não enxergava NENHUMA — telemetria `acesso_fotos`
/// com `acesso: parcial`, `visual_user_selected: true`, `nativa_imagens: false`, `importadas: 0`).
///
/// Nesse modo o app não consegue cumprir a função dele, então na PRIMEIRA ABERTURA de cada versão o app
/// pede a permissão de novo (com a permissão declarada no manifesto, quem manda no pedido é o app) com uma
/// tela curta de uma frase. Se o Android não mostrar mais o diálogo ('bloqueada' = negada para sempre), aí
/// sim leva às configurações, com o caminho escrito na tela.
///
/// Nunca trava a abertura do app: qualquer falha aqui é engolida e o vistoriador segue para a agenda.
/// A regra de quando pedir e quando ir às configurações é pura, em `dominio/acesso_fotos.dart`.

/// Uma vez por versão do app (`apk-341`, `dev`…): se ele disser "agora não", não insiste a cada abertura.
String chaveMigracaoFotos([String versao = RelatorioErros.versao]) => 'fotos.pedido_tudo.$versao';

/// Chamada na abertura do app, depois do logo e do login.
Future<void> pedirTodasAsFotosSePreciso(BuildContext context) async {
  if (!Platform.isAndroid) return;
  try {
    final chave = chaveMigracaoFotos();
    if (Preferencias.instancia.lerBool(chave)) return;
    final leitura = await ImportadorGaleria.conferirAcesso();
    if (!precisaPedirTodasAsFotos(acesso: leitura.acesso, jaPediuNestaVersao: false)) return;
    // Marca ANTES de perguntar: se ele fechar a tela (ou o celular fechar o app), não pergunta de novo
    // nesta versão. O aviso fixo no item e o seletor do sistema na volta da câmera continuam valendo.
    await Preferencias.instancia.gravarAgora(chave, true);
    if (!context.mounted) return;
    final querPermitir = await _perguntar(context);
    _anotar(leitura, escolha: querPermitir == true ? 'permitir' : 'agora_nao');
    if (querPermitir != true) return;
    // Com READ_MEDIA_VISUAL_USER_SELECTED declarada, este pedido é o "re-pedido" do Android 14+: o diálogo
    // traz "Permitir tudo". Resposta: 'liberada', 'negada', 'bloqueada' ou 'falhou'.
    final resposta = await Aparelho.pedirLiberacao('fotos');
    final depois = await ImportadorGaleria.conferirAcesso();
    _anotar(depois, escolha: 'pedido_$resposta');
    if (depois.acesso == AcessoFotos.total) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
            content: Text('Pronto: o Renova já enxerga as fotos da câmera do celular.')));
      }
      return;
    }
    if (!levaAsConfiguracoes(resposta: resposta, depois: depois.acesso)) return;
    if (!context.mounted) return;
    await _mandarParaConfiguracoes(context);
  } catch (e, p) {
    RelatorioErros.instancia.registrar(e, p, origem: 'acesso_fotos_migracao');
  }
}

/// Telemetria do mesmo tipo da tela de fotos (`acesso_fotos` em rv_app_desempenho), com
/// `momento: 'migracao'`: dá para ver no painel quantos aparelhos estavam em "Selecionar fotos" e como
/// terminou. Sem dado de cliente.
void _anotar(LeituraFotos leitura, {required String escolha}) {
  Telemetria.instancia.anotar('acesso_fotos', extra: {
    ...leitura.paraTelemetria(momento: 'migracao'),
    'escolha': escolha,
  });
}

Future<bool?> _perguntar(BuildContext context) => showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.photo_library_rounded, color: CoresRenova.laranja, size: 40),
        title: const Text('Liberar todas as fotos'),
        content: const Text(
          '$frasePedirTodasAsFotos\n\nNa pergunta do Android, toque em "Permitir tudo".',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Agora não')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Permitir')),
        ],
      ),
    );

Future<void> _mandarParaConfiguracoes(BuildContext context) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.tune_rounded, color: CoresRenova.laranja, size: 40),
        title: const Text('Liberar nas configurações'),
        content: const Text(
          'O Android não pergunta mais. Nas configurações do Renova, toque em:\n\n'
          '$caminhoPermitirTudo',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Agora não')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ImportadorGaleria.abrirPermissoes();
            },
            child: const Text('Abrir configurações'),
          ),
        ],
      ),
    );
