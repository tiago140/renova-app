# Paridade entre o app Android (apk) e o Renova App do iPhone

Regra definida pelo Tiago em 06/12/2026: **a partir de agora, tudo o que for feito em um app precisa ser feito no outro.**

- App Android: `app/` (Flutter), distribuído por apk.
- Renova App do iPhone: `campo/` (webapp), publicado em portal.renovavistoria.com.br/iphone/.

## 24/12/2026: iPhone v42, foto sem imagem
- iPhone: se o quadro vier todo de uma cor só no instante do toque, o app pega o seguinte sozinho (até 8 vezes, menos de 1 s), sem perguntar nada. Continuou sem imagem: a foto é guardada com o aviso de sempre.
- Android (mesma data, falta publicar): a foto da câmera do app que sai toda de uma cor só é refeita sozinha, sem perguntar e sem segurar o
  disparador, com no máximo 2 novas tentativas. Só refaz com a câmera aberta e à vista, no mesmo item, na mesma lente, fora do vídeo e da
  troca de lente, e até 5 s depois do toque (depois disso o celular já pode estar apontado para outra coisa). Saiu boa: entra no lugar da
  vazia, com a mesma marcação e a hora do toque; a vazia fica guardada, escondida. Não saiu: a primeira fica, com o aviso de sempre.
  Regra em `lib/dominio/foto_refeita.dart`, troca em `lib/dados/fila_fotos.dart`, testes em `test/foto_refeita_test.dart`.
- Diferenças que ficam: o iPhone copia o quadro da tela (até 8 vezes, menos de 1 s) e descarta o quadro vazio antes de virar foto; o Android
  tira outra foto do sensor, e só sabe que saiu vazia depois do preparo. Os dois registram `foto_quadro_vazio` (tentativas, se salvou, lente).
- Câmera do celular e galeria: nada muda.

## Como aplicar

1. Toda mudança de função, regra, texto ou visual em um dos apps entra no outro na mesma entrega.
2. Regras de negócio ficam no domínio do Android (`app/lib/dominio`) e chegam ao iPhone pela ponte (`app/tool/dominio_web.dart`); não se reescreve regra no iPhone.
3. Se a mudança não cabe em uma das plataformas (limite do sistema), registrar na tabela "Só existe em um" com o motivo, em vez de deixar passar em branco.
4. Ao entregar, dizer ao Tiago o que entrou em cada app e o que falta publicar em cada um (publicação do portal para o iPhone, apk novo para o Android).
5. Esta tabela é atualizada na mesma entrega.

## Situação em 06/12/2026

Levantamento feito pelo código; "a conferir" quer dizer que ainda não foi comparado tela a tela.

### Falta no iPhone (existe no Android)

| Função | Observação |
| --- | --- |
| Montar a saída a partir do PDF anexado no agendamento (leitura do PDF no app) | No iPhone a saída nasce da vistoria de origem no sistema ou do índice do ZIP/JSON da entrada (16/12/2026); a leitura direta do PDF no aparelho continua só no Android |
| Revisão padrão da Nova na conclusão | |
| Envio das fotos com o app fechado | Limite do iPhone: o webapp só envia com o app aberto |
| Registro do trajeto com o app em segundo plano | Limite do iPhone: só registra com o app aberto |

### Falta no Android (existe no iPhone)

| Função | Observação |
| --- | --- |
| Selo de ENTRADA e SAÍDA em cor cheia (verde e vermelho vivos, letra branca) | Feito no iPhone em 06/12; no Android o selo ainda usa a cor suave |
| Lembrar o aplicativo de mapa dentro do app | No Android a escolha e o "sempre" são do próprio sistema (apk 223) |
| Miniaturas das fotos da entrada à vista no item da saída | Feito no iPhone em 06/12; a conferir como o Android mostra |
| Mensagem que diferencia falta de internet de recusa do servidor ao baixar a entrada | A conferir no Android |

### Equivalentes, com diferença de forma

| Função | Android | iPhone |
| --- | --- | --- |
| Escolha do mapa (Waze, Google Maps) | Seletor do Android | Folha com Waze, Google Maps e Mapas |
| Puxar a entrada indicada pelo painel | Cartão "Usar esta" | Baixa ao iniciar; cartão "Usar esta" se abrir vazia |
| Arrastar para o lado para trocar de item | Sim | Sim (06/12) |
| Ditar enquanto fotografa | Sim | Sim |
| Descrever tudo com a Nova | Sim | Sim |
| Entrada nunca leva reparo no texto do item (14/12): o defeito fica, a ordem de reparo sai; a sugestão de reparos continua anexa à vistoria | Sim, no app Android do repositório renova-vistoria (apk) | Sim (porte em `iphone-ios/src/dominio/semReparoEntrada.ts`, mesma regra do Android) |
| Subida de fotos mais rápida (14/12): iPhone com 7 envios ao mesmo tempo (4 com vídeo); Android 6 no Wi-Fi e 4 nos dados | Sim (renova-vistoria) | Sim |
| Imobiliária no cartão da agenda (11/12): linha própria abaixo do cabeçalho, com o nome inteiro (ícone só no Android), que quebra em vez de cortar | Sim | Sim |
| Avisos de vistoria nova | Notificação local | Notificação do servidor (push) |
| Vídeo: pausar, continuar e descartar durante a gravação; Próximo/Pronto/Foto terminam e guardam na hora (08/12) | Sim (trava de parada dupla e prazo de 12 s: reinicia a câmera) | Sim |

### Em andamento (11/12/2026): pacote de velocidade e telas

Entrou nos dois apps (11/12/2026). Falta publicar: portal para o iPhone e APK novo para o Android, ambos com aprovação do Tiago:

| Mudança | iPhone | Android |
| --- | --- | --- |
| Envio: 1ª foto sai na hora, dados a cada 15 s, backoff curto, 3 envios com câmera aberta | Feito | Feito (branch `claude/imobiliaria-cartao-agenda`); falta APK |
| Envio: gravação das fotos em lote (cai para individual se falhar) | Feito | Feito; falta APK |
| Envio: miniatura e versão da IA junto com a foto | Já era assim | Feito; falta APK |
| Resumo de sincronização por aparelho (`app_sync_estado`, ver `docs/SYNC_ESTADO.md` quando o Android entrar; depende da tabela no servidor) | Feito | Feito; falta APK |
| Telas: botões do item sem corte, avisos acima da barra, barra inferior em pílula, cartão azul com "Ver mais", Geral sem texto repetido, chips com degradê, agenda mais baixa, Saiba mais na localização | Feito | Feito; falta APK |
| Contador de desempenho e de erros (tela "Envio para a nuvem": velocidade, tempo por foto, fotos, falhas, últimos erros, copiar resumo) | Feito (Perfil > Desempenho do envio) | Feito; falta APK |
| "Cancelar vistoria" no cartão da agenda | Não existe no webapp do iPhone | Existe |

### 11/12/2026: pedido do escritório reenvia o resumo da vistoria (caso Rio das Pedras)

O celular do vistoriador mandou 154 fotos, mas o resumo da vistoria (itens, textos, lista de fotos) parou de subir; o servidor ficou com as fotos soltas e a revisão mostrou "Sem fotos". No Android o envio do resumo tinha prazo de 30 s (as fotos, 3 min); o iPhone não tinha esse prazo.

| Onde | O que mudou | Para publicar |
| --- | --- | --- |
| iPhone (`iphone-ios/src/servidor.ts`) | No pedido do painel ("Forçar envio" e "Puxar vistoria completa"), o resumo sobe de novo uma vez por pedido, mesmo igual ao que o aparelho acha que já enviou, antes de dar o pedido por feito | Portal (prévia no Painel-Renova_2027) |
| Android | Prazo do resumo de 2 min e reenvio imediato do que falhou quando as fotos sobem: feito no `renova-vistoria` (`app/lib/dados/fila_envio.dart`, `sincronizacao.dart`), de onde sai o apk | apk 229 |
| Servidor | Trava que põe cada foto confirmada na lista da vistoria e funções do botão "Puxar vistoria completa" | já aplicado |

### 12/12/2026: iPhone com as regras de estrutura e o aviso "a avaliar"
- `iphone-ios/public/dominio.js` recompilado a partir do Dart do apk 229 (release `dominio-web-8` do renova-vistoria): traz as regras de dano estrutural (PRs 16 e 17) e `avaliarFissura` (PR 18).
- `iphone-ios/src/Item.tsx`: aviso "A avaliar: fissura em alvenaria" quando a classificação ainda não foi escolhida, igual ao Android.
- Falta publicar: apk 229 no Android (aprovação do Tiago); iPhone vai para o portal nesta entrega.

### 12/12/2026: nunca duas vistorias para a mesma agenda
- Android (`banco.criarVistoria` com trava por agenda + `_iniciar` ignora toque repetido) e iPhone (`App.tsx`, `iniciar` guarda a criação em andamento). Motivo: Eduardo gerou 16 vistorias da mesma agenda em 7 minutos.
- Falta: trava no servidor (SQL, aguarda "pode aplicar"); apk novo e portal do iPhone nesta entrega.

### Miniaturas sem corte (26/12/2026)

| Mudança | Android | iPhone |
| --- | --- | --- |
| Miniatura da foto no formato dela (altura fixa, largura pela proporção), sem o corte quadrado. A foto guardada nunca foi cortada | Feito (lista do item, lista da vistoria, fotos iguais, fotos da entrada; na grade de fotos a foto fica inteira no quadrado) | Feito (`.mini`, `.mini-ent`) |
| Falta | APK novo e teste em aparelho | Publicar o portal, com o "pode publicar" |

### Entrada × saída com data e cortina (27/12/2026)

| Mudança | Android | iPhone |
| --- | --- | --- |
| Selos da comparação com a data da foto (nome e contador em cima, data embaixo), ENTRADA em verde e SAÍDA em vermelho | Feito (`comparar_fotos_page.dart`) | Feito (`Item.tsx`); a data da entrada vem do snapshot (`entrada_fotos_em`); registro antigo, sem data, mostra o selo sem ela |
| Modo cortina (linha arrastável; entrada à esquerda e saída à direita), com botão para alternar; cada selo fica na camada da própria foto e some quando a foto sai toda para o lado; a tela lado a lado continua como padrão | Feito | Feito |
| Testes de uso | `test/comparar_cortina_test.dart` (3 cenários) | 3 cenários no app real, com e sem data (fora do repositório) |
| Falta | APK novo e teste em aparelho | Publicar o portal, com o "pode publicar" |

### A conferir tela a tela

Câmera em tela cheia, tema escuro, tamanho de letra e alto contraste, tela de envio com "Enviar agora", edição de foto (marcar, desenhar, girar, apagar).

## 16/12/2026 — a saída segue a estrutura da entrada (regra do Tiago)

O vistoriador não inventa, não renomeia e não apaga item da entrada. Vale para a saída com entrada do sistema ou com a entrada enviada em arquivo (ZIP + JSON + PDF), nova e em andamento.

| Função | Android | iPhone |
| --- | --- | --- |
| Montar a saída pelo índice da entrada do agendamento (mesmos ambientes, itens, subitens, nomes, ordem, texto e fotos) | `lib/dados/estrutura_entrada.dart` (`EstruturaEntrada.aplicar`), chamado ao abrir a saída; as fotos seguem pelo `EntradaZip.ligar` | `iphone-ios/src/estruturaEntrada.ts` (`montarDoIndice`), ao iniciar e ao abrir a saída |
| Saída já começada: ligar cada item ao da entrada sem apagar nada; o que não tem par fica como está e aparece como sem correspondência | `_adaptar` (aviso ao abrir) | `adaptarEmAndamento` + cartão "Sem correspondência na entrada" (com "É ambiente novo") |
| Item da entrada: não renomeia, não reordena, não apaga, não ganha subitem | Menus escondidos e trava no banco (`EstruturaTravada`) | Menus escondidos (`itemDaEntrada`) |
| Ambiente da entrada: não renomeia, não reordena, não duplica, não apaga, não ganha item | Idem (`ambienteDaEntrada`) | Idem |
| Ambiente novo, só para descrever alteração: nasce marcado (`extra`), sem reparo nem classificação | Coluna `extra` no banco local (v15); `salvarItem` zera reparo | Campo `extra` no ambiente; bloco de reparo escondido |
| Casamento por nome (sinônimos, número sem zero, plural, posição) | `fichasDaEstrutura`, `casarAmbientesDoIndice`, `casarItensDoIndice` | `fichasDoNome`, `casarAmbientes`, `casarItens` |

