# Visual único: Android e iPhone (Tiago, 22/12/2026)

Pedido: "visual único, sempre prezando pela minimalidade, equilíbrio de cor, visão, qualidade de informação, sempre com menos bagunça".

1. **Uma ação principal por tela**, em laranja. As outras são brancas com borda. Sincronizar é branca.
2. **Cor cheia só quando importa**: azul = subindo; laranja-escuro = parado; vermelho = sem login. Terminou = uma linha discreta em verde.
3. **Selo do tipo** vivo e legível, igual nos dois: entrada #0E8A45, saída #D92D20, revistoria #C24E0E, constatação #255EC9, texto branco.
4. **Abas** em trilho claro, com a ativa em cartão branco.
5. **Cartões** brancos, cantos de 20 a 24, sombra leve (4/14, 8%). Sem degradê no cartão em andamento.
6. **Texto curto**: a instrução cabe em uma linha; o que o botão já diz não se repete em parágrafo.
7. **Busca** é ícone no topo da vistoria; no Início só aparece com 4 vistorias ou mais.
8. **Item compacto**: texto, fotos e a lista do ambiente na mesma tela.
9. Um ícone para cada coisa (energia, água e gás diferentes). Sem emoji.
10. Alerta que pede ação nunca some por causa do visual.

## Modo escuro (Tiago, 24/12/2026)

Azul-grafite em três níveis, do fundo para a frente: fundo #0E1320, cartão #182033, campo #232D45. Selecionado #31436F
(etiqueta #3A5FC0). Linha #35415F, texto #F1F4FA, apoio #AEB8CE, ligação #A9C4FF. Verde #5FD39A, aviso #F5BE6B,
pendência #FF948A. O laranja da marca não muda. Bloco marinho ganha borda #3B4C78 no escuro. Sem cor fixa na tela: usar as
variáveis (`estilo.css`) ou `CoresRenova` (`tema.dart`).

## Tela da vistoria (Tiago, 24/12/2026: "quero formato, estilo e tamanho da fonte iguais ao iPhone")

O Android segue as medidas de `iphone-ios/src/estilo.css`. Peças em `lib/telas/ui.dart`: `TrilhoDeAbas`, `BotaoAba`, `AnelPronto`,
`LinhaDoCartao`, `BotaoBaixo`. Topo, menu e rodapé em `lib/telas/vistoria_topo.dart`.
- Letra: o iPhone usa a do sistema (a fonte Poppins do `estilo.css` aponta para `/campo/` e não carrega; ele aprovou assim). No
  Android vai a Inter, livre e muito parecida. Tamanho padrão "normal", os mesmos degraus (1; 1,12; 1,25).
- Alto contraste troca só texto de apoio, linhas e contorno dos cartões. Sem filtro de cor e sem engrossar a letra.
- Topo: endereço em até 2 linhas, tipo e "N de M itens"; o resto fica nos três pontinhos. Com o PDF em meia tela o topo rola junto.
- Rodapé: o próximo passo ("Continuar: Muro · Fachada", medidores, chaves, finalizar).
- PDF: 100% é a largura da tela e é o menor tamanho.

Mudou em um app, muda no outro.
