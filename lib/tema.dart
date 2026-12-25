import 'package:flutter/material.dart';

import 'dominio/modelos.dart';

/// Cores que mudam com o tema do celular (claro/escuro). Os nomes são os
/// mesmos nos dois: as telas usam `CoresRenova.tinta`, `CoresRenova.painel`…
/// e recebem a variante certa.
class PaletaRenova {
  final Brightness brilho;

  /// Texto principal, texto secundário, linhas/bordas.
  final Color tinta, apagado, linha;

  /// Fundo das telas e dos cartões.
  final Color fundo, painel;

  /// Azul-marinho como cor de texto/ícone (no escuro vira um azul claro).
  final Color realce;

  final Color laranjaEscuro, laranjaSuave;
  final Color azul, azulSuave;
  final Color ok, okSuave, aviso, avisoSuave, pendente, pendenteSuave;

  /// Sombra dos cartões.
  final Color sombra;

  const PaletaRenova({
    required this.brilho,
    required this.tinta,
    required this.apagado,
    required this.linha,
    required this.fundo,
    required this.painel,
    required this.realce,
    required this.laranjaEscuro,
    required this.laranjaSuave,
    required this.azul,
    required this.azulSuave,
    required this.ok,
    required this.okSuave,
    required this.aviso,
    required this.avisoSuave,
    required this.pendente,
    required this.pendenteSuave,
    required this.sombra,
  });

  /// Alto contraste (sol forte): só o texto de apoio e as linhas ficam mais fortes, com as mesmas cores do iPhone
  /// (iphone-ios/src/estilo.css, data-contraste). Nada de filtro por cima da tela: ele tingia tudo de roxo (24/12/2026).
  PaletaRenova get comContraste => PaletaRenova(
    brilho: brilho,
    tinta: tinta,
    apagado: brilho == Brightness.dark ? const Color(0xFFE3E7F5) : const Color(0xFF2B3350),
    linha: brilho == Brightness.dark ? const Color(0xFF8E97BD) : const Color(0xFF6B7390),
    fundo: fundo,
    painel: painel,
    realce: realce,
    laranjaEscuro: laranjaEscuro,
    laranjaSuave: laranjaSuave,
    azul: azul,
    azulSuave: azulSuave,
    ok: ok,
    okSuave: okSuave,
    aviso: aviso,
    avisoSuave: avisoSuave,
    pendente: pendente,
    pendenteSuave: pendenteSuave,
    sombra: sombra,
  );

  static final claraForte = clara.comContraste;
  static final escuraForte = escura.comContraste;

  static PaletaRenova de(Brightness brilho, {bool contraste = false}) => brilho == Brightness.dark
      ? (contraste ? escuraForte : escura)
      : (contraste ? claraForte : clara);

  static const clara = PaletaRenova(
    brilho: Brightness.light,
    tinta: Color(0xFF0B1640),
    apagado: Color(0xFF586079),
    linha: Color(0xFFDDE1EC),
    fundo: Color(0xFFF4F5F9),
    painel: Colors.white,
    realce: Color(0xFF0B1650),
    laranjaEscuro: Color(0xFFC24E0E),
    laranjaSuave: Color(0xFFFDEBDD),
    azul: Color(0xFF255EC9),
    azulSuave: Color(0xFFE7EBF8),
    ok: Color(0xFF137A45),
    okSuave: Color(0xFFE3F4EA),
    aviso: Color(0xFF9A5600),
    avisoSuave: Color(0xFFFDF1DE),
    pendente: Color(0xFFB42318),
    pendenteSuave: Color(0xFFFCE8E6),
    sombra: Color(0x140B1640),
  );

  /// Escuro em azul-grafite, em três níveis (Tiago, 24/12/2026): fundo, cartão e campo, para uma peça não se
  /// misturar com a outra. Textos claros e cores de estado com contraste ≥ 4,5:1 sobre o cartão. Os mesmos
  /// valores do iPhone (iphone-ios/src/estilo.css, :root[data-tema="escuro"]).
  static const escura = PaletaRenova(
    brilho: Brightness.dark,
    tinta: Color(0xFFF1F4FA),
    apagado: Color(0xFFAEB8CE),
    linha: Color(0xFF35415F),
    fundo: Color(0xFF0E1320),
    painel: Color(0xFF182033),
    realce: Color(0xFFA9C4FF),
    laranjaEscuro: Color(0xFFFFAB7A),
    laranjaSuave: Color(0xFF3D2819),
    azul: Color(0xFF8DB4FF),
    azulSuave: Color(0xFF1E2E50),
    ok: Color(0xFF5FD39A),
    okSuave: Color(0xFF143526),
    aviso: Color(0xFFF5BE6B),
    avisoSuave: Color(0xFF332919),
    pendente: Color(0xFFFF948A),
    pendenteSuave: Color(0xFF3F2024),
    sombra: Color(0x59000000),
  );
}