Situação: o iPhone foi conferido (`tsc`, build e teste com dados simulados). O Android foi analisado, testado (inclui `test/estrutura_entrada_test.dart`) e compilado na nuvem pelo workflow `.github/workflows/apk.yml` (execução 49847957544, APK no artefato `renova-vistoria-apk`). Falta conferir no aparelho. O campo `extra` do ambiente vai no snapshot; o painel (`snapshot.ts`) ainda precisa passar a lê-lo.
Diferença conhecida: no Android o seletor de origem ("Ler laudo em PDF" / "Começar sem entrada") ainda aparece até o índice da entrada chegar com internet.

## Entrega de 17/12/2026: travas de início e vistoria única por agendamento

| Função | Android | iPhone |
| --- | --- | --- |
| Trava de GPS ao iniciar (a até 150 m do endereço; a equipe libera; vistoriador pode avisar a equipe) | Sim: `lib/dominio/geofence.dart` (`verificarInicio`) e `lib/telas/trava_inicio.dart` | Sim: `iphone-ios/src/servidor.ts` (`conferirInicio`) e diálogo em `App.tsx` |
| Foto de cada medidor (ou da comprovação de que não há leitura) antes dos ambientes, por vistoriador | Sim: `faltasInicioMedidores` em `modelos.dart` e etapa de medidores | Sim: aba Ambientes bloqueada em `App.tsx` |
| Regras por vistoriador (painel › Ajustes › Início da vistoria) | Lidas por `PainelRemoto.atualizarRegrasInicio` | Lidas por `regrasInicio()` |
| Teto de fotos escondidas por repetidas (no máximo metade das fotos do item) e foto de defeito nunca agrupada | Sim (`repetidas.dart` + `banco.agruparRepetida`) | Sim (`qualidade.ts › gruposRepetidas`) |
| Backup dos dados da vistoria (JSON, 60 dias) antes de ela sair do celular; sem backup gravado a vistoria fica | Sim (`LimpezaLocal.guardarBackup`) | Não cabe: o app do iPhone não guarda fotos em disco próprio, tudo fica no servidor; registrar a limpeza equivalente quando o envio em segundo plano do iPhone entrar |
| Com "só Wi-Fi", fotos de vistoria concluída há 15 min ou mais sobem pelo 4G | Sim (`fotosPodemSubir`) | Não cabe: o iPhone não tem a opção "só Wi-Fi" |
| Mais fotos por vez no envio (a foto média tem ~380 KB) | Sim: 10 no Wi-Fi e 8 no 4G, reduz sozinho com quedas (`enviosSimultaneos`) | Sim: 12 envios paralelos (`servidor.ts`), 4 se houver vídeo |
| Nunca duas vistorias para o mesmo agendamento (toque repetido) | Sim (`_iniciando` em `agenda_painel_view.dart`) | Já existia (`criando` em `App.tsx`) |
| Medidores em 3 botões (Energia, Água, Gás) com "N de 3 prontos"; só o medidor escolhido fica aberto | Sim (`_quadroMedidores`, `_medidorAberto` em `vistoria_geral.dart`) | Sim (`quadro-med`, `medSel` em `App.tsx`) |
| Envio da vistoria em destaque dentro de Finalizar: barra, "X de Y" e frase clara (tudo enviado, falha sem perda) | Sim (`ProgressoEnvio` em `nuvem_widgets.dart`) | Sim (`EnvioLinha` em `App.tsx`) |
| Modo escuro revisado: peças brancas ou azul-marinho sobre fundo escuro (botões de medidor, faixa da Nova, links, avisos) | Sim (`agenda_page.dart`, `nuvem_widgets.dart`; a paleta escura já existia em `tema.dart`) | Sim (bloco "Revisão do modo escuro" em `estilo.css`) |
| Ícone novo do app (quatro prédios em branco e azul-claro sobre marinho) | Sim (`mipmap-*` do Android) | Sim (`public/icon-*.png`, `apple-touch-icon`) |
| Chaves como último passo da aba Ambientes, fora dos medidores | Sim (`vistoria_ambientes.dart`) | Sim (`App.tsx`, aba Ambientes) |

- No iPhone a regra do GPS e do medidor está escrita em TypeScript, e não na ponte `tool/dominio_web.dart`, porque o ambiente de desenvolvimento não tinha Dart para recompilar `dominio.js`. Quando houver, mover para a ponte.
- Imóvel sem coordenadas não trava (as duas plataformas).
- Falta publicar: apk novo (Android) e portal (iPhone), cada um com aprovação do Tiago.

### 19/12/2026: visita frustrada junto dos medidores e erros de foto

Conferência de parâmetros: foto preta, vazia, tremida e repetida têm os mesmos limites nos dois apps (`foto_preta.dart` e `tremida.dart` contra `qualidade.ts`). O ditado enquanto fotografa existe nos dois e abre ligado nos próximos itens (no iPhone, ramo `iphone-ditado-sempre-na-camera`).

| Mudança | Android | iPhone |
| --- | --- | --- |
| Visita frustrada junto dos medidores (aba Geral) e no topo dos Ambientes; o cartão só some quando a vistoria já começou por dentro. Foto de medidor ou de chaves não esconde mais o cartão (regra de 07/12) | Feito (`vistoria_geral.dart`, `vistoria_ambientes.dart`). Com foto de medidor, a vistoria vazia fica no celular (nunca perde foto) e o "desfazer" da frustrada a reaproveita | Já era assim; só o texto do cartão ("antes de começar a vistoria por dentro") |
| Foto vazia recusada também pela "Câmera do iPhone" (12 MP) e pela galeria | Já recusava em todos os caminhos | Feito (`Camera.tsx`) |
| Foto vazia no envio do iPhone ("No content provided": 4.414 tentativas em 31 vistorias, 07 a 18/12). Solução em camadas: (1) foto e miniatura guardadas como bytes no banco do aparelho, não como arquivo à parte; (2) na hora de tirar, grava e lê de volta conferindo o hash, até 3 vezes, senão pede para tirar de novo ainda no imóvel; (3) segunda cópia no Cache Storage até a foto subir; (4) antes de subir, confere o hash e, se estragou, volta da cópia; (5) sobe como bytes puros (não multipart) e confere o tamanho no servidor; (6) ao abrir o app e ao voltar à tela, confere as fotos pendentes e avisa qual estragou; (7) último recurso: miniatura, nunca repetir para sempre | Não aparece no Android (sem erro de foto nos últimos 14 dias; arquivos em disco, não no banco do navegador) | Feito (`banco.ts`, `comum.tsx`, `servidor.ts`, `App.tsx`) |

Falta publicar: apk novo no Android e portal no iPhone, ambos com aprovação do Tiago. Não há Flutter neste ambiente: o Dart foi alterado sem compilar; o CI do apk compila.

### 19/12/2026: Android com as mesmas proteções contra foto vazia

O Android já conferia o envio por tamanho, hash e MD5 no servidor (`rv_app_fotos_conferir`), e em 14 dias o armazenamento não recebeu nenhuma foto vazia (0 de 76.851). Faltavam dois furos, fechados agora:

| Mudança | Android | iPhone |
| --- | --- | --- |
| Gravação: foto vinda vazia da câmera é recusada; o arquivo gravado precisa ter o tamanho dos bytes (grava de novo uma vez; senão pede para tirar de novo) | Feito (`cofre_fotos.dart`) | Equivalente: grava, lê de volta e compara o hash (`comum.tsx`) |
| Envio: arquivo existente com 0 byte não sobe mais como se fosse a foto; sobe a miniatura e avisa o painel, ou pede para tirar de novo | Feito (`sincronizacao.dart`) | Equivalente (`servidor.ts`) |

Servidor (aplicado em 19/12/2026, `renova-backend/supabase/sql/fotos_conferencia_vazia.sql`): `rv_app_fotos_conferir` agora recusa `bytes = 0` e arquivo vazio, e confere o tamanho também quando o MD5 não vem (caso do iPhone).


## 19/12/2026: medidor não sobe a tela
- Android: ao tocar em Energia, Água ou Gás, a tela vai direto ao cartão do medidor (antes subia ao topo e depois descia). Ao tocar no botão do medidor a tela fica travada, sem rolar; só pendência rola até o cartão. `lib/telas/vistoria_concluir.dart`, `_irAoMedidor`.
- iPhone: não tem rolagem automática ao escolher o medidor (conferido em `iphone-ios/src`); nada a mudar.

## 19/12/2026: trava de 2 s nas repetidas e zoom nas fotos da entrada
- Repetidas: só é repetida a foto tirada a MENOS de 2 segundos da outra (antes, até 3 minutos). Com 2 s ou mais, nunca se agrupa nem se esconde. Android `lib/dominio/repetidas.dart` (+ teste); iPhone `iphone-ios/src/qualidade.ts`.
- Zoom na comparação entrada × saída: botão de lupa (1× a 4×) e pinça. Android `lib/telas/comparar_fotos_page.dart`; iPhone `ImgZoom` em `iphone-ios/src/Item.tsx` (botões − 1× +, a foto rola dentro da área).
- Fotos já agrupadas antes como repetidas continuam como estão; só valem para fotos novas.

## 19/12/2026: câmera do celular (0,6× no Xiaomi): descrever por voz e apagar da galeria
- Só Android. O iPhone não tem a câmera do sistema como desvio (a câmera do app já dá o 0,6×), então não há o que fazer lá.
- Voz: ao sair para a câmera do celular, o ditado (se estiver ligado na câmera do app) segue ouvindo; o serviço da bolha passa a ser também do tipo microfone (`RetornoCameraService`). O texto entra no fim da descrição do item. Para quando o Renova volta à frente.
- Apagar da galeria: nova liberação "Apagar as fotos da galeria" (Gerenciar mídia, Android 12+) na tela Preparar o celular; com ela o Renova apaga a cópia sem pedir confirmação (`apagarMidias` no `MainActivity`). Sem ela, segue pela confirmação do sistema, como antes.
## 19/12/2026: iPhone com a tela travada contra zoom
- iPhone: o app não entra mais em zoom por pinça nem por duplo toque (viewport travado, gestos bloqueados, `touch-action: manipulation`). O zoom das fotos da entrada e da saída é só pelos botões − e +, com o controle fixo no alto de cada foto.
- Android: o app já não tem zoom de tela; nada a mudar.

## 19/12/2026: zoom e arrasto nas fotos da entrada × saída
- Nos dois apps: zoom por pinça e pelos botões, e a foto ampliada se arrasta para qualquer lado (comparar ângulos). Só a foto se mexe; a tela do app continua travada.
- iPhone: `ImgZoom` em `iphone-ios/src/Item.tsx` (gestos próprios, sem o zoom do navegador). Android: `lib/telas/comparar_fotos_page.dart` (com a foto ampliada, o deslizar entre fotos para e o dedo arrasta a foto).

## 20/12/2026: fotos fora da galeria, microfone em qualquer tela, cartões simplificados e falhas de campo

