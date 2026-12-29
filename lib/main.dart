import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';

import 'dados/banco.dart';
import 'dados/cofre_fotos.dart';
import 'dados/desempenho.dart';
import 'dados/fila_fotos.dart';
import 'dados/galeria_camera.dart';
import 'dados/limpeza_local.dart';
import 'dados/preferencias.dart';
import 'dados/reenvio_painel.dart';
import 'dados/medidor_consumo.dart';
import 'dados/rastreio.dart';
import 'dados/relatorio_erros.dart';
import 'dados/sessao.dart';
import 'dados/sincronizacao.dart';
import 'dados/trava_app.dart';
import 'dados/trocas_offline.dart';
import 'dominio/fichas.dart';
import 'dominio/marcas.dart';
import 'dominio/modelos_painel.dart';
import 'telas/abertura.dart';
import 'telas/atualizacao_tela.dart';
import 'telas/login_page.dart';
import 'telas/agenda_page.dart';
import 'telas/preparar_celular_page.dart';
import 'telas/trava_tela.dart';
import 'telas/visor_pdf.dart';
import 'tema.dart';

/// O que as telas usam: banco local, cofre das fotos, modelos do painel e
/// fichas (checklist por tipo de item).
class Servicos {
  final Banco banco;
  final CofreFotos cofre;
  final ModelosPainel modelos;
  final Fichas fichas;

  /// Fila de preparo das fotos da câmera (rajada): o disparo só entrega o
  /// arquivo cru e segue; o resto acontece aqui atrás (ver [FilaFotos]).
  final FilaFotos fila;

  Servicos(this.banco, this.cofre, this.modelos, this.fichas, {FilaFotos? fila})
      : fila = fila ?? FilaFotos.doCofre(cofre, banco);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Erros e travamentos sobem sozinhos para o painel (tabela app_erros).
  await RelatorioErros.instancia.iniciar();
  await Preferencias.instancia.carregar();
  // App sempre em pé: a câmera grava a foto na posição real do celular (sensor).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final banco = await Banco.abrir();
  await Desempenho.instancia.carregar();
  // Login do painel (e-mail + código). Sem internet o app segue normal.
  await Sessao.iniciar();
  // Pasta interna do app (não aparece na galeria e não é apagada pelo sistema).
  final raiz = await getApplicationSupportDirectory();
  final cofre = CofreFotos(raiz: Directory(raiz.path), registro: banco);
  // Itens e subitens por ambiente: padrão do app até o painel enviar o da Renova.
  final modelos = ModelosPainel.deJson(await rootBundle.loadString('assets/modelos_painel.json'));
  final fichas = Fichas.deJson(await rootBundle.loadString(caminhoFichas));
  // Marcas por categoria: só sugere ao digitar a marca do item.
  Marcas.instancia = Marcas.deJson(await rootBundle.loadString(caminhoMarcas));
  // Fotos e vistorias sobem sozinhas para a nuvem (retoma de onde parou).
  unawaited(Sincronizacao.instancia.iniciar(banco: banco));
  // Espaço: fotos confirmadas na nuvem saem do celular sozinhas (nunca as não confirmadas).
  final limpeza = LimpezaLocal.iniciar(banco: banco, raiz: cofre.raiz);
  // Correções aprovadas da equipe, para o corretor do celular sem internet.
  TrocasOffline.iniciar();
  // Controle do escritório: "tirar do celular" depois do envio forçado (só com o app aberto).
  ReenvioPainel.aoRemover = limpeza.removerVistoria;
  // Expediente: check-ins e posição para o escritório (só com vistoria em andamento ou entre as do dia).
  Rastreio.instancia.iniciar(banco);
  // Bateria e temperatura no expediente, para investigar celular esquentando.
  MedidorConsumo.iniciar(banco);
  // Trava com a digital/PIN do celular (e exige bloqueio de tela, que liga a criptografia do Android).
  await TravaApp.instancia.iniciar();
  final servicos = Servicos(banco, cofre, modelos, fichas);
  // Avisos das fotos que terminam de ser preparadas com a câmera já fechada
  // (a câmera, enquanto aberta, mostra o aviso nela mesma).
  servicos.fila.aoAvisar = (aviso) {
    final ctx = navegadorRenova.currentContext;
    if (ctx == null || !ctx.mounted) return;
    ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(content: Text(aviso)));
  };
  runApp(RenovaApp(servicos: servicos));
  // Fotos que ficaram sem terminar o preparo (app fechado no meio, bateria
  // acabou): voltam para a fila agora. Nunca perder foto.
  unawaited(servicos.fila.retomar());
  // Fotos da câmera do celular: recupera a importação que o celular interrompeu e tira da galeria o que já
  // está guardado no app (inclusive de vistorias antigas). Tenta de novo a cada volta ao app.
  GaleriaCamera.iniciar(banco: banco, cofre: cofre, avisar: (aviso) {
    final ctx = navegadorRenova.currentContext;
    if (ctx == null || !ctx.mounted) return;
    ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(content: Text(aviso)));
  });
}