/// Identidade Renova: azul-marinho e laranja do portal (portal.renovavistoria.com.br),
/// azul do logo e escuro do banner do laudo.
///
/// As cores da marca (marinho, laranja, câmera) são fixas. As de texto,
/// fundo e estado seguem o tema do celular: [usar] troca a paleta (o app
/// chama ao montar e quando o celular muda entre claro e escuro).
class CoresRenova {
  static PaletaRenova _p = PaletaRenova.clara;

  /// Troca a paleta (claro/escuro). Verdadeiro se mudou.
  static bool usar(Brightness brilho, {bool contraste = false}) {
    final nova = PaletaRenova.de(brilho, contraste: contraste);
    if (identical(nova, _p)) return false;
    _p = nova;
    return true;
  }

  static bool get escuroAtivo => _p.brilho == Brightness.dark;
  static bool get contrasteAtivo => identical(_p, PaletaRenova.claraForte) || identical(_p, PaletaRenova.escuraForte);

  /// Botão redondo e campo sobre o fundo; trilho das abas; aba escolhida (os mesmos do iPhone).
  static Color get campo => escuroAtivo ? const Color(0xFF232D45) : painel;
  static Color get trilho => escuroAtivo ? painel : const Color(0xFFE8EAF1);
  static Color get selecionado => escuroAtivo ? const Color(0xFF31436F) : Colors.white;

  // Marca (iguais nos dois temas).
  static const marinho = Color(0xFF0B1650);
  static const marinho2 = Color(0xFF16236B);
  static const laranja = Color(0xFFF26B1D);

  /// Cartão em destaque (texto branco por cima): marinho no claro; no escuro, grafite azulado com borda.
  static Color get marca => escuroAtivo ? const Color(0xFF1F2D50) : marinho;
  static Color get marca2 => escuroAtivo ? const Color(0xFF2A3B66) : marinho2;
  static Color get bordaMarca => escuroAtivo ? const Color(0xFF3B4C78) : Colors.transparent;
  static const escuro = Color(0xFF212226);

  /// Cores de estado fortes (fundo de selo/botão com texto branco), iguais nos dois temas.
  static const okForte = Color(0xFF137A45);
  static const pendenteForte = Color(0xFFB42318);
  static const azulForte = Color(0xFF255EC9);

  // Do tema (claro/escuro).
  static Color get tinta => _p.tinta;
  static Color get apagado => _p.apagado;
  static Color get linha => _p.linha;
  static Color get fundo => _p.fundo;
  static Color get painel => _p.painel;
  static Color get realce => _p.realce;
  static Color get laranjaEscuro => _p.laranjaEscuro;
  static Color get laranjaSuave => _p.laranjaSuave;
  static Color get azul => _p.azul;
  static Color get azulSuave => _p.azulSuave;
  static Color get ok => _p.ok;
  static Color get okSuave => _p.okSuave;
  static Color get aviso => _p.aviso;
  static Color get avisoSuave => _p.avisoSuave;
  static Color get pendente => _p.pendente;
  static Color get pendenteSuave => _p.pendenteSuave;
  static Color get sombra => _p.sombra;

  // Câmera (sempre escura, nos dois temas).
  static const fundoEscuro = Color(0xFF070B1F);
  static const cartaoEscuro = Color(0xFF141B3A);
  static const bordaEscura = Color(0xFF26304F);
  static const textoSecundario = Color(0xFF9AA3BF);
  static const destaque = Color(0xFFFF8A4C);
  static const defeito = Color(0xFFFF7A6E);
  static const okClaro = Color(0xFF4CC983);

  /// Azul do contador de fotos (selo 📷 3), igual nos dois temas.
  static const contador = Color(0xFF2F6BEA);

  /// Cor de cada ambiente (bolinha/ícone), em sequência.
  static const secoes = [
    Color(0xFF255EC9), Color(0xFFF26B1D), Color(0xFF137A45), Color(0xFF7B4FD6),
    Color(0xFF0E8C9B), Color(0xFFC2185B), Color(0xFF9A5600), Color(0xFF16236B),
  ];

  /// No escuro, as cores dos ambientes clareiam um pouco (ícone sobre fundo escuro).
  static Color secao(int ordem) {
    final c = secoes[ordem % secoes.length];
    return escuroAtivo ? Color.lerp(c, Colors.white, 0.32)! : c;
  }
}

const fonteMono = 'JetBrainsMono';

/// Cor de estado como FUNDO com texto branco: no escuro as cores de estado
/// ficam claras (para texto), então o fundo escurece para o branco seguir legível.
Color fundoForte(Color c) => CoresRenova.escuroAtivo ? Color.lerp(c, const Color(0xFF000000), 0.42)! : c;

/// Cor de cada tipo de vistoria: Entrada verde, Saída vermelho, Constatação azul, Revistoria laranja.
Color corDoTipo(TipoVistoria t) => switch (t) {
      TipoVistoria.entrada => CoresRenova.ok,
      TipoVistoria.saida => CoresRenova.pendente,
      TipoVistoria.constatacao => CoresRenova.azul,
      TipoVistoria.revistoria => CoresRenova.escuroAtivo ? const Color(0xFFFF9A5C) : CoresRenova.laranja,
    };