| Mudança | Android | iPhone |
| --- | --- | --- |
| Fotos da câmera do celular 100% fora da galeria (hora de saída no disco, três passadas na volta, só a pasta da câmera, foto preta/com mão guardada escondida fora do laudo, varredura ao abrir e ao voltar ao app, inclusive vistorias antigas, só com o SHA-256 do cofre conferido) | Feito (`lib/dados/galeria_camera.dart`, `lib/dominio/galeria_camera.dart` + teste, `importador_galeria.dart`, `MainActivity.fichasDaGaleria`) | Não cabe: o webapp não tem acesso para apagar fotos da Fototeca, e a câmera do app grava só dentro do app (não vai para a galeria). A "Câmera do iPhone" (12 MP) entrega a foto ao app pelo seletor do Safari; se o iPhone guardar uma cópia na Fototeca, só o vistoriador pode apagar |
| Microfone do app inteiro: segue na troca de tela, para só com 5 s de silêncio e volta sozinho na próxima foto | Feito (`lib/dados/ditado_app.dart`, regra em `lib/dominio/regra_ditado.dart` + teste) | Feito (`iphone-ios/src/ditadoApp.ts`), com o reconhecimento do Safari religado em laço dentro dos 5 s |
| Microfone com a câmera do celular na frente (plano B: o Renova grava o áudio e o reconhecedor do aparelho transcreve no celular) | Feito no Android 13+ (`DitadoNativo.kt` no serviço "Voltar ao Renova"); Android 12 ou anterior segue com o reconhecedor do Google | Não cabe: com a "Câmera do iPhone" (12 MP) aberta o iOS tira o microfone do Safari. O ditado desliga ao abrir essa câmera e liga sozinho quando a foto volta ao app |
| Cartões de vistoria: horário grande sem caixa fixa (inclusive "Manhã"/"Tarde"), tipo na cor do tipo e imobiliária em destaque; endereço abaixo; Mapa e Iniciar à vista; o resto em "Ver mais" | Feito (Agenda, Início e cartão de aceite: `cartao_vistoria.dart`) | Feito (`CartaoAgenda` e `LinhaLocal` em `App.tsx`). Corrigido também: "Manhã"/"Tarde" sumiam do cartão e davam aviso falso de "mesmo horário" |
| Envio em segundo plano com os plugins registrados | Feito (`sincronizacao.dart`) | Não se aplica (o iPhone só envia com o app aberto) |
| Envio das fotos: 3 ao mesmo tempo, foto principal com nova tentativa (1 s e 3 s) e miniatura/versão da IA depois | Não se aplica (o Android já sobe em fila própria, com conferência no servidor) | Feito (`servidor.ts`): eram 12 ao mesmo tempo, com "No content provided", "Load failed" e "Too many connections" |
| Medidas de campo guardadas no aparelho até subir (foto_perdida, foto_subiu_miniatura etc. não se perdem mais) | Equivalente: telemetria de galeria e ditado em `app_erros` (origem "telemetria"), agregada | Feito (`medidor.ts`, versão v31) |
| Banco do aparelho sem resposta: três tentativas com espera | Não se aplica | Feito (`banco.ts`) |
| Câmera: NotAllowedError ao voltar do segundo plano tenta de novo antes de avisar | Equivalente: solta sem erro a câmera que não chegou a abrir (`releaseFlutterSurfaceTexture`) | Feito (`Camera.tsx`) |
| Vídeo do app de câmera do celular | Não importado: o app não declara a permissão de vídeos do Android 13+ (pergunta pendente ao Tiago) | Não se aplica |
| Envio da foto espera o app voltar para a frente; tentativa interrompida pelo iPhone (câmera de 12 MP, tela apagada) não conta como falha | Não se aplica (o Android envia em segundo plano) | Feito (`servidor.ts`, evento `foto_envio_interrompido`) |
| Varredura da galeria com conferência (correção do conferente): só apaga se o item da galeria tiver o mesmo id, tamanho em bytes, data (criação e tomada) e nome gravados na importação, e estiver na pasta da câmera (mesmo filtro da importação; print e mensageiro nunca saem). Foto antiga, importada antes da ficha, fica na galeria ("sem_conferencia" na telemetria); ficha diferente conta em "nao_conferidas" | Feito (`decidirVarredura` em `lib/dominio/galeria_camera.dart` + teste, tabela local `galeria_ficha` no banco do aparelho, versão 16, `MainActivity.fichasDaGaleria`) | Não cabe: o iPhone não apaga fotos da Fototeca (ver linha acima) |
| Folga antes da saída para a câmera do celular passa de 2 min para 1 min (60 s), decisão do Tiago: foto tirada mais de 1 min antes de sair do Renova (ex.: foto pessoal) nunca entra na vistoria nem sai da galeria. Telemetria `volta_camera` e `recuperacao` passam a trazer `folga=60s` | Feito (`folgaAntesDaSaida` em `lib/dominio/galeria_camera.dart` + teste) | Não cabe: o iPhone não importa da Fototeca por janela de horário nem apaga de lá; a foto da "Câmera do iPhone" entra só quando o vistoriador a entrega pelo seletor |
| Número do build = execução do CI + 300 (passa do 234, maior versão já na loja e nos aparelhos); o mesmo número vai no versionCode do AAB e do APK e no VERSAO (apk-N) que a versão mínima compara. `app_versao_minima` continua 0 | Feito (`.github/workflows/apk.yml`, passo "Número do build" e conferência do versionCode) | Não se aplica: o iPhone é webapp publicado pelo portal, com a versão própria (`medidor.ts`) |
| Ícone novo: logo da Renova branco sobre azul-marinho #0F1F36, com o logo inteiro dentro da área segura; nome sob o ícone "Renova Vistoria" | Feito: ícone adaptativo (fundo `@color/ic_icone_fundo`, frente `ic_launcher_foreground` em todas as densidades), ícone temático do Android 13+ (`monochrome`) e ícone antigo (Android 7 ou anterior); `android:label` já era "Renova Vistoria". A tela de abertura não mudou | Feito: `icon-180/192/512.png` (quadrado cheio, o iOS arredonda), nome "Renova Vistoria" no `manifest.webmanifest`, `apple-mobile-web-app-title` e `<title>` (ícones com `?v=4`). Quem já tem o atalho na tela inicial do iPhone precisa remover e adicionar de novo para ver o nome e o ícone novos |
| Telemetria do microfone (religou na foto, parou por silêncio, reaberturas do reconhecimento) | Feito (`ditado_app.dart`, `app_erros` origem "telemetria") | Feito (`ditadoApp.ts`, `rv_app_desempenho`) |

Observação sobre "No content provided" no iPhone (levantamento de 20/12/2026 em `rv_app_desempenho`, sem dado pessoal): as 4.414 ocorrências de 07 a 18/12 vieram de um único aparelho, com as mesmas fotos tentadas de novo a cada rodada (a versão anterior a 19/12 não marcava a foto como ruim). Depois da publicação de 19/12 não houve mais uso do iPhone até esta entrega, então a correção ainda não foi vista em campo. A prova vem pelos eventos `foto_nova_tentativa`, `foto_envio_interrompido`, `foto_arquivo_ruim` e `foto_subiu_miniatura` da versão v31.

Falta publicar (20/12/2026): Android, APK/AAB novo para a loja a partir da branch `app-forca-maxima` (build do CI, número = execução + 300); iPhone, portal (`gestao/iphone/` gerado na branch `iphone-forca-maxima` do Painel-Renova_2027; gerar de novo a partir desta branch para levar o ícone e o nome novos). Nome da ficha na Google Play (Play Console, feito pelo Tiago): "Renova Vistoria app". Versão mínima não foi alterada.

## 20/12/2026: câmera com o sensor inteiro, foto direta e aviso da 0,5 (pedido do Tiago, Samsung A17)

"Quero que o app use 100% da qualidade e das configurações da câmera e fique foto direta sempre, sem perguntar se tá OK." Ajuste do mesmo dia (21:02): a foto guardada volta a ser leve (1600 px, JPEG 80), mas sem corte; a ideia de guardar/enviar o arquivo cheio (3 a 6 MB) e a de enviar em duas etapas foram descartadas.

| Função | Android | iPhone |
| --- | --- | --- |
| Captura com o sensor inteiro (4:3, campo inteiro), em todo nível de celular e em toda lente | `presetCaptura()` = `ResolutionPreset.max`, a única predefinição do plugin em 4:3 (ultraHigh/veryHigh são 16:9 e cortavam o sensor); a foto grande é só a matéria-prima, reduzida na hora pelo compressor nativo | Já pedia 4032×3024 (4:3) ao navegador; sem mudança na captura |
| Visor = enquadramento exato da foto (nada cortado; faixas pretas onde sobra tela) | `_previa()` com `AspectRatio` da prévia real (`lib/telas/visor_camera.dart`); foco descontando as faixas; estabilização da prévia desligada nas fotos | `.cam-video { object-fit: contain }` (antes `cover`) |
| Foto guardada e enviada: leve, sem corte (decisão final do Tiago, 20/12/2026 21:02: "como estava antes mas sem cortar a foto. Leve o suficiente sem perder qualidade") | `processarFoto` + `perfilFoto`: lado menor 1600 px, JPEG 80, na proporção do sensor (1600×2133 em 4:3, cerca de 350 a 450 KB), igual em TODOS os níveis (o médio/lento não cai mais para 1080 px/JPEG 77, que deixava a foto fraca no A17). Envio único, como antes | `Camera.tsx`: quadro inteiro reduzido para o lado menor de 1600 px, JPEG 0,8 (`LADO_MENOR`, `QUALIDADE`); foto da galeria/12 MP no mesmo padrão |
| Foto direta: nenhuma tela ou pergunta depois do disparo; preta/vazia/mão/tremida entram com aviso curto e sinal ao revisor (`rv_app_desempenho`, tipo `foto_alerta`) | Câmera do app e ponte da câmera do celular (`lib/dominio/alerta_foto.dart`); saíram os diálogos "Tirar de novo" e "Manter assim mesmo" | `Camera.tsx`: saiu o diálogo "Foto tremida de novo"; preta/vazia/tremida guardadas com aviso |
| Aviso quando o aparelho não libera a 0,5 | "Este celular não libera a lente 0,5 para outros apps. Para grande-angular, use o botão Câmera do celular: as fotos entram sozinhas na vistoria." (uma vez por abertura do app; chip "Celular" no seletor de lentes) | "Este iPhone não libera a lente 0,5 para o app. Para grande-angular, use o modo 12 MP…" (iPhone sem ultra-angular, ex.: SE/XR) |
| Telemetria de lentes por modelo (`camera_lentes`: zoom mínimo/máximo, câmeras traseiras, libera 0,5) | Novo: `lib/dados/telemetria.dart` envia para `rv_app_desempenho_registrar` (o Android não mandava nada para essa tabela) | Novo evento `camera_lentes` no medidor que já existia |

Diferença que fica: a galeria do Android continua guardando a foto preta/com mão ESCONDIDA (regra de 20/12 da importação da galeria), porque ela não passa pela câmera do app.
Vídeo segue em 720p 16:9 compactado nos dois (decisão de 30/10/2026, egress); o visor do vídeo mostra o quadro 16:9 inteiro.
Falta: o painel mostrar o `foto_alerta` ao revisor (hoje só fica registrado em `rv_app_desempenho`). Publicar: APK novo (Android) e portal (iPhone), com o "pode publicar" do Tiago.

## 20/12/2026 (22h): câmera do celular (0,6×) não abria e pedia a permissão das fotos sem parar
Defeito em produção nas versões 331 e 336 (Xiaomi do Tiago): ao tocar no 0,6× o app abria as configurações pedindo a permissão das fotos, com tudo já permitido.
Causa: o app pedia fotos E vídeos ao plugin da galeria (o padrão dele), mas o manifesto só declara a permissão de fotos (os vídeos ficam como estão, decisão do Tiago). Sem a de vídeo, o plugin nunca responde "autorizado": no Android 14+ responde "limitado" e no Android 13 "negado". Desde a 331, "limitado" conta como sem acesso, então o app mandava às configurações toda vez.

| Função | Android | iPhone |
| --- | --- | --- |
| Acesso às fotos para a câmera do celular: pede e consulta só IMAGENS; a permissão das fotos concedida no Android é a fonte da verdade e a câmera do celular abre sempre que ela estiver concedida | Feito (`lib/dominio/acesso_fotos.dart` + teste, `importador_galeria.dart`, `galeria_camera.dart`, `fotos_item_page.dart`). `READ_MEDIA_VIDEO` segue fora do manifesto | Não cabe: o iPhone não usa a câmera do sistema como desvio nem lê a Fototeca (a câmera do app já dá o 0,6×) |
| "Só algumas fotos" de verdade (Android 14+) segue sem acesso total, com o aviso 'Escolha "Permitir todas" em Fotos e vídeos' | Feito | Não cabe |
| Se a conferência da permissão falhar, a câmera do celular abre mesmo assim, com aviso de que as fotos podem precisar ser importadas depois (sem laço de configurações) | Feito | Não cabe |
| Recuperação das fotos depois de o celular fechar o Renova: também consulta só imagens (no Android 13 nunca rodava) | Feito (`GaleriaCamera.recuperarPendente`) | Não cabe |

Falta: publicar o APK novo (Android), com o "pode publicar" do Tiago. Nada a publicar no portal.

## 21/12/2026: o 0,6× ainda abria "Informações do app" (versão 339) — duas causas, as duas corrigidas
Produção parada às 07h48, com as vistorias começando às 8h30. Tiago: "Mesmo erro. Retorne para a versão que
isso funcionava e valide o que deu errado. Não faz sentido isso acontecer." / "Tá tudo permitido" / "E não
vai" / "Ele abre toda hora essa tela."