/// Navegador do app: a abertura fica acima dele e usa esta chave para abrir o login.
final navegadorRenova = GlobalKey<NavigatorState>();

class RenovaApp extends StatelessWidget {
  final Servicos servicos;

  const RenovaApp({super.key, required this.servicos});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Aparencia.instancia,
      builder: (context, _) => MaterialApp(
        navigatorKey: navegadorRenova,
        title: 'Renova Vistoria',
        debugShowCheckedModeBanner: false,
        // Claro, escuro ou conforme o celular: Perfil › Tema (a câmera é sempre escura).
        theme: temaRenova(),
        darkTheme: temaRenova(Brightness.dark),
        themeMode: switch (Aparencia.instancia.tema) {
          TemaApp.aparelho => ThemeMode.system,
          TemaApp.claro => ThemeMode.light,
          TemaApp.escuro => ThemeMode.dark,
        },
        // Troca na hora: as cores das telas (CoresRenova) mudam junto com o tema.
        themeAnimationDuration: Duration.zero,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Na primeira abertura: logo Renova → login → "Preparar o celular" (por cima da agenda).
        // Letras maiores e alto contraste (escolhidos no Perfil) valem no app inteiro.
        builder: (context, filho) => ListenableBuilder(
          listenable: Aparencia.instancia,
          builder: (context, _) {
            final a = Aparencia.instancia;
            final mq = MediaQuery.of(context);
            final brilho = a.escuroAgora(celularEscuro: mq.platformBrightness == Brightness.dark)
                ? Brightness.dark
                : Brightness.light;
            // Celular mudou entre claro e escuro com o app aberto: redesenha tudo
            // (mantém a tela e o que foi digitado).
            if (CoresRenova.usar(brilho, contraste: a.altoContraste)) WidgetsBinding.instance.addPostFrameCallback((_) => redesenharTudo());
            // Tocar fora do campo depois de digitar fecha o teclado (em qualquer tela).
            // Quem trata o toque (botão, campo, lista) vence; só o toque "solto" chega aqui.
            Widget tela = MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(a.escala), platformBrightness: brilho),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                child: ComPdfDaVistoria(child: filho!),
              ),
            );
            if (a.altoContraste) tela = Theme(data: temaRenova(brilho, true), child: tela);
            // Relógio e botões do celular na cor da tela (a barra de baixo ficava branca no modo escuro).
            final escuro = brilho == Brightness.dark;
            tela = AnnotatedRegion<SystemUiOverlayStyle>(
              value: (escuro ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: CoresRenova.fundo,
                systemNavigationBarDividerColor: CoresRenova.fundo,
                systemNavigationBarIconBrightness: escuro ? Brightness.light : Brightness.dark,
                systemNavigationBarContrastEnforced: false,
              ),
              child: tela,
            );
            // Abertura animada por cima de todas as telas (nada a esconde) e, sem login,
            // a tela de usuário e senha logo em seguida ("Usar sem login" volta para a agenda).
            return TravaTela(
                child: Abertura(
              aoPassar: (_) async {
                final nav = navegadorRenova.currentState;
                // Armazenamento demorou na abertura: recupera antes de pedir a senha de novo.
                if (!Sessao.logado) await Sessao.recuperar();
                if (Sessao.iniciada && !Sessao.logado && nav != null) {
                  await nav.push(MaterialPageRoute<bool>(builder: (_) => LoginPage(emailInicial: Sessao.email)));
                }
              },
              child: AtualizacaoObrigatoria(banco: servicos.banco, child: tela),
            ));
          },
        ),
        // "Preparar o celular" só abre depois da abertura e do login.
        home: PreparoNaPrimeiraVez(child: AgendaPage(servicos: servicos)),
      ));
}
