# Nova assistente no app: plano por fases

Visual aprovado pelo Tiago em 01/01/2027 (simulação em imagem): coruja oficial (`Painel-Renova_2027/gestao/js/nova-coruja.js`). Nada programado ainda.

## Regras para todas as fases
- Microfone só ao tocar na coruja. Coruja parada em repouso (bateria).
- Excluir e finalizar pedem "sim". Foto e assinatura continuam com a pessoa.
- A Nova respeita as travas do app; o que ela altera pode ser desfeito.
- Android e iPhone juntos, prints antes de publicar, teste em aparelho.

## Fases
1. **Presença e comandos simples (sem internet):** botão da coruja; abrir ambiente/item, próximo, anterior, falar o ambiente, o que falta, desfazer, ajuda. Resposta em texto.
2. **Executar na vistoria:** câmera, adicionar/renomear/excluir item e ambiente, pintura, medidores, chaves, marcações de saída e revistoria, finalizar.
3. **Conversa livre e dia de trabalho (internet, custo por uso):** frases fora do padrão pela IA (função nova no servidor), agenda, aceite, rota, envio, voz falada.

## Pontos técnicos
- Comandos em `lib/dominio` (um lugar só; iPhone pela ponte).
- Android não desenha o SVG/JS: exportar as expressões como imagem.
- iPhone: usar o microfone do teclado.