**Causa 1 — "Selecionar fotos" do Android 14+.** O manifesto declara `READ_MEDIA_IMAGES` **e**
`READ_MEDIA_VISUAL_USER_SELECTED` (linhas 20-21). Com as duas declaradas, o Android 14+ oferece
"Selecionar fotos"; nesse modo ele concede SÓ `READ_MEDIA_VISUAL_USER_SELECTED` e **nega**
`READ_MEDIA_IMAGES`. O `MainActivity.permissaoDasFotos()` só lia `READ_MEDIA_IMAGES`, então
`estadoLiberacoes()['fotos']` vinha `false` mesmo com o vistoriador vendo a permissão concedida. Lido no
código do plugin da versão do `pubspec.lock` (photo_manager 3.12.0, `PermissionDelegate34.getAuthValue` e
`PhotoManagerPlugin.handlePermissionMethod`): pedindo só imagens nesse modo, o plugin responde **limitado**
(tanto em `getPermissionState` quanto em `requestPermissionExtend`, que devolve o mesmo `getAuthValue`), e
`requestPermission` nem chega a mostrar a pergunta do sistema (`hasRequestedVisualPermissions` já dá
"concedida" com a de seleção). A correção de 20/12 (b765b28) trocou a checagem mas manteve o bloqueio:
nativa `false` → parcial → `mandaParaConfiguracoes` → `PhotoManager.openSetting()` — a tela do print.

**Causa 2 — a oferta da bolha engolia o toque.** Depois da checagem vinha o diálogo "Voltar rápido da
câmera": em "Liberar" o app chamava `RetornoCamera.pedirPermissao()` e dava `return`, **sem abrir a
câmera**. E a recusa ficava num campo de tela, então a pergunta voltava a cada item. Em Xiaomi/MIUI o
`Settings.canDrawOverlays()` costuma continuar `false` mesmo com as "janelas flutuantes" ligadas na
interface da Xiaomi (é permissão própria do MIUI), então `temPermissao()` nunca ficava verdadeiro: a
pergunta não tinha fim e a câmera não abria nunca — "ele abre toda hora essa tela".

| Função | Android | iPhone |
| --- | --- | --- |
| O 0,6× / "Celular" **nunca bloqueia e nunca abre configurações antes da câmera**: a câmera do celular abre em total, parcial, desconhecido e também em negado (aí pede a permissão UMA vez antes e abre mesmo se recusada). Qualquer erro no caminho não impede a abertura | Feito (`abreCameraDoCelular` sempre verdadeiro e `pedePermissaoAntes` em `lib/dominio/acesso_fotos.dart` + teste; `_abrirCameraDoCelular` em `fotos_item_page.dart`). `mandaParaConfiguracoes` saiu do código | Não cabe: o iPhone não usa a câmera do sistema como desvio nem lê a Fototeca (a câmera do app já dá o 0,6×) |
| O aviso é DEPOIS e só quando houve problema de verdade: voltou sem nenhuma foto nova E o acesso é parcial/negado. Aviso FIXO no item (não snackbar), com "Abrir permissões" e "Importar da galeria" | Feito (`avisoDepoisDaCamera` + teste, `_AvisoAcessoFotos` e `_conferirDepoisDaCamera`) | Não cabe |
| "Importar da galeria" em "Selecionar fotos": abre a folha do sistema (`PhotoManager.presentLimited`, só imagens) para o vistoriador entregar as fotos ao Renova; elas entram pelo caminho normal, COM id da galeria, então ainda saem da galeria na varredura | Feito (`ImportadorGaleria.escolherFotosDoSistema`, `_importarDaGaleria`). Antes do Android 14 o plugin só responde nulo: fica o "Abrir permissões" | Não cabe |
| Leitura do estado real: `estadoLiberacoes()` passa a trazer `fotos_selecionadas` (`READ_MEDIA_VISUAL_USER_SELECTED`, Android 14+), sem mexer na chave `fotos` que a tela "Preparar o celular" usa | Feito (`MainActivity.fotosSelecionadas()`) | Não cabe |
| Telemetria `acesso_fotos` em `rv_app_desempenho`, na ida e na volta da câmera: `{nativa_imagens, visual_user_selected, plugin, acesso, android_sdk, modelo, importadas, momento, pode_sobrepor, ofereceu, escolha}`. Sem dado de cliente | Feito (`_anotarAcessoFotos`, `LeituraFotos.paraTelemetria`) | Não cabe (o iPhone já manda `camera_lentes` e os eventos de foto na mesma tabela) |
| A oferta da bolha nunca impede a câmera: em "Liberar" o app abre as configurações e, na volta, **abre a câmera sozinho**; "Usar sem a bolha" e fechar o diálogo seguem abrindo | Feito (`_oferecerBolha` + `didChangeAppLifecycleState`) | Não cabe (não existe bolha no iPhone) |
| A recusa da bolha vale para o app inteiro e fica guardada no aparelho (`preferencias.json`, `RetornoCamera.chaveBolhaRecusada`); no máximo UMA oferta por abertura do app; "Preparar o celular" apaga a recusa quando o vistoriador pede a bolha | Feito (`fotos_item_page.dart`, `preparar_celular_page.dart`) | Não cabe |
| Em Xiaomi/Redmi/POCO a bolha não é mais oferecida: vale direto a notificação "Voltar ao Renova" (o `canDrawOverlays` do MIUI não acompanha a liberação feita na interface da Xiaomi) | Feito (`Aparelho.ehXiaomi()` em `_oferecerBolha`) | Não cabe |

Falta: TESTE EM APARELHO (`docs/TESTE_APARELHO.md`, com o passo novo do modo "Selecionar fotos") e publicar
o APK novo (Android), com o "pode publicar" do Tiago. Nada a publicar no portal. Versão mínima
(`app_versao_minima`) não muda nesta entrega.

## 21/12/2026 (tarde): em "Selecionar fotos" a câmera abria, mas NENHUMA foto entrava (versão 340)
Telemetria do aparelho do Tiago (Xiaomi 2412DPC0AG, Android SDK 36), repetida em todas as idas e voltas da
câmera: `{"acesso":"parcial","plugin":"limitado","nativa_imagens":false,"visual_user_selected":true,
"importadas":0,"pode_sobrepor":true}` e `galeria_volta_camera: listadas=0`. Ou seja: a correção da manhã
funcionou (a câmera do celular abre e não vai mais para "Informações do app"), mas o aparelho está no modo
**"Selecionar fotos"** do Android 14+ — só `READ_MEDIA_VISUAL_USER_SELECTED` concedida, `READ_MEDIA_IMAGES`
negada — e nesse modo o app não enxerga nenhuma foto nova da câmera. Na interface da Xiaomi a permissão
aparece como concedida, então ele acredita que está tudo liberado.

**A declaração de `READ_MEDIA_VISUAL_USER_SELECTED` no manifesto NÃO foi removida — e não deve ser.** Foi
cogitado removê-la para o Android passar a oferecer só "Permitir tudo" ou "Não permitir". Conferido antes de
mexer, na documentação oficial do Android 14 ("Grant partial access to photos and videos",
`developer.android.com/about/versions/14/changes/partial-photo-video-access`) e no código do plugin da
versão do `pubspec.lock` (photo_manager 3.12.0): **não é o que acontece**. O app tem `targetSdk >= 34`
(`flutter.targetSdkVersion`) e, nessa faixa, a tabela de compatibilidade da própria documentação diz que o
"Selected Photos Access" fica **habilitado declarando ou não** a permissão; sem a declaração muda só quem
controla a experiência ("Controlled by the system (compat behaviour)"), e aí o Android **concede
`READ_MEDIA_IMAGES` temporariamente** quando o vistoriador escolhe "Selecionar fotos" (acesso de sessão, que
cai quando o app vai para segundo plano). Efeito no Renova: `decidirAcessoFotos` leria **`total`**, nenhum
aviso apareceria, o botão "Importar da galeria" sumiria, a telemetria passaria a mentir (`acesso: total` com
`importadas: 0`) e `PhotoManager.presentLimited` — que no `PermissionDelegate34` pede justamente essa
permissão — pararia de funcionar. Ficaria pior do que está. Com a permissão declarada o Android nega
`READ_MEDIA_IMAGES` e o app enxerga o estado de verdade (`parcial`), que é o que permite avisar, pedir de
novo e abrir o seletor do sistema. Há um teste que falha se alguém tirar a linha do manifesto.

| Função | Android | iPhone |
| --- | --- | --- |
| Migração de quem já está em "Selecionar fotos": na primeira abertura de cada versão, estando `parcial`, o app pede a permissão de novo (com a permissão declarada, o pedido é do app e o diálogo traz "Permitir tudo") com uma tela curta de UMA frase: "O Renova precisa ver todas as fotos para trazer as da câmera do celular para a vistoria." | Feito (`precisaPedirTodasAsFotos` e `frasePedirTodasAsFotos` em `lib/dominio/acesso_fotos.dart` + testes; `lib/telas/acesso_fotos_migracao.dart`, chamada em `PreparoNaPrimeiraVez`). Pergunta UMA vez por versão (`preferencias.json`, `fotos.pedido_tudo.<versao>`) | Não cabe: o iPhone não lê a Fototeca nem usa a câmera do sistema como desvio (a câmera do app já dá o 0,6×) |
| Se o Android não mostrar mais o diálogo (negada para sempre, resposta `bloqueada`), aí sim leva às configurações, com o caminho escrito na tela: `Permissões → Fotos e vídeos → "Permitir tudo"`. Com `negada` (ele viu o diálogo e escolheu de novo "Selecionar fotos") não arrasta ninguém para configurações | Feito (`levaAsConfiguracoes` + teste; `pedirLiberacao('fotos')` do `MainActivity` já devolvia `liberada`/`negada`/`bloqueada` por `shouldShowRequestPermissionRationale`) | Não cabe |
| Enquanto estiver `parcial`: ao voltar da câmera do celular com `importadas=0`, o app abre DIRETO o seletor do sistema (`presentLimited`, só imagens) para ele marcar as fotos novas, em vez de só avisar. O aviso fixo com "Abrir permissões" e "Importar da galeria" continua igual | Feito (`abrirSeletorNaVolta` + teste; `_conferirDepoisDaCamera` em `fotos_item_page.dart`) | Não cabe |
| Telemetria `acesso_fotos` ganha `momento: 'migracao'` com `escolha` (`permitir`, `agora_nao`, `pedido_liberada`, `pedido_negada`, `pedido_bloqueada`): dá para ver no painel quantos aparelhos estavam em "Selecionar fotos" e como terminou. Sem dado de cliente | Feito (`acesso_fotos_migracao.dart`) | Não cabe |
| Tudo da 340 continua: a câmera do celular nunca bloqueia, a bolha não engole o toque e a telemetria `acesso_fotos` da ida e da volta segue igual | Feito (nada foi tirado; testes da 340 mantidos) | Não cabe |

Falta: TESTE EM APARELHO (`docs/TESTE_APARELHO.md`, passos 9a e 9b) e publicar o APK novo (Android), com o
"pode publicar" do Tiago. Nada a publicar no portal. Versão mínima (`app_versao_minima`) não muda nesta
entrega.

Próximo passo recomendado (não feito nesta entrega, por exigir código nativo novo e teste em aparelho): usar
o **seletor de fotos do Android** (`ACTION_PICK_IMAGES`), que funciona sem permissão nenhuma, como rede de
segurança quando o acesso está negado — hoje, em `negado`, só resta o caminho das configurações.

## 21/12/2026 (10:25): rajada na câmera do app — "um clique atrás do outro sem parar"
Pedido do Tiago, palavras dele: *"Eu quero uma customização do app. Na foto principal tem ser rápido igual a
externa, um clique atrás do outro sem parar, é possível?"* Ou seja: a câmera DE DENTRO do app tem de disparar
como a câmera do celular.

O que segurava a câmera entre uma foto e outra, conferido no código:
1. **O estabilizador esperava a cada foto.** `_tocarDisparador` armava e esperava o celular firmar (até 1,2 s,
   `esperaMaximaEstabilizador`) em TODA foto — e, pior, um segundo toque enquanto esperava era simplesmente
   ignorado (`if (_armadoEm != null) return`).
