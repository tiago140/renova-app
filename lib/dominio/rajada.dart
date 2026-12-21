// Rajada de fotos (Tiago, 21/12/2026: "na foto principal tem ser rápido igual a externa, um clique atrás do
// outro sem parar"). A câmera do app passa a se comportar como a câmera do celular: o disparador não espera
// NADA entre uma foto e outra — nem o estabilizador, nem o preparo da foto anterior.
//
// Regras puras (sem Flutter, testáveis), usadas pelo app Android (lib/telas/camera_sequencia_page.dart) e pelo
// app do iPhone (iphone-ios/src/Camera.tsx, que repete os mesmos números em dominio/rajada.ts).

/// Quanto tempo depois de uma foto o vistoriador ainda está "em rajada".
/// Dentro desta janela o disparo é imediato; passado isso, a primeira foto
/// volta a esperar o celular firmar (quando o estabilizador está ligado).
const janelaRajada = Duration(milliseconds: 2500);

/// Toques no disparador guardados enquanto a câmera ainda está devolvendo a
/// foto anterior. Acima disso o toque é ignorado (o vistoriador não consegue
/// enxergar mais do que isso de atraso; serve só para não acumular sem fim).
const maximoDisparosGuardados = 8;

/// Meta do "botão livre": tempo entre o toque e o disparador aceitar o
/// próximo toque. Acima disso a telemetria ('foto_gravada', campo `ms_livre`)
/// mostra que o aparelho segurou a rajada.
const metaBotaoLivre = Duration(milliseconds: 300);

/// Puro (testável): esperar o celular firmar antes de disparar?
///
/// Só fora da rajada. [desdeUltimaFoto] nulo = nenhuma foto ainda neste item,
/// então a primeira espera firmar normalmente.
bool esperarFirmar({required bool estabilizador, Duration? desdeUltimaFoto}) =>
    estabilizador && (desdeUltimaFoto == null || desdeUltimaFoto >= janelaRajada);

/// Puro (testável): ainda cabe guardar mais um toque do disparador?
bool cabeMaisUmDisparo(int guardados) => guardados < maximoDisparosGuardados;

/// Puro (testável): quantas fotos podem estar sendo preparadas ao mesmo tempo.
///
/// Cada preparo abre a foto do sensor na memória (bitmap ARGB_8888, ver
/// [amostragemPara] em dados/processador_foto.dart): duas ao mesmo tempo num
/// celular fraco é o que fazia o sistema matar o app. Rápido: 2; resto: 1.
int fotosEmPreparo({required bool celularRapido}) => celularRapido ? 2 : 1;
