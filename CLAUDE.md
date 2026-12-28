# Renova App: regras do repositório

Veja o mapa geral em `renova-backend/MAPA.md`. Aqui ficam o app **Android** (raiz) e o app do **iPhone** (`iphone-ios/`).

## Paridade Android e iPhone (regra do Tiago)
Tudo o que for feito em um app precisa ser feito no outro.
- Antes de entregar uma mudança em um deles, faça a mesma no outro ou registre em `docs/PARIDADE_APPS.md` por que não cabe naquela plataforma.
- Regra de negócio fica em `lib/dominio` e vai para o iPhone pela ponte (`tool/dominio_web.dart`).
- Atualize `docs/PARIDADE_APPS.md` na mesma entrega e diga ao Tiago o que entrou em cada app e o que falta publicar.
- Publicação separada e com aprovação dele: portal para o iPhone, APK novo para o Android.

## Facilitar a vida do vistoriador, mas com controle (princípio do Tiago, 28/12/2026)
- Toda mudança no app pensa nos dois lados: menos toques, menos travas e menos alarme para quem está em campo (sinal ruim, pressa, imprevisto), e o escritório continua enxergando e controlando o que foi feito.
- Antes de tirar uma trava ou um aviso, diga ao Tiago o que o escritório deixa de ver ou de garantir, e onde o controle continua (painel, conferência na conclusão, registro, desfazer).

## Só publica a versão COMPLETA (regra criada em 28/12/2026, pedido do Tiago)
- Nada vai para o portal (iPhone) nem para o Android (APK) enquanto a mudança estiver pela metade. Versão completa quer dizer: a mudança inteira feita nos DOIS apps (paridade), testes passando, prints antes e depois aprovados quando for visual, `docs/PARIDADE_APPS.md` atualizado e, quando mexer em formato do snapshot ou em regra do painel, o painel já pronto para ler.
- Publicação parcial (um app só, ou metade de uma mudança) só com ordem expressa do Tiago dizendo que é parcial. Sem isso, a mudança fica na branch `main-telas-simples` e não é publicada.
- Cada pedido do Tiago é entregue inteiro e de uma vez: o que depende de outra conversa (painel, banco) fica combinado e pronto antes de publicar.

## Teste em aparelho antes de liberar (regra criada em 20/12/2026, depois de travar o botão 0,6× na versão 331)
- Nenhuma versão do Android vai para a equipe, nem vira versão mínima, sem alguém instalar pelo teste interno e rodar `docs/TESTE_APARELHO.md` num aparelho de verdade e dizer "funcionou".
- Mudança em permissão, câmera, galeria, microfone ou envio: diga no relatório o que o Android e o plugin devolvem DE VERDADE (lido no código do plugin, na versão do `pubspec.lock`), nunca o que se supõe. Teste de computador não responde por permissão de aparelho.
- A versão mínima (`rv_ajustes 'app_versao_minima'`) só sobe depois de pelo menos um dia de uso real da versão nova sem erro novo em `app_erros`, salvo ordem expressa do Tiago.

## Outras regras
- Não remova nem altere chaves, secrets ou variáveis de ambiente.
- Não reintroduza etapa de aprovação na câmera.
- Nunca perca uma foto.
- Dados de clientes não entram no git.
- Um commit por tarefa, com mensagem clara.
- O formato do snapshot (`lib/dados/snapshot_vistoria.dart`) é lido pelo painel em `Painel-Renova_2027/painel-src/src/dados/snapshot.ts`: mude os dois juntos.
- Subagente: `.claude/agents/app.md`.

## Versão mínima do app (regra criada em 19/12/2026, depois de travar o app da loja)
- O app compara o número do build com `rv_ajustes 'app_versao_minima'` (`lib/dados/versao_minima.dart`) e bloqueia vistoria nova se for menor.
- Antes de subir a mínima: confira em `app_erros` e `rv_app_desempenho` quais versões estão em uso e confirme que o build da loja é MAIOR OU IGUAL a ela. Nunca suba a mínima acima do build que está na loja.
- O número do build (`--build-number` no CI) só pode crescer. Não reinicie a contagem nem troque de repositório sem antes mexer na mínima.
- Valor 0 = sem trava. Avise o Tiago do risco e do que vai ficar bloqueado antes de aplicar qualquer valor.