2. **Um só toque ficava guardado** durante a captura (`bool _disparoPendente`): cinco toques rápidos viravam
   duas fotos.
3. **O preparo custava memória demais.** Conferido no código do plugin que está no `pubspec.lock`
   (`flutter_image_compress_common` 1.1.1, `CommonHandler.handleFile`/`compress`): o compressor decodifica com
   `inPreferredConfig = ARGB_8888` e `inSampleSize` vindo do Dart (padrão **1** = foto do sensor inteira na
   memória), e ainda aloca um SEGUNDO bitmap em `createScaledBitmap`. O app pedia DUAS compressões ao mesmo
   tempo (foto + miniatura, as duas a partir do arquivo cru) e, junto, o ML Kit da detecção de mão. Numa
   câmera de 50 MP isso é ~200 MB de bitmap × 2; numa de 12 MP, ~48 MB × 2. É o que fazia o sistema engasgar
   (e às vezes matar o app).

Conferido também, porque valia a pena saber se bastava capturar menor: em `camera_android_camerax` **0.7.6**
(a versão do `pubspec.lock`), `_getResolutionSelectorFromPreset` fixa `AspectRatio.ratio16To9` em `high`,
`veryHigh` e `ultraHigh` — todas cortam o sensor 4:3, que é justamente o que o Tiago mandou parar de fazer em
20/12. `medium` é 720×480 e `low` é 240p. Só `max` usa `highestAvailableStrategy` sem regra de proporção.
**Não existe resolução 4:3 menor que entregue lado menor ≥ 1600 px**, então a captura continua em `max` e a
economia veio toda do preparo.

| Função | Android | iPhone |
| --- | --- | --- |
| **Disparo livre:** a espera do estabilizador vale só para a PRIMEIRA foto; dentro de 2,5 s depois de uma foto (`janelaRajada`) o toque vira foto na hora. Um segundo toque enquanto a tela espera firmar também dispara na hora — nenhum toque é ignorado | Feito (`lib/dominio/rajada.dart`: `esperarFirmar`; `_tocarDisparador` em `lib/telas/camera_sequencia_page.dart`) | Não cabe do mesmo jeito: a câmera do navegador não tem estabilizador de disparo (o quadro é copiado do vídeo na hora, já sem espera). A regra está em `iphone-ios/src/dominio/rajada.ts` com os mesmos números, para não divergir |
| **Nenhum toque se perde:** os toques durante a captura viram uma fila de até 8 (`maximoDisparosGuardados`), não mais um só | Feito (`cabeMaisUmDisparo`; `int _disparosGuardados` no lugar do `bool _disparoPendente`) | Feito (`iphone-ios/src/Camera.tsx`: com a fila cheia o toque passa a ser GUARDADO em vez de recusado — antes aparecia "Gravando as fotos anteriores… Um instante." e a foto não saía) |
| **O disparo não espera o preparo:** o botão devolve o controle assim que a câmera entrega o arquivo cru. Girar, reduzir, miniatura, preta/vazia/mão, cofre e repetidas foram para uma fila em segundo plano, com no máximo 2 fotos por vez em celular rápido e 1 nos outros (`fotosEmPreparo`) | Feito (`lib/dados/fila_fotos.dart`, nova; saiu de dentro da tela da câmera) | Já era assim (fila de 2 desde 20/12); agora usa `fotosEmPreparo` para o número ser o mesmo dos dois |
| **Nunca perder foto:** o arquivo cru vai para `<app>/fotos_pendentes` com um bilhete `.json` ao lado ANTES de qualquer preparo, e só sai depois que a versão final está no cofre com o **SHA-256 conferido no disco** (`CofreFotos.integra`). App fechado no meio: `FilaFotos.retomar()` acha os bilhetes na próxima abertura e termina o serviço. Preparo que falha guarda a foto CRUA no cofre, com aviso ao vistoriador e sinal ao revisor (`foto_alerta`, motivo `crua`). A limpeza automática não mexe nessa pasta (`LimpezaLocal` só apaga dentro de `vistorias`) | Feito (`lib/dados/fila_fotos.dart` + `test/rajada_test.dart`) | Não cabe igual: no iPhone o app é uma página web e não tem pasta própria nem SHA-256 do arquivo; o que existe é a fila em memória com prazo de 25 s e aviso na tela. Fica registrado como diferença conhecida |
| **Custo de memória do preparo:** a foto do sensor é decodificada JÁ REDUZIDA (`inSampleSize` calculado por `amostragemPara`, sem deixar a foto abaixo de 1600 px), a miniatura das grades sai da foto já reduzida (some uma decodificação do sensor inteiro por foto) e o ML Kit só roda em paralelo em celular rápido | Feito (`lib/dados/processador_foto.dart`: `ladosDoJpeg`, `amostragemPara`, `amostragemDoArquivo`) | Não cabe: no iPhone o `drawImage` do canvas já reduz na própria cópia do quadro, sem abrir a foto inteira |
| **Telemetria:** `foto_gravada` passa a ter `ms_livre` (toque → botão livre, meta de 300 ms, `metaBotaoLivre`) SEPARADO de `ms` (preparo inteiro), além do `kb` que já tinha. Novos: `fotos_retomadas` e `fotos_orfas` | Feito | Feito (`ms_livre` no `anotar('foto_gravada', …)`) |
| A foto guardada continua igual: sensor inteiro 4:3, sem corte, lado menor 1600 px, JPEG 80 (`perfilFoto`). Nada de etapa de aprovação na câmera | Feito (nada mudou nisso) | Feito (nada mudou nisso) |

Falta: **TESTE EM APARELHO** (`docs/TESTE_APARELHO.md`, passos 4a e 4b — a rajada de 10 fotos e a rajada
interrompida) e publicar o APK novo (Android), com o "pode publicar" do Tiago. O iPhone tem mudança de código
(`Camera.tsx` e `dominio/rajada.ts`), então quando o Tiago liberar é preciso gerar `gestao/iphone/` e publicar
no portal — nesta entrega **não foi publicado**. Versão mínima (`app_versao_minima`) não muda.
## 21/12/2026: a vistoria só é "enviada" depois que o servidor confirma (REVIST-2026-00461)

Falha achada em produção em 21/12/2026: no agendamento `rv-17f1678d474dde706fc00869` (REVIST-2026-00461, 17/12), as
83 fotos subiram e ficaram em `app_fotos`, mas a linha da vistoria **nunca foi criada** em `app_vistorias`. Não há
chave estrangeira em `app_fotos`, então as fotos existiram sem a vistoria. No celular do vistoriador o cartão
mostrava "FINALIZADO AGUARDANDO ENVIO · Na nuvem 83/83": o app dava tudo por enviado. A vistoria sumiu da operação
em silêncio. Tiago: "Isso não pode acontecer. O sistema tem que ser à prova disso."

Causa, no código: o contador do selo contava **só fotos** (`resumirFila` somava apenas `TipoFila.foto` em
`total`/`confirmadas`) e o texto do selo (`_textoSelo`) dizia "Na nuvem X/Y" sempre que as fotos batiam, sem olhar
se a vistoria tinha subido; e o envio dos dados dava o item por confirmado **só porque o `POST` devolveu 200**, sem
nunca ler de volta a linha no servidor.

| Função | Android | iPhone |
| --- | --- | --- |
| Depois de gravar os dados, LER DE VOLTA a linha no servidor e conferir id, `snapshot_hash` e nº de fotos antes de dar a vistoria por enviada. Não bateu → erro comum (não permanente): a fila tenta de novo sozinha, para sempre | Feito: `ServidorNuvem.conferirVistoria` + `vistoriaConfere` (`lib/dados/fila_envio.dart`) e a conferência no fim de `_enviarDados` (`lib/dados/sincronizacao.dart`) | Feito: `vistoriaConfere()` em `iphone-ios/src/servidor.ts`, chamada no fim de `enviarDados` antes de gravar `enviado_hash` |
| "Na nuvem" só com a VISTORIA confirmada, nunca só com as fotos. Estado novo `dadosConfirmados`; `completo` passa a exigir os dados; selo mostra "Falta a vistoria! 83/83 fotos" em laranja e o painel de envio mostra "As fotos subiram; a VISTORIA ainda não" | Feito: `EstadoNuvem.dadosConfirmados` / `soFotosNaNuvem` e `resumirFila` (`lib/dados/sincronizacao.dart`); `_textoSelo`, `_visual` e `ProgressoEnvio` (`lib/telas/nuvem_widgets.dart`) | Não cabe igual: o iPhone não tem o selo "Na nuvem X/Y" contado por fotos; o que decide lá já era `enviado_hash` junto com as fotos confirmadas (`extras.ts`), e agora o `enviado_hash` só é gravado depois da conferência |
| Vistoria marcada como enviada por uma versão ANTIGA e que não está no servidor volta sozinha para a fila (uma vez por sessão, por vistoria; melhor esforço, sem internet tenta depois) | Feito: `MotorEnvio.reconferirEnviadas`, chamada no início de `processar` | Feito: `reconferirEnviadas()` em `servidor.ts`, chamada no início de `enviarTudo` (limpa o `enviado_hash`) |
| Cópia baixada de outro celular (`vistoria_remota`) não sobe de novo — MENOS quando tem foto tirada neste aparelho (fora de `foto_remota`): aí a vistoria está sendo trabalhada aqui e precisa subir | Feito: filtro de `enfileirarDados` (`lib/dados/sincronizacao.dart`) | Não se aplica: o iPhone não tem a tabela `vistoria_remota` (a cópia baixada vira registro próprio) |
| Dados da vistoria saírem da fila porque a vistoria não está mais no celular nunca acontece em silêncio: registra em `app_erros` | Feito (`_enviarDados`) | Não se aplica: o iPhone não remove item de fila por vistoria ausente |

Fica de fora desta entrega (dito ao Tiago): a vistoria **em equipe** sobe pela parte (`rv_equipe_enviar_parte`) e
continua confirmando pelo retorno da função, sem a leitura de volta; a junção das partes é do servidor. Conferir a
parte no servidor depois de enviar é o próximo passo nos dois apps.

Rede de segurança no servidor: o alerta "FOTOS SEM VISTORIA" (`rv_alerta_fotos_sem_vistoria`, a cada 30 min) **já
existia e já funcionou** nesta falha — avisou a equipe em 17, 18, 19 e 20/12. Falta no servidor só o caso sem
nenhuma foto: check-in de conclusão sem vistoria no servidor (proposta em `renova-backend`, não aplicada).

Falta publicar (21/12/2026): Android, APK novo (CI, Release de teste) **depois do teste em aparelho**
(`docs/TESTE_APARELHO.md`); iPhone, gerar `gestao/iphone/` no Painel-Renova_2027 e publicar o portal. Os dois
dependem do "pode publicar" do Tiago. Versão mínima não foi alterada.

## 21/12/2026: falta de rede ao renovar o acesso não é mais "Sem login."

Falha achada em produção em 21/12/2026: o vistoriador Victor viu **"Sem login."** na Agenda, com 3 vistorias para
aceitar, de manhã. No servidor a sessão dele estava viva (refresh token renovado às 09:44, conta sem banimento e sem
exclusão) e a agenda local era de 09:48. O Eduardo (apk-234) registrou o mesmo "Sem login." em `app_erros` às 18:47
do dia 20.

Causa, no código: `Sessao.tokenValido()` (`lib/dados/sessao.dart`) chamava `auth.refreshSession()` quando o token
tinha vencido e devolvia `null` para **qualquer** exceção — rede, tempo esgotado, servidor fora ou recusa do
servidor, tudo igual. Em `lib/dados/painel_remoto.dart`, token nulo virava `ErroPainel('Sem login.')`, sem
`temporario`. Como o token de acesso dura 1 hora, bastava uma hora de rede ruim em campo para a tela dizer ao
vistoriador que ele tinha perdido o acesso — e, por não ser erro temporário, a resposta de aceite **saía da fila**
em vez de esperar sinal.