/// Fundo do selo do tipo (ENTRADA, SAÍDA…): cor viva com texto branco legível, igual nos dois apps (docs/VISUAL.md).
Color seloDoTipo(TipoVistoria t) => switch (t) {
      TipoVistoria.entrada => const Color(0xFF0E8A45),
      TipoVistoria.saida => const Color(0xFFD92D20),
      TipoVistoria.constatacao => CoresRenova.azulForte,
      TipoVistoria.revistoria => const Color(0xFFC24E0E),
    };

/// O mesmo, a partir do rótulo do tipo; rótulo desconhecido fica na [cor] dada.
Color seloDoRotulo(String rotulo, Color cor) => switch (rotulo.trim().toLowerCase()) {
      'entrada' => seloDoTipo(TipoVistoria.entrada),
      'saída' || 'saida' => seloDoTipo(TipoVistoria.saida),
      'constatação' || 'constatacao' => seloDoTipo(TipoVistoria.constatacao),
      'revistoria' => seloDoTipo(TipoVistoria.revistoria),
      _ => fundoForte(cor),
    };

/// Tema do app. [brilho] escuro usa a paleta escura (o app passa os dois para
/// o MaterialApp e o celular escolhe). A câmera é sempre escura.
ThemeData temaRenova([Brightness brilho = Brightness.light, bool contraste = false]) {
  final p = PaletaRenova.de(brilho, contraste: contraste);
  final escuro = brilho == Brightness.dark;
  final cores = ColorScheme.fromSeed(
    seedColor: CoresRenova.marinho,
    brightness: brilho,
    primary: escuro ? p.realce : CoresRenova.marinho,
    onPrimary: escuro ? CoresRenova.marinho : Colors.white,
    secondary: CoresRenova.laranja,
    onSecondary: Colors.white,
    surface: p.painel,
    onSurface: p.tinta,
    onSurfaceVariant: p.apagado,
    outline: p.linha,
    outlineVariant: p.linha,
    error: p.pendente,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brilho,
    colorScheme: cores,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: p.fundo,
    canvasColor: p.painel,
    dividerColor: p.linha,
    dividerTheme: DividerThemeData(color: p.linha),
    iconTheme: IconThemeData(color: p.tinta),
    listTileTheme: ListTileThemeData(iconColor: p.apagado, textColor: p.tinta),
    appBarTheme: AppBarTheme(
      backgroundColor: p.fundo,
      foregroundColor: p.tinta,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: p.tinta),
    ),
    cardTheme: CardThemeData(
      color: p.painel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: escuro ? const Color(0xFF232D45) : p.fundo,
      isDense: true,
      hintStyle: TextStyle(color: p.apagado),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.azul, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CoresRenova.laranja,
        foregroundColor: Colors.white,
        disabledBackgroundColor: p.linha,
        disabledForegroundColor: p.apagado,
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.tinta,
        minimumSize: const Size(48, 48),
        side: BorderSide(color: p.linha),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: escuro ? p.realce : CoresRenova.marinho)),
    chipTheme: ChipThemeData(
      backgroundColor: p.painel,
      selectedColor: escuro ? const Color(0xFF3A5FC0) : CoresRenova.marinho,
      side: BorderSide(color: p.linha),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: p.tinta),
      secondaryLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
      checkmarkColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        // Visual único com o iPhone (docs/VISUAL.md): trilho claro e a opção ativa em cartão branco.
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected)
            ? (escuro ? const Color(0xFF31436F) : Colors.white)
            : p.linha.withValues(alpha: 0.6)),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.tinta : p.apagado),
        side: WidgetStateProperty.all(BorderSide(color: p.linha)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : p.apagado),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? CoresRenova.laranja : p.linha),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? CoresRenova.laranja : p.apagado),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      // Aviso flutuante: margem inferior para ficar acima da barra de ações do rodapé (botão laranja).
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      backgroundColor: escuro ? const Color(0xFF31436F) : CoresRenova.marinho,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(fontFamily: 'Inter', color: Colors.white),
      actionTextColor: const Color(0xFFFFB27F),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.painel,
      modalBackgroundColor: p.painel,
      showDragHandle: true,
      dragHandleColor: p.apagado,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.painel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(color: p.painel),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: escuro ? p.realce : CoresRenova.marinho),
  );
}

/// Marca todas as telas abertas para redesenhar (troca de tema claro/escuro:
/// as cores que não vêm do Theme também mudam). O estado das telas fica.
void redesenharTudo() {
  void marcar(Element e) {
    e.markNeedsBuild();
    e.visitChildren(marcar);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(marcar);
}

String _dois(int n) => n.toString().padLeft(2, '0');

String formatarData(DateTime d) => '${_dois(d.day)}/${_dois(d.month)}/${d.year}';

String formatarHora(DateTime d) => '${_dois(d.hour)}:${_dois(d.minute)}';

String formatarDataHora(DateTime d) => '${formatarData(d)} ${formatarHora(d)}';