| Função | Android | iPhone |
| --- | --- | --- |
| A renovação do token distingue três casos: rede/tempo esgotado, recusa do servidor (refresh token inválido, revogado ou já usado) e nenhuma sessão salva | Feito: `MotivoSemToken` e as regras puras em `lib/dominio/sessao_motivo.dart`; `Sessao.tokenOuMotivo()` e `motivoDoErroDeRefresh()` em `lib/dados/sessao.dart` (`AuthRetryableFetchException` é testado ANTES de `AuthException`, porque é um subtipo dele) | Feito: porte em `iphone-ios/src/dominio/sessaoMotivo.ts` (mesmos textos e mesmos números) + `sessaoValida()` / `sessaoOuErro()` em `src/servidor.ts` |
| Mensagens: "Sem internet para renovar o acesso. Tentando de novo." (rede, marcada como temporária), "Sua sessão expirou. Entre de novo com seu usuário e senha." (só com recusa do servidor) e "Sem login." só sem nenhuma sessão salva | Feito: `erroSemToken()` em `lib/dados/painel_remoto.dart` e o motivo em `AgendaRemota.buscar`/`buscarGeral` | Feito: classe `SemAcesso` (com `temporario` e `precisaLogin`) e a mensagem no cartão da agenda (`App.tsx`) |
| Retentativa: 3 tentativas com espera crescente (1 s e 3 s) quando falta rede; recusa do servidor não repete (é inútil e só atrasa) | Feito: laço de `tokenOuMotivo` com `tentativasDoRefresh`, `esperaDoRefresh` e `vaiTentarDeNovo` | Feito: mesmo laço em `sessaoValida()` |
| Nada guardado no celular é apagado e ninguém é deslogado por falha de rede | Conferido: só o "Sair" do Perfil (`agenda_page.dart`) chama `Sessao.sair()`/`limparCache()`; `LimpezaLocal.limpar` sem resposta do servidor não apaga nada; a tela de "Entrar" só aparece com recusa do servidor ou sem sessão | Conferido: só o "Sair" do Início chama `sair()`; `limparAparelho()` sem RPC devolve 0 e não apaga nada |
| O caso vai para medição com o motivo (`rede` / `recusado` / `sem sessão`), no máximo uma vez a cada 10 min por motivo, sem token, senha ou dado de cliente | Feito: `Sessao._anotar` → `RelatorioErros` → `app_erros` (origem `sessao`). O envio do próprio relatório chama `tokenValido(anotarFalha: false)` para não gerar erro atrás de erro | Equivalente, com diferença de forma: o iPhone não tem canal para `app_erros`; vai para `rv_app_desempenho` por `anotar('sem_token', { motivo })` |
| Dar "Sincronizar" tenta de novo sem fechar o app | Conferido: o botão remonta a Agenda do painel, que manda `AceiteAgenda.enviarPendentes()` antes de baixar; com o erro de rede agora temporário, o aceite fica na fila e sobe nessa tentativa (antes era descartado) | Conferido: o cartão limpa o aviso e refaz a chamada; a agenda salva continua à vista |

Testes das regras puras: `test/sessao_motivo_test.dart` (qual motivo gera qual mensagem, o que é temporário, e a
retentativa só no caso de rede).

Falta publicar (21/12/2026): Android, APK novo **depois do teste em aparelho** (`docs/TESTE_APARELHO.md`, com o
celular em modo avião no meio de uma sincronização); iPhone, gerar `gestao/iphone/` no Painel-Renova_2027 e publicar
o portal. Os dois dependem do "pode publicar" do Tiago. Versão mínima não foi alterada.

## 22/12/2026: Concluir embaixo da barra do Android e app sem login na abertura (REVIST-2026-00513)

| Mudança | Android | iPhone |
|---|---|---|
| Botões das janelas de baixo ("Voltar e ajustar", "Concluir assim mesmo") acima da barra do celular | Feito (`SafeArea` em todas as janelas que não tinham) | Já era assim (`.folha` usa `safe-area-inset-bottom`) |
| Armazenamento que se desliga quando a tarefa em segundo plano termina | Feito (`shared_preferences_android` 2.5.5) | Não se aplica: usa o armazenamento do Safari |
| Login que não abriu com o app volta sozinho | Feito (`Sessao.recuperar`) | Não se aplica |
| Falha na assinatura não impede de concluir; erro ao concluir aparece na tela | Feito (`assinatura.dart`, `ui.dart`) | Não se aplica: a conclusão não lê esse armazenamento |

Falta: teste em aparelho (concluir com botões de navegação do Android; abrir depois de horas fechado).

## 22/12/2026: faixa de envio sempre à vista e fotos que esperavam com a internet já de volta

| Mudança | Android | iPhone |
|---|---|---|
| Faixa no alto da vistoria e do Início: "Subindo: 318 de 442 fotos", "Tudo no sistema", "SEM INTERNET: 322 fotos esperando", "NÃO ESTÁ SUBINDO: app sem login" (toque para entrar) | Feito (`lib/dominio/faixa_envio.dart`, `FaixaDeEnvio`) | Feito (`src/dominio/faixaEnvio.ts`, `FaixaDeEnvio` em `App.tsx`), mesmos textos |
| "Esperando Wi-Fi" | Feito | Não se aplica: o iPhone não tem "só no Wi-Fi" |
| Sem sinal, nova tentativa em no máximo 30 s (chegava a 30 min) | Feito (`esperaRede`) | Já era 30 s (`ESPERA_FALHA`) e tenta na hora em que a internet volta |

Falta: teste em aparelho (modo avião no meio do envio; desligar o modo avião e ver as fotos voltarem a subir em até 30 s).

## 22/12/2026: só começa a próxima com a anterior finalizada

| Mudança | Android | iPhone |
|---|---|---|
| Vistoria com foto e não concluída trava o início da próxima. Na mesma vistoria pode fotografar tudo e escrever depois | Feito (`vistoriaSemFinalizar` em `lib/dominio/trava_conclusao.dart`, `lib/telas/trava_anterior.dart`) | Feito (`vistoriaSemFinalizar` em `src/servidor.ts`, `TravaAnterior` em `App.tsx`) |
| Só o Tiago libera exceção ("Pedir liberação" → `rv_app_proxima_pedir`; painel, no agendamento) | Feito | Feito |
| Concluir exige texto em todo item (saída: situação marcada e o que mudou), sem "concluir assim mesmo" | Feito (`itensSemTexto`) | Feito (`itemDescrito`, `travas`) |
| Vale para as vistorias começadas depois que a versão nova abre no aparelho; as antigas em aberto não travam | Feito | Feito |

Falta: teste em aparelho (começar uma, fotografar, tentar abrir a próxima; concluir e tentar de novo; pedir e receber a liberação).

## 22/12/2026: menos bateria

| Mudança | Android | iPhone |
|---|---|---|
| Limpeza da galeria só lê e confere os arquivos quando pode apagar (`valeConferirCofre`) | Feito | Não se aplica (o app não usa a galeria) |
| Envio: com o app minimizado, olha a fila a cada 30 s (com pendência) ou 2 min (sem) | Feito (`intervaloVarredura`) | Já era assim: parado quando a tela não está à vista |
| Relógio da vistoria só redesenha com a tela à vista | Feito | Já era a cada 30 s |

Falta: comparar o gasto por hora (`rv_posicoes.bateria`) antes e depois, com fotos no mesmo ritmo.

## 22/12/2026: vistoria enviada some da tela, com backup invisível de 24 h

| Mudança | Android | iPhone |
|---|---|---|
| Concluída e 100% confirmada no servidor: some da tela na hora e não abre mais (só volta com pedido de ajuste do escritório) | Feito (`_toda`, `_abrirDaAgenda` em `agenda_page.dart`) | Feito (`todaNoSistema`) |
| Fotos ficam escondidas por 24 h; antes de apagar, cada uma é conferida de novo no servidor; faltou alguma, reenvia do backup | Feito (`_encerrarBackups`, `acaoDoBackup`) | Feito (`encerrarBackups`) |
| Os textos ficam escondidos até a liberação (ajuste) | Feito | Feito |
| "Reenviar agora" do painel não trata como perdida a foto que saiu depois do backup | Feito (`BackupFotos`) | Feito (`fotos_fora`) |
| "Tirar do celular" (painel) e "Liberar espaço" (Perfil) dispensam as 24 h | Feito | Feito |

## 22/12/2026: visual único

Mesmas regras nos dois apps, em `docs/VISUAL.md`. Entrou em ambos: abas em trilho com cartão branco, faixa discreta quando tudo subiu, selo do tipo na mesma cor, Sincronizar branco, medidores com um ícone cada e instrução em uma linha, login sem repetição, cartão em andamento sem degradê, "feitas" ao lado do dia na agenda. Só no iPhone (o Android já era assim): busca no topo da vistoria, item compacto, aviso em uma linha.

## 22/12/2026: atualização automática ao abrir

| Mudança | Android | iPhone |
|---|---|---|
| Ao abrir, confere sozinho se há versão nova e só libera depois de atualizar | Feito: Play Store em tela cheia (`AtualizacaoObrigatoria`). O Android exige um toque em "Atualizar" | Feito: o app baixa e troca sozinho no Início, sem toque |
| Não segura com vistoria em andamento (16 h), algo por enviar ou sem internet | Feito (`decidirAoAbrir`) | Feito: não troca durante envio, digitação ou com folha aberta |
| O escritório pode desligar | `atualizar_ao_abrir: false` em `rv_ajustes 'app_versao_minima'` | Não se aplica |

A Play só responde para quem instalou pela loja (ou pelo teste interno). Instalado por APK: vale só a versão mínima.
Falta: teste em aparelho com duas versões seguidas no teste interno da Play.

## 23/12/2026: fotos da câmera do celular voltam a sair da galeria

| Mudança | Android | iPhone |
|---|---|---|
| A foto importada sai da galeria a cada volta da câmera, e não só na primeira de cada abertura | Feito (`podePedirExclusao` + testes) | Não se aplica (o app não usa a galeria) |

Causa: a exclusão direta (`contentResolver.delete`) é recusada pelo Android 11+ para foto de outro app, mesmo com
"Gerenciar mídia" ligado; quem respeita essa liberação é o pedido do sistema (`MediaStore.createDeleteRequest`, usado
pelo `photo_manager` em `deleteWithIds`). O app só chegava nele uma vez por abertura. Agora: com a liberação, sempre, sem
pergunta; sem ela, o Android pergunta uma vez a cada volta da câmera. Nunca com o Renova fora da tela. A foto só é
apagada depois de conferida no Renova (SHA-256), como antes. A telemetria passou a dizer se a liberação está ligada.
Falta: teste em aparelho.

## 24/12/2026: modo escuro novo

| Mudança | Android | iPhone |
|---|---|---|
| Paleta azul-grafite em três níveis, com texto e avisos mais legíveis | Feito (`PaletaRenova.escura`) | Feito (`estilo.css`) |
| Bloco marinho com borda, para não sumir no fundo escuro | Feito (`CoresRenova.marca`, `bordaMarca`) | Feito (`--borda-marca`) |
| Texto do item saía da tela em "Ver mais" | Não se aplica (só acontecia no iPhone) | Corrigido (classe do cartão era a mesma dos botões) |

O modo claro não muda de cor. Falta: publicar o iPhone (v35) e testar o Android em aparelho.

## 24/12/2026: telas simples, aba Envio, selo e PDF da vistoria inicial

| Mudança | Android | iPhone |
|---|---|---|
| Início, Vistoria, Item, Detalhes e Medidores simplificados; aba Envio com o Desempenho | Feito no código (24/12); falta testar em aparelho (`inicio_widgets.dart`, `agenda_painel_view.dart`, `item_widgets.dart`, `item_detalhes.dart`, `vistoria_geral.dart`). Diferenças: "Meu dia" foi para o Perfil; o medidor mantém "Sem acesso" (regra do Android); a gestão mantém "Agenda geral" | Feito |
| Selo RENOVA / PDF de terceiros e botão PDF no cartão | Feito no código (24/12); falta testar em aparelho (depende do mesmo campo `entrada` da agenda-app) | Feito (depende do campo `entrada` da agenda-app) |
| PDF baixado sozinho (hoje e amanhã), leitor dentro do app sem internet, página do ambiente e do item, Baixar | Feito no código (24/12); falta testar em aparelho (`dados/pdf_entrada.dart`, `telas/visor_pdf.dart`). Baixa também ao abrir a vistoria. Leitor: `pdfrx` 3.2.0 (PDFium), versão fixa, sem permissão nova | Feito (`pdfEntrada.ts`, `VisorPdf.tsx`) |
| Envio: a original sobe primeiro (miniatura e versão da IA depois); de 2 a 5 envios juntos conforme a internet | Feito no código (24/12); falta testar em aparelho. Sobem 8 (dados móveis) ou 10 (Wi-Fi) por vez, menos quando a internet cai | Feito |
| Conferência no servidor a cada 30 fotos e ao finalizar; a que faltar volta para a fila | Feito no código (24/12); falta testar em aparelho (`conferirNoServidor`, evento `conferencia_fotos`) | Feito (`conferirNoServidor`, evento `conferencia_fotos`) |
| Ambiente pronto mostra se as fotos já estão no sistema | Feito no código (24/12); falta testar em aparelho | Feito |
| Termo de comparecimento assinado na tela (nome, CPF conferido, assinatura, data, hora, localização), guardado em `snapshot.termo` com SHA-256; saída e revistoria, fora de equipe | Feito no código (24/12); falta testar em aparelho (`termo_page.dart`, `dominio/termo.dart`), mesmo formato e mesmo hash | Feito (`Termo.tsx`, `dominio/termo.ts`). Impressão: `termo_comparecimento` e `pagina_termo` |
| PDF para na linha do item dentro do ambiente, e não só na página; aceita WC/banheiro e quarto/dormitório | Feito no código (24/12); falta testar em aparelho (`dominio/pagina_do_item.dart`, com os mesmos casos conferidos nos dois) | Feito (`acharPonto` em `dominio/paginaDoItem.ts`) |
| PDF da entrada sai do celular sozinho quando a saída está inteira no servidor (fotos e textos); o original fica no sistema | Feito no código (24/12); falta testar em aparelho (só concluída, com `vistoriaTodaNaNuvem` e sem ajuste pedido) | Feito |
| Vistoria em três telas: Vistoria, Imóvel (medidores, dados e registros) e Envio; chaves só na Vistoria, junto do Finalizar | Feito no código (24/12); falta testar em aparelho | Feito |
| Finalizar por botão simples; ao finalizar, sai da lista e fica só no Envio, com a porcentagem | Feito no código (24/12); falta testar em aparelho. A mais que no iPhone: enquanto alguma finalizada não subiu inteira, o Início mostra uma linha que leva ao Envio (`dominio/arrumar_inicio.dart`) | Feito |
| Saída e revistoria: adicionar item e subitem também em ambiente que veio da entrada (o que veio da entrada continua sem renomear nem apagar). Muda a regra de 16/12/2026 | Feito no código (24/12); falta testar em aparelho (`item.extra`) | Feito (campo `extra` no item) |
| Registros: "Imóvel › Observação" e "Termo de comparecimento › Termo", sem reparo, sem comparação e fora das pendências; em branco não sai | Feito no código (24/12); falta testar em aparelho (`dominio/informativo.dart`) | Feito (`dominio/informativo.ts`). A impressão usa a mesma regra (`saida_pdf.py`, `eh_informativo`) e precisa ser publicada junto |
| Saída e revistoria sem a "Sugestão de reparos": o reparo e o responsável (locatário ou locador) já ficam em cada item. Entrada e constatação continuam com ela | Feito no código; falta compilar, testar em aparelho e publicar | Feito (v39) |
| Voltar vai para a última tela, no ponto em que estava (ambiente aberto e altura da rolagem) | Já é assim pelo sistema (pilha de telas); ao finalizar, Voltar do Envio leva ao começo | Feito (`navegacao.ts`) |
| Tamanho das letras: cresce só onde sobra espaço; abas, topo, botões lado a lado, chips e linhas curtas ficam no normal (Tiago, 24/12/2026) | Feito no código (24/12); falta testar em aparelho. Ficam no normal: abas, hora e botões dos cartões, os três medidores, Sem/Com alteração, endereço no topo e a barra do PDF. O resto quebra a linha. Prints em 360 px com a maior letra, sem corte | Feito (`--letra` em `estilo.css`) |
| Visor da câmera sem azul e no enquadramento da câmera do iPhone (o visor 15% maior da v39 saiu na v40: dava diferença de zoom) | Não cabe: usa a câmera do celular | Feito |
| Microfone da câmera só liga com toque; para com 5 s de silêncio ou ao fechar a câmera | Feito no código (24/12); falta testar em aparelho. Câmera do app: só com toque, para com 5 s. Câmera do celular: abre sempre, volta a cada foto nova e fecha na volta. Não abre em medidor nem chaves (não há texto) | Feito (`ditadoApp.ts`) |
| Topo da vistoria preso até as abas; solta com o PDF em meia tela | Topo fixo; no item, a tela toda rola, com ou sem PDF. Falta testar em aparelho | Feito (`.topo-fixo`) |
| Vídeo de até 20 segundos | Feito no código (24/12); falta testar em aparelho | Feito (`VIDEO_MAX_S`; antes 2 min) |
| Vídeo tocado logo ao abrir a câmera: espera a câmera ficar pronta; a capa nunca derruba o vídeo | Feito no código (24/12); falta testar em aparelho. Tocar em gravar com a câmera abrindo grava assim que ela abre; microfone negado grava sem som e avisa | Feito (uma abertura de câmera por vez) |
| Velocidade da câmera: troca de lente sem espera fixa e sem tela preta; tocar em VÍDEO não fecha a câmera (só liga o microfone); foto tocada durante a troca não se perde | Feito no código (24/12); falta testar em aparelho. A última imagem fica na tela durante a troca; toque durante a troca vira foto. Tocar em VÍDEO ainda reabre a câmera: o plugin fixa a qualidade do vídeo ao abrir | Feito (v41, `Camera.tsx`) |
| Saída montada pelo PDF no padrão da Renova | Já tinha | Feito só na saída; na revistoria falta |
| Galeria: apaga logo na volta da câmera, só com o SHA-256 conferido; em grupos de 50 com "Gerenciar mídia"; foto antiga sem ficha não ocupa mais a vez das novas; convite para ligar a chave uma vez por abertura do app | Feito no código (24/12); falta testar em aparelho | Não cabe: o iPhone não deixa página da web apagar da galeria |
| Falhas de envio contam por queda, com contador de 24 h (#25) | Feito no código | Feito no código; falta publicar |

## 24/12/2026 (noite): Android com o desenho do iPhone

| O que | iPhone | Android |
|---|---|---|
| Tela da vistoria: topo, abas, lista, chaves, finalizar, rodapé | já era assim | igual, a partir deste APK |
| PDF em meia tela: topo rola junto, zoom de 100% a 400% com a porcentagem | já era assim | igual |
| Faxina e fotos da entrada por ambiente | não tem na lista | nos três pontinhos do ambiente |
| Pendências, Revisão geral, Revisão padrão, Faxina em todo o imóvel | não tem | nos três pontinhos do topo |

## 24/12/2026 (22h): telas mais enxutas e câmera do celular direta

| O que | iPhone | Android |
|---|---|---|
| Início, lista de ambientes e topo com menos espaço vazio | feito e publicado na v43 (24/12) | feito |
| Texto comprido: a caixa cresce inteira, sem rolar por dentro; entrada com "Ver mais" | feito e publicado na v43 (24/12) | feito |
| "Fotografar" abre a câmera do próprio celular | não cabe: o Safari só entrega uma foto por vez | feito, onde o celular libera todas as fotos; Perfil › Câmera escolhe |


## 25/12/2026: item com texto abre e minimiza na lista

| O que | iPhone | Android |
|---|---|---|
| Tocar em item com texto mostra o texto inteiro, as fotos e "Abrir item" / "Minimizar"; um por vez | feito e publicado na v44 (25/12) | feito no código; falta testar em aparelho |
| Item sem texto e botão "Continuar" entram direto no item | igual | igual |
| Vistoria devolvida para ajuste | igual à lista comum | o toque entra direto no item liberado |
| Sem botões: um toque abre ou fecha; dois toques rápidos, ou tocar no texto aberto, entram no item | feito e publicado na v45 (25/12) | feito no código; falta testar em aparelho |
| Fechar o app com a câmera do celular aberta: a bolha "Voltar ao Renova", a notificação e o microfone saem junto | não existe no iPhone | feito no código; falta testar em aparelho |
| Perfil › Tema: do aparelho, claro ou escuro | já tinha | feito no código (antes só seguia o celular); falta testar em aparelho |


## 27/12/2026: termo de privacidade na abertura

| O que | iPhone | Android |
|---|---|---|
| Termo em vigor aparece na tela inicial, com internet; "Li e aceito" registra no servidor; "Ler depois" fecha até a próxima abertura | feito, v47 | feito no código; falta testar em aparelho |
| Nunca aparece dentro de uma vistoria nem segura o envio de fotos | igual | igual |

O texto fica no servidor (`rv_privacidade_termos`). Sem termo em vigor, nada aparece.

## Envio de erros pela rota com limite (27/12/2026)
- Android: `relatorio_erros.dart` tenta primeiro `POST /functions/v1/api-v1/v1/erros` (corpo `{"linhas":[...]}`, sem login). Rota ausente (404/405) ou lote recusado (400/413) cai no envio direto de sempre; 429 e 5xx ficam na fila. Nenhum erro se perde.
- iPhone: não cabe. O iPhone web não grava em `app_erros`; usa o medidor próprio (`medidor.ts`).
- Falta: a rota publicada em produção (renova-backend, com "pode publicar" do Tiago) e o teste do APK em aparelho. A política anon de INSERT em `app_erros` só fecha depois que a versão mínima passar por este APK.

## Texto "vistoria" e modo escuro (27/12/2026)
- Android: textos visíveis passam a dizer "vistoria" em vez de "laudo" (leitor, avisos, agenda, fotos, concluir). Mantido o termo de assinatura (`assinatura.dart`), por ser texto de aceite do vistoriador.
- iPhone: não tinha "laudo" visível. Modo escuro v53: botões − e + com fundo visível, e aviso de notificações bloqueadas e "Liberar espaço" no vermelho do tema claro.
- Android modo escuro: usa a paleta própria (`PaletaRenova.escura`); os três defeitos eram do CSS do iPhone e não se repetem lá.
- Falta publicar: iPhone v53 no portal (com "pode publicar"); APK 384 precisa de teste em aparelho.

## Sem botão "Continuar: item · ambiente" (27/12/2026, pedido do Tiago)
- Os dois apps: removido o botão laranja do rodapé da tela de ambientes que levava ao próximo item pendente. O vistoriador escolhe a ordem no local.
- O rodapé agora só mostra "Adicionar ambiente" (sem ambientes) e "Finalizar e enviar" quando tudo já está pronto. Os passos "Registrar os medidores" e "Registrar as chaves" também deixaram de ser empurrados no rodapé. O "Finalizar e enviar" do fim da tela continua sempre disponível, e a conferência do que falta é a de sempre.
- Android: `vistoria_topo.dart`. iPhone: `App.tsx` (v54).
- Falta publicar: iPhone v54 no portal (com "pode publicar"); APK 385 precisa de teste em aparelho.

## Item da entrada em branco pode ser excluído na saída (27/12/2026, pedido do Tiago)
- Os dois apps: na saída e na revistoria, o item que veio da entrada SEM texto e SEM foto passa a ter o "Excluir item" (antes, todo item da entrada era travado). Item da entrada com texto ou foto continua travado. Dá para desfazer (Android: Desfazer das 3 últimas; iPhone: na tela dos ambientes).
- Android: `item_widgets.dart` (`_entradaEmBranco`), `banco.excluirItem(entradaEmBranco:)`, `Desfazer.excluirItem`. iPhone: `Item.tsx` (`entradaEmBranco`, v54).
- Painel (aviso enviado à conversa WEB + PORTAL): item que volta em branco da entrada não deve sair como linha vazia. O formato do snapshot não mudou.
- Falta publicar: iPhone v54 no portal (com "pode publicar"); APK precisa de teste em aparelho.

## Atalhos no menu do ambiente (27/12/2026, pedido do Tiago)
- Os dois apps, no menu do ambiente (⋮): "Tudo sem alteração neste ambiente" (só na saída, só nos itens ainda sem marcação; a foto de cada um continua por conta do vistoriador) e "Excluir itens em branco" (sem texto e sem foto; item da entrada só sai se a entrada também veio em branco). Os dois pedem confirmação.
- "Buscar item" já existia nos dois apps (menu da vistoria).
- Android: `vistoria_ambientes.dart` (`_tudoSemAlteracao`, `_excluirBrancos`; o desfazer vale para as 3 últimas exclusões). iPhone: `Extras.tsx` (`MenuAmbiente`, desfaz tudo pela tela dos ambientes; v54).
- Falta publicar: iPhone v54 no portal (com "pode publicar"); APK precisa de teste em aparelho.

## Saída livre: entrada de terceiros (28/12/2026, pedido do Tiago)
- Regra: saída nossa segue a ordem e monta a entrada; saída de terceiros (PDF de outra empresa, sem entrada nossa) é feita livre, como se fosse do zero (sem "Sem/Com alteração", sem reparo obrigatório, sem cartão Entrada); revistoria segue a regra obrigatória, sem mudança.
- Os dois apps: vistoria ganha `livre` (só quando o selo da agenda é "terceiros", sem origem e sem estrutura da entrada). PDF da entrada, faxina, termo e rótulo SAÍDA continuam.
- Snapshot: `vistoria.livre = true`, só na saída livre (as demais não mudam). Lido pelo painel (ramo claude/saida-livre do Painel-Renova_2027, commit bbe7ba29, da conversa WEB + PORTAL).
- ORDEM: o painel publica PRIMEIRO. Sem ele, a saída livre sairia como lista de reparos. Só então publicar iPhone v55 e gerar o APK.
- Só vale para vistorias criadas depois da atualização; as já abertas continuam como estavam.
- Falta: painel publicado, teste em aparelho (Android e iPhone), "pode publicar".

## Login não cai com sinal ruim e aviso discreto sem sinal (28/12/2026, pedido do Tiago)
- Os dois apps: só a recusa definitiva do servidor (refresh token inválido ou revogado, usuário banido) derruba o login. Sinal fraco, página de rede, 429 ou corpo vazio viram falta de rede e a sessão continua no aparelho. Android: `dados/cliente_sessao.dart`; iPhone: `fetchSessao` em `servidor.ts`; regra `recusaDefinitiva` nos dois.
- Os dois apps: sem sinal, a faixa laranja virou uma linha discreta ("Sem sinal · N fotos no celular, sobe sozinho"). Falha de envio, sem login e espera de Wi-Fi continuam destacados.
- Android: se o armazenamento demora na abertura, tenta recuperar a sessão antes de pedir a senha.
- Quem já está deslogado entra uma vez depois de atualizar.
- Falta: teste em aparelho; iPhone v56 no portal (com "pode publicar").

## Medidor de consumo: bateria e temperatura (29/12/2026, app esquentando no aparelho do Reginaldo)
- Android: no expediente, a cada 5 min anota em `rv_app_desempenho` (tipo `consumo`) bateria, temperatura, estado térmico, processador usado pelo Renova, onde o vistoriador está (câmera do celular, câmera do app, tela, fora), microfone, GPS de fundo e envios pendentes. Só mede.
- iPhone: não cabe. O navegador do iPhone não informa bateria, temperatura nem uso do processador.
- Falta: compilar o APK (com "pode publicar"), teste em aparelho e um dia de uso para analisar.

## Microfone só liga no toque, também com a câmera do celular (29/12/2026, bateria e calor)
- Android: desfaz a regra de 24/12 ("abre sempre"). Na câmera do celular o ditado só acompanha se o vistoriador o ligou no toque; religa a cada foto, como antes. O app deixa de pedir a permissão de microfone antes de abrir a câmera do celular.
- iPhone: sem mudança. A câmera é dentro do app e o microfone já só liga no toque.
- Falta: teste em aparelho (item F de TESTE_APARELHO.md) e APK (com "pode publicar").

## Menos bateria e processador no envio (30/12/2026, celular do Reginaldo esquentando)
- Android: (1) o retrato da vistoria só é montado e comparado quando ela já está enviada (antes, a cada rodada de 5 a 10 s enquanto esperava na fila); (2) a telemetria junta as medidas de um minuto num envio só; (3) o giro de "enviando" na faixa e no selo virou ícone parado. Foto, qualidade, regras e tempo de envio não mudam.
- iPhone: sem mudança nesta rodada. O giro é CSS (custo baixo) e o envio do iPhone não foi revisto.
- Falta: print aprovado, teste em aparelho e APK (com "pode publicar").

## Aquecimento: três ajustes no Android (30/12/2026)
- Importação da câmera do celular: com o aparelho quente (estado térmico moderado ou bateria a 40 °C), prepara 2 fotos por vez em vez de 3.
- Câmera do celular: os avisos repetidos da galeria são juntados (0,4 s) antes de recontar.
- Câmera do app: os sensores de movimento desligam quando o app sai da tela e religam na volta.
- iPhone: não cabe (não há importação da galeria, contagem na câmera do celular nem leitura de temperatura no navegador).
- Falta: teste em aparelho e APK (com "pode publicar").

## Defeitos da análise de erros (31/12/2026)
- Os dois apps: vistoria travada pelo escritório (assumida ou liberada) deixava o celular reenviando sem parar. Agora o app percebe que o servidor manteve a linha antiga, avisa o vistoriador que o que mudou ficou no celular e só tenta de novo a cada 30 min (ou em "Sincronizar" / "Tentar agora"). Nada é apagado. Vistoria em equipe não mudou.
- Android: a folha de visita frustrada não quebra mais ao redesenhar. No iPhone o defeito não existe.
- iPhone (v57): falha do banco do aparelho sem motivo agora vira mensagem (causa provável do erro "null is not an object").
- Falta: teste em aparelho; APK e portal (com "pode publicar").

## Falar o ambiente (31/12/2026), na branch `prototipo-fala-livre`
- Os dois apps: no menu do ambiente, "Falar o ambiente". O texto é separado por item no celular ou pela Nova (função `separar-fala`, publicada), o vistoriador confere e aplica; o texto soma ao que já havia. Só entrada, constatação e saída livre.
- Regra da separação: `lib/dominio/fala_ambiente.dart` e `iphone-ios/src/dominio/falaAmbiente.ts` (mudar os dois juntos).
- iPhone v58 dá para desfazer; no Android a correção é no próprio item.
- Falta: telas aprovadas pelo Tiago, teste em aparelho com voz real e publicação (APK e portal, com "pode publicar").

## APK de teste ao lado do app (01/01/2027)
- Android: o workflow "APK Android" com `teste=true` gera "Renova TESTE" (pacote `.teste`, release `teste-N`), que instala sem desinstalar o app da equipe. Não é produção. iPhone: não cabe (o webapp é um só no portal).

## Atalho "Falar o ambiente" no cartão (01/01/2027)
- Os dois apps (iPhone v59): o atalho aparece no ambiente aberto, acima de "Adicionar item ou subitem". Soma ao menu ⋮ e às outras formas de descrever; não substitui nem cobre nada.
- Falta: telas aprovadas e publicação (com "pode publicar").
- 01/01/2027: a tela da fala no Android passou a seguir a do iPhone (ícone de microfone, caixas à esquerda, mesmos botões e "desfazer"). A fonte continua a de cada sistema.

## Menos processador por foto e por volta da câmera (01/01/2027)
- Android: o reconhecedor de mão passa a olhar a foto já reduzida (antes abria de novo a original do sensor); voltar ao app não força mais a varredura completa do envio (ela segue a cada 30 s a 1 min).
- iPhone: não cabe (não há reconhecedor de mão nem importação da câmera do celular).
- Falta: teste em aparelho (tirar uma foto com o dedo na frente: continua sendo recusada) e APK (com "pode publicar").

## Duas repetições a menos em segundo plano (01/01/2027)
- Android: "vistoria nova" e avisos da Renova são conferidos só pela tarefa da agenda; a tarefa dos 15 min não manda a posição se o app já mandou há menos de 3 minutos.
- iPhone: não cabe (o webapp não tem tarefas em segundo plano).
- Falta: teste em aparelho (avisar vistoria nova com o app fechado) e APK (com "pode publicar").

## "Falar o ambiente" também na tela do item (01/01/2027, Tiago)
- Android (`item_widgets.dart`, cartão do ambiente) e iPhone v60 (`Item.tsx`): mesmo botão, abaixo da lista de itens, sem voltar à tela Vistoria.
- Mesmas regras do atalho da Vistoria: não aparece na saída/revistoria, no ajuste nem só com itens de registro. O texto soma; dá para desfazer (Android: aviso DESFAZER; iPhone: Desfazer na tela Vistoria).
- Publicado em 01/01/2027: portal (iPhone v60) e APK 400. Falta teste em aparelho.

## "Falar o ambiente" cria o que falta (02/01/2027, Tiago) — Android e iPhone v61
- Peça pequena fica no item a que pertence (teto, paredes, porta, janela, piso). Móvel, louça ou aparelho que o ambiente não tem é criado como subitem de Paredes (armário, pia e gabinete, tanque, chuveiro…) ou do Piso (vaso, box, mesa, cadeira, cama…), como a equipe já monta (contagem no banco).
- A folha marca "(novo item)" antes de aplicar; Desfazer apaga o que foi criado.
- Nova (`separar-fala`): mesma estrutura, em `renova-backend` (publicar a função à parte). Sem ela publicada, o botão da Nova não cria item; a separação do celular cria.
- Publicado em 02/01/2027: função `separar-fala`, portal (iPhone v61) e APK 401. Falta teste em aparelho.

## Vídeo não tocava na galeria (02/01/2027) — só iPhone v62
- O vídeo grava e sobe; o visualizador é que não tocava. O tipo do arquivo passa a ir sem o "codecs=…". Vale para os já gravados. Android usa o tocador do sistema: não se aplica.
- Publicado em 02/01/2027 (portal). Causa provável, falta confirmar no aparelho.

## Reabrir minha parte na vistoria em equipe (02/01/2027, Tiago) — Android e iPhone v63
- Quem não é o líder e já concluiu a parte volta a editar, enquanto o líder não fechou a vistoria. A parte sobe de novo como aberta.
- Publicado em 02/01/2027: portal (iPhone v63) e APK 402. Falta teste em aparelho.

## Buscar e complemento ao adicionar ambiente (02/01/2027, Tiago) — iPhone v64
- O Android já tinha (lupa, "Outro" e complemento em "Complemento, observação e modelo"). O iPhone ganha lupa, complemento à vista e "Criar" com o nome digitado.
- Publicado no portal em 02/01/2027, sem teste em aparelho.

## Vídeo deitado (02/01/2027) — iPhone v65
- Celular deitado: a rotação vai no cabeçalho do MP4, sem recomprimir. Testado no Chromium, falta aparelho. Falta publicar.
- Android: o plugin já recebe a posição do aparelho antes de gravar (`lockCaptureOrientation`, camera_android_camerax 0.7.6 também gira o `videoCapture`); sem mudança.
- Vídeos já enviados: botão de girar no portal (pedido à conversa geral).

## Correções depois da vistoria em dupla (02/01/2027, Tiago) — iPhone v66 e APK
- Fala: a quantidade fica com o item ("quatro mesas"). Item que o ambiente não tem vem desmarcado. Os dois apps.
- Ambiente com nome digitado pede confirmação no iPhone; o Android já pede dois toques (escrever e "Adicionar").
- iPhone: com a câmera aberta, a vistoria inteira sobe no máximo 1 vez por minuto, e travamento da câmera fica registrado (`travou`). Android envia por fila própria: não se aplica.
- Publicado em 02/01/2027 (iPhone até v68; APK 404). Falta teste em aparelho.

## Texto sobre a câmera (02/01/2027, Tiago) — iPhone v67
- O texto do item só aparece na câmera enquanto o microfone está ouvindo. No Android já era assim. Falta publicar.

## Falar o ambiente mais rápido (02/01/2027, Tiago) — Android e iPhone v68
- O teclado abre sozinho. "OK" no teclado aplica direto quando tudo é de item que já existe (há Desfazer). Com item novo ou sobra, continua a conferência.
- A Nova separa sozinha depois de 3 s sem mudar o texto, com internet (custo por uso; há limite diário). Falhou: vale a separação do celular, sem aviso.
- Publicado em 02/01/2027 (iPhone até v68; APK 404). Falta teste em aparelho.

## Agenda mostra "Já feita" (02/01/2027, Tiago) — Android e iPhone v69
- Vistoria concluída no sistema não oferece "Iniciar vistoria", mesmo sem registro no celular (ajudante de equipe, app reinstalado, vistoria assumida). A função `agenda-app` passa a mandar `feita` (renova-backend).
- O escritório continua reabrindo por pedido de ajuste ou novo agendamento.
- Falta publicar: função, portal e APK.
