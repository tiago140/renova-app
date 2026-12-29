package br.com.renovavistoria.renova_vistoria

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Matrix
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {

    companion object {
        private const val PEDIDO_PERMISSOES = 7301
        private const val PEDIDO_BLOQUEIO = 7302
        private const val PEDIDO_ATUALIZAR = 7303
    }

    // Confirmação do bloqueio do celular em andamento (a resposta chega em onActivityResult).
    private var bloqueioPendente: MethodChannel.Result? = null

    // Atualização pela Play Store em andamento (a resposta chega em onActivityResult).
    private var atualizacaoPendente: MethodChannel.Result? = null

    /**
     * Pergunta à Play Store se há versão mais nova. Responde {estado, versao}: "nova" (dá para atualizar já),
     * "em_dia", ou "sem_play" (instalado por APK, conta sem o app, Play fora do ar: a Play responde erro).
     */
    private fun conferirAtualizacao(result: MethodChannel.Result) {
        AppUpdateManagerFactory.create(this).appUpdateInfo
            .addOnSuccessListener { info ->
                val disponivel = info.updateAvailability()
                // DEVELOPER_TRIGGERED...: a atualização começou antes e parou no meio; precisa ser retomada.
                val nova = disponivel == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS ||
                    (disponivel == UpdateAvailability.UPDATE_AVAILABLE && info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE))
                result.success(mapOf("estado" to if (nova) "nova" else "em_dia", "versao" to info.availableVersionCode()))
            }
            .addOnFailureListener { e -> result.success(mapOf("estado" to "sem_play", "versao" to 0, "erro" to "${e.message}")) }
    }

    /** Abre a atualização da Play em tela cheia; ela baixa, instala e reabre o app. false = recusou ou falhou. */
    private fun atualizarPelaPlay(result: MethodChannel.Result) {
        if (atualizacaoPendente != null) { result.success(false); return }
        val gerente = AppUpdateManagerFactory.create(this)
        gerente.appUpdateInfo
            .addOnSuccessListener { info ->
                try {
                    atualizacaoPendente = result
                    val abriu = gerente.startUpdateFlowForResult(
                        info, this, AppUpdateOptions.newBuilder(AppUpdateType.IMMEDIATE).build(), PEDIDO_ATUALIZAR)
                    if (!abriu) { atualizacaoPendente = null; result.success(false) }
                } catch (e: Exception) { atualizacaoPendente = null; result.success(false) }
            }
            .addOnFailureListener { result.success(false) }
    }

    // Pedido de permissão em andamento (a resposta chega em onRequestPermissionsResult).
    private var resultadoPendente: MethodChannel.Result? = null
    private var permissaoPrincipalPendente: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Lista de apps recentes mostra o app em branco (sem foto de imóvel nem endereço); prints continuam liberados.
        if (Build.VERSION.SDK_INT >= 33) {
            try { setRecentsScreenshotEnabled(false) } catch (e: Exception) { }
        }
        // Tela nova = ninguém no Dart lembra da bolha de antes: se sobrou uma no ar, sai agora.
        tirarBolha()
    }

    private val espera = Handler(Looper.getMainLooper())
    private var voltouEm = 0L
    private val conferirBolha = Runnable {
        // O Dart já para a bolha na volta; isto é a garantia. Bolha que subiu depois da volta é da próxima ida à câmera.
        val desde = RetornoCameraService.instancia?.noArDesde ?: return@Runnable
        if (desde < voltouEm) tirarBolha()
    }

    private fun tirarBolha() {
        try { stopService(Intent(this, RetornoCameraService::class.java)) } catch (e: Exception) { }
    }

    override fun onResume() {
        super.onResume()
        voltouEm = SystemClock.elapsedRealtime()
        espera.removeCallbacks(conferirBolha)
        espera.postDelayed(conferirBolha, 1500L)
    }

    override fun onPause() {
        espera.removeCallbacks(conferirBolha)
        super.onPause()
    }

    /** Tela do sistema para criar o bloqueio de tela (PIN, padrão, senha, digital). */
    private fun abrirConfigBloqueio(): Boolean {
        val opcoes = listOf(
            Intent("android.app.action.SET_NEW_PASSWORD"),
            Intent(Settings.ACTION_SECURITY_SETTINGS),
            Intent(Settings.ACTION_SETTINGS))
        for (i in opcoes) {
            try {
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
                return true
            } catch (e: Exception) { }
        }
        return false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Bolha "Voltar ao Renova", dados do aparelho e tela "Preparar o celular".
        val canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "br.com.renovavistoria/retorno_camera")
        // Eventos do serviço (ditado do plano B, foto nova da câmera do celular) chegam ao Dart por aqui.
        RetornoCameraService.aoEvento = { evento, dados ->
            try { canal.invokeMethod(evento, dados) } catch (e: Exception) { }
        }
        canal
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "conferirAtualizacao" -> conferirAtualizacao(result)
                        "atualizarPelaPlay" -> atualizarPelaPlay(result)
                        "temPermissao" -> result.success(podeSobrepor())
                        "pedirPermissao" -> {
                            abrirSobreposicao()
                            result.success(null)
                        }
                        "iniciar" -> {
                            // Sem volta automática: o vistoriador volta quando quiser.
                            val intent = Intent(this, RetornoCameraService::class.java)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(null)
                        }
                        "parar" -> {
                            stopService(Intent(this, RetornoCameraService::class.java))
                            result.success(null)
                        }
                        "ditadoNativoDisponivel" -> result.success(DitadoNativo.disponivel(this))
                        "servicoNoAr" -> result.success(RetornoCameraService.instancia != null)
                        "ditadoNativoArmar" -> {
                            val ouvir = call.argument<Boolean>("ouvir") ?: true
                            val servico = RetornoCameraService.instancia
                            if (servico != null) {
                                result.success(servico.armarDitado(ouvir))
                            } else {
                                RetornoCameraService.ouvirAoIniciar = ouvir
                                // O serviço ainda está subindo: arma assim que subir.
                                RetornoCameraService.armarAoIniciar = DitadoNativo.disponivel(this)
                                result.success(RetornoCameraService.armarAoIniciar)
                            }
                        }
                        "ditadoNativoDesarmar" -> {
                            RetornoCameraService.armarAoIniciar = false
                            RetornoCameraService.instancia?.desarmarDitado()
                            result.success(null)
                        }
                        "infoAparelho" -> result.success(infoAparelho())
                        "consumo" -> result.success(consumo())
                        "camerasTraseiras" -> result.success(camerasTraseiras())
                        "estadoLiberacoes" -> result.success(estadoLiberacoes())
                        "pedirLiberacao" -> pedirLiberacao(call.argument<String>("chave") ?: "", result)
                        "abrirDetalhesApp" -> result.success(abrirDetalhesApp())
                        "temBloqueioTela" -> result.success(
                            (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isDeviceSecure)
                        "abrirConfigBloqueio" -> result.success(abrirConfigBloqueio())
                        "confirmarBloqueio" -> confirmarBloqueio(
                            call.argument<String>("titulo") ?: "", call.argument<String>("texto") ?: "", result)
                        "rede" -> result.success(redeAtual())
                        "apagarMidias" -> {
                            val ids = call.argument<List<String>>("ids") ?: emptyList()
                            Thread {
                                val feitas = try { apagarMidias(ids) } catch (e: Exception) { emptyList() }
                                runOnUiThread { result.success(feitas) }
                            }.start()
                        }
                        "midiasExistentes" -> {
                            val ids = call.argument<List<String>>("ids") ?: emptyList()
                            Thread {
                                val existem = try { midiasExistentes(ids) } catch (e: Exception) { emptyList() }
                                runOnUiThread { result.success(existem) }
                            }.start()
                        }
                        "fichasDaGaleria" -> {
                            val ids = call.argument<List<String>>("ids") ?: emptyList()
                            Thread {
                                val fichas = try { fichasDaGaleria(ids) } catch (e: Exception) { emptyList() }
                                runOnUiThread { result.success(fichas) }
                            }.start()
                        }
                        "quadroDoVideo" -> {
                            // Fora da thread principal: abrir o vídeo e decodificar um quadro leva ~100–300 ms.
                            val caminho = call.argument<String>("caminho") ?: ""
                            val destino = call.argument<String>("destino") ?: ""
                            val lado = call.argument<Int>("lado") ?: 720
                            Thread {
                                val ok = try { quadroDoVideo(caminho, destino, lado) } catch (e: Exception) { false }
                                runOnUiThread { result.success(ok) }
                            }.start()
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("retorno_camera", e.message, null)
                }
            }
    }

    // ---------- Bloqueio do celular (assinatura da vistoria) ----------

    /**
     * Abre a tela do sistema que confirma o bloqueio do celular (digital, PIN, padrão ou senha). Responde "ok",
     * "cancelado", "semBloqueio" (celular sem bloqueio de tela) ou "falhou".
     */
    private fun confirmarBloqueio(titulo: String, texto: String, result: MethodChannel.Result) {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!km.isDeviceSecure) {
            result.success("semBloqueio")
            return
        }
        @Suppress("DEPRECATION")
        val intent: Intent? = km.createConfirmDeviceCredentialIntent(titulo, texto)
        if (intent == null) {
            result.success("semBloqueio")
            return
        }
        // Um pedido por vez: o anterior (se houver) fica como cancelado.
        try { bloqueioPendente?.success("cancelado") } catch (e: Exception) { }
        bloqueioPendente = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, PEDIDO_BLOQUEIO)
        } catch (e: Exception) {
            bloqueioPendente = null
            result.success("falhou")
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PEDIDO_ATUALIZAR) {
            atualizacaoPendente?.success(resultCode == Activity.RESULT_OK)
            atualizacaoPendente = null
            return
        }
        if (requestCode != PEDIDO_BLOQUEIO) return
        val resultado = bloqueioPendente ?: return
        bloqueioPendente = null
        try {
            resultado.success(if (resultCode == Activity.RESULT_OK) "ok" else "cancelado")
        } catch (e: Exception) {
        }
    }

    // ---------- Quadro do vídeo (poster) ----------

    /**
     * Grava em [destino] um JPEG com um quadro do vídeo (0,5 s; vídeo mais curto: o primeiro quadro), com no máximo
     * [lado] px no lado maior. Vira o `<vídeo>.mini.jpg` que sobe junto com as miniaturas: a "cara" do vídeo no PDF,
     * na página web do laudo e no painel. Verdadeiro se gravou.
     */
    private fun quadroDoVideo(caminho: String, destino: String, lado: Int): Boolean {
        if (caminho.isEmpty() || destino.isEmpty() || !File(caminho).exists()) return false
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(caminho)
            val quadro = r.getFrameAtTime(500_000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                ?: r.getFrameAtTime(0L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                ?: return false
            // Alguns aparelhos devolvem o quadro sem a rotação do vídeo (gravado em pé): gira se ainda estiver deitado.
            val rotacao = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val vw = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
            val vh = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
            var bmp: Bitmap = quadro
            if ((rotacao == 90 || rotacao == 270) && vw != vh && bmp.width == vw && bmp.height == vh) {
                val m = Matrix().apply { postRotate(rotacao.toFloat()) }
                bmp = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
            }
            val maior = maxOf(bmp.width, bmp.height)
            if (maior > lado) {
                val esc = lado.toFloat() / maior
                bmp = Bitmap.createScaledBitmap(bmp, maxOf(1, (bmp.width * esc).toInt()), maxOf(1, (bmp.height * esc).toInt()), true)
            }
            val temporario = File("$destino.parcial")
            FileOutputStream(temporario).use { bmp.compress(Bitmap.CompressFormat.JPEG, 78, it) }
            if (bmp !== quadro) bmp.recycle()
            quadro.recycle()
            val alvo = File(destino)
            if (alvo.exists()) alvo.delete()
            return temporario.renameTo(alvo)
        } finally {
            try { r.release() } catch (e: Exception) { /* nada a fazer */ }
        }
    }

    // ---------- Aparelho ----------

    private fun ehXiaomi(): Boolean {
        val nomes = listOf(Build.MANUFACTURER ?: "", Build.BRAND ?: "").map { it.lowercase() }
        return nomes.any { it.contains("xiaomi") || it.contains("redmi") || it.contains("poco") }
    }

    /** Rede atual: "semLimite" (Wi-Fi), "movel" (dados móveis/limitada) ou "nenhuma". */
    private fun redeAtual(): String {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val rede = cm.activeNetwork ?: return "nenhuma"
        val cap = cm.getNetworkCapabilities(rede) ?: return "nenhuma"
        return if (cap.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)) "semLimite" else "movel"
    }

    /** Memória total e núcleos: classificam o celular já na primeira abertura. */
    private fun infoAparelho(): Map<String, Any> {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memoria = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memoria)
        return hashMapOf<String, Any>(
            "fabricante" to (Build.MANUFACTURER ?: ""),
            "marca" to (Build.BRAND ?: ""),
            "modelo" to (Build.MODEL ?: ""),
            "sdk" to Build.VERSION.SDK_INT,
            "memoriaTotal" to memoria.totalMem,
            "nucleos" to Runtime.getRuntime().availableProcessors(),
            "poucaMemoria" to am.isLowRamDevice,
            "xiaomi" to ehXiaomi()
        )
    }

    /**
     * Câmeras traseiras que o Android mostra aos apps (Camera2), com o zoom
     * mínimo (abaixo de 1 = grande-angular por zoom) e a distância focal
     * equivalente a 35 mm (menor = mais aberta). Quem decide é o Dart.
     */
    private fun camerasTraseiras(): List<Map<String, Any>> {
        val cm = getSystemService(Context.CAMERA_SERVICE) as CameraManager
        val lista = ArrayList<Map<String, Any>>()
        for (id in cm.cameraIdList) {
            try {
                val c = cm.getCameraCharacteristics(id)
                if (c.get(CameraCharacteristics.LENS_FACING) != CameraCharacteristics.LENS_FACING_BACK) continue
                var zoomMinimo = 1.0
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val faixa = c.get(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE)
                    if (faixa != null) zoomMinimo = faixa.lower.toDouble()
                }
                val fisicas = ArrayList<Double>()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    for (idFisica in c.physicalCameraIds) {
                        try {
                            val eq = focalEquivalente(cm.getCameraCharacteristics(idFisica))
                            if (eq > 0.0) fisicas.add(eq)
                        } catch (e: Exception) {
                        }
                    }
                }
                lista.add(
                    hashMapOf<String, Any>(
                        "id" to id,
                        "zoomMinimo" to zoomMinimo,
                        "focalEq" to focalEquivalente(c),
                        "fisicas" to fisicas
                    )
                )
            } catch (e: Exception) {
                // Câmera que não responde: ignora e segue para a próxima.
            }
        }
        return lista
    }

    private fun focalEquivalente(c: CameraCharacteristics): Double {
        val focais = c.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS) ?: return 0.0
        val sensor = c.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE) ?: return 0.0
        if (focais.isEmpty()) return 0.0
        val largura = sensor.width.toDouble()
        val altura = sensor.height.toDouble()
        val diagonal = sqrt(largura * largura + altura * altura)
        if (diagonal <= 0.0) return 0.0
        // 43,27 mm = diagonal do quadro de 35 mm.
        return focais[0].toDouble() * 43.27 / diagonal
    }

    // ---------- Liberações (tela "Preparar o celular") ----------

    private fun concedida(permissao: String): Boolean =
        checkSelfPermission(permissao) == PackageManager.PERMISSION_GRANTED

    private fun podeSobrepor(): Boolean = Settings.canDrawOverlays(this)

    private fun semEconomiaDeBateria(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun notificacoesLigadas(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.areNotificationsEnabled()
    }

    private fun permissaoDasFotos(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) Manifest.permission.READ_MEDIA_IMAGES
        else Manifest.permission.READ_EXTERNAL_STORAGE

    /**
     * Android 14+ em "Selecionar fotos": o sistema concede SÓ READ_MEDIA_VISUAL_USER_SELECTED e NEGA
     * READ_MEDIA_IMAGES. Sem ler esta permissão, o app vê "fotos" como false e não sabe por quê
     * (defeito de 21/12/2026 no Xiaomi: a tela "Informações do app" a cada toque no 0,6×).
     * Antes do Android 14 não existe: sempre false.
     */
    private fun fotosSelecionadas(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            concedida(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)

    /** Permissões pedidas em cada item; a primeira decide se está liberado. */
    private fun permissoesDe(chave: String): Array<String> = when (chave) {
        "camera" -> arrayOf(Manifest.permission.CAMERA)
        "microfone" -> arrayOf(Manifest.permission.RECORD_AUDIO)
        "localizacao" -> arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
        "fotos" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            arrayOf(Manifest.permission.READ_MEDIA_IMAGES, Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
        } else {
            arrayOf(permissaoDasFotos())
        }
        "notificacoes" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            emptyArray()
        }
        else -> emptyArray()
    }

    /** Bateria, temperatura e processador do Renova agora (medidor_consumo.dart). Só leitura, sem permissão. */
    private fun consumo(): Map<String, Any> {
        val b = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val energia = getSystemService(Context.POWER_SERVICE) as PowerManager
        val m = hashMapOf<String, Any>(
            "cpu_ms" to android.os.Process.getElapsedCpuTime(),
            "relogio_ms" to SystemClock.elapsedRealtime(),
            "economia" to energia.isPowerSaveMode,
            "tela_ligada" to energia.isInteractive
        )
        if (b != null) {
            val nivel = b.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val escala = b.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
            if (nivel >= 0 && escala > 0) m["bateria"] = nivel * 100 / escala
            val decimos = b.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, -1)
            if (decimos > 0) m["temp"] = decimos / 10.0
            m["carregando"] = b.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0
        }
        // 0 = normal … 6 = desligando por calor (Android 10+).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) m["termico"] = energia.currentThermalStatus
        return m
    }

    private fun estadoLiberacoes(): Map<String, Any> = hashMapOf<String, Any>(
        "camera" to concedida(Manifest.permission.CAMERA),
        "microfone" to concedida(Manifest.permission.RECORD_AUDIO),
        "localizacao" to concedida(Manifest.permission.ACCESS_FINE_LOCATION),
        "fotos" to concedida(permissaoDasFotos()),
        // Só informa (a chave "fotos" segue igual, é a que a tela "Preparar o celular" usa).
        "fotos_selecionadas" to fotosSelecionadas(),
        "notificacoes" to notificacoesLigadas(),
        "sobreposicao" to podeSobrepor(),
        "gerenciarMidia" to podeGerenciarMidia(),
        "bateria" to semEconomiaDeBateria(),
        "xiaomi" to ehXiaomi()
    )

    /**
     * Pede um item. Permissões comuns respondem "liberada", "negada" ou
     * "bloqueada" (negada com "não perguntar de novo": só nas configurações).
     * Telas do sistema respondem "aberta" (o Dart confere na volta) ou "falhou".
     */
    private fun pedirLiberacao(chave: String, result: MethodChannel.Result) {
        when (chave) {
            "camera", "microfone", "localizacao", "fotos" -> pedirEmTempoDeExecucao(permissoesDe(chave), result)
            "notificacoes" -> {
                val lista = permissoesDe(chave)
                if (lista.isNotEmpty() && !concedida(lista[0])) {
                    pedirEmTempoDeExecucao(lista, result)
                } else {
                    result.success(if (abrirNotificacoes()) "aberta" else "falhou")
                }
            }
            "sobreposicao" -> result.success(if (abrirSobreposicao()) "aberta" else "falhou")
            "gerenciarMidia" -> result.success(if (abrirGerenciarMidia()) "aberta" else "falhou")
            "bateria" -> result.success(if (abrirBateria()) "aberta" else "falhou")
            "inicioAutomatico" -> result.success(if (abrirInicioAutomatico()) "aberta" else "falhou")
            "janelasSegundoPlano" -> result.success(if (abrirOutrasPermissoesXiaomi()) "aberta" else "falhou")
            else -> result.success("falhou")
        }
    }

    private fun pedirEmTempoDeExecucao(lista: Array<String>, result: MethodChannel.Result) {
        if (lista.isEmpty() || concedida(lista[0])) {
            result.success("liberada")
            return
        }
        // Um pedido por vez: o anterior (se houver) fica como negado.
        resultadoPendente?.success("negada")
        resultadoPendente = result
        permissaoPrincipalPendente = lista[0]
        requestPermissions(lista, PEDIDO_PERMISSOES)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PEDIDO_PERMISSOES) return
        val resultado = resultadoPendente ?: return
        resultadoPendente = null
        val principal = permissaoPrincipalPendente
        val status = when {
            principal.isEmpty() || concedida(principal) -> "liberada"
            !shouldShowRequestPermissionRationale(principal) -> "bloqueada"
            else -> "negada"
        }
        try {
            resultado.success(status)
        } catch (e: Exception) {
        }
    }

    // ---------- Telas do sistema ----------

    /** Tenta cada tela em ordem; verdadeiro se alguma abriu. */
    private fun tentarAbrir(vararg intents: Intent): Boolean {
        for (intent in intents) {
            try {
                startActivity(intent)
                return true
            } catch (e: Exception) {
                // ActivityNotFoundException / SecurityException: tenta a próxima.
            }
        }
        return false
    }

    private fun detalhesDoApp(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))

    private fun abrirDetalhesApp(): Boolean = tentarAbrir(detalhesDoApp())

    /** "Gerenciar mídia" (Android 12+): deixa o Renova apagar as fotos que ele mesmo importou, sem confirmação. Antes do 12, não existe (vale como liberado). */
    private fun podeGerenciarMidia(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) android.provider.MediaStore.canManageMedia(this) else true

    private fun abrirGerenciarMidia(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) tentarAbrir(
            Intent(Settings.ACTION_REQUEST_MANAGE_MEDIA, Uri.parse("package:$packageName")),
            Intent(Settings.ACTION_REQUEST_MANAGE_MEDIA),
            detalhesDoApp()
        ) else false

    /** Apaga da galeria os ids pedidos (id do MediaStore, foto ou vídeo). Devolve os que saíram; os demais o Dart tenta pelo outro caminho. */
    private fun apagarMidias(ids: List<String>): List<String> {
        val feitos = ArrayList<String>()
        val tabelas = listOf(
            android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            android.provider.MediaStore.Video.Media.EXTERNAL_CONTENT_URI)
        for (id in ids) {
            val numero = id.toLongOrNull() ?: continue
            for (tabela in tabelas) {
                try {
                    val uri = android.content.ContentUris.withAppendedId(tabela, numero)
                    if (contentResolver.delete(uri, null, null) > 0) {
                        feitos.add(id)
                        break
                    }
                } catch (e: Exception) {
                    // Sem a liberação ou sem permissão sobre este arquivo: fica para o caminho com confirmação.
                }
            }
        }
        return feitos
    }

    /** Dos ids pedidos, os que ainda existem na galeria (foto ou vídeo, inclusive ainda sendo gravados). */
    private fun midiasExistentes(ids: List<String>): List<String> {
        val numeros = ids.mapNotNull { it.toLongOrNull() }
        if (numeros.isEmpty()) return emptyList()
        val achados = HashSet<String>()
        val tabelas = listOf(
            android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            android.provider.MediaStore.Video.Media.EXTERNAL_CONTENT_URI)
        val selecao = "${android.provider.MediaStore.MediaColumns._ID} IN (${numeros.joinToString(",") { "?" }})"
        val args = numeros.map { it.toString() }.toTypedArray()
        for (tabela in tabelas) {
            try {
                val cursor = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val extras = Bundle()
                    extras.putString(android.content.ContentResolver.QUERY_ARG_SQL_SELECTION, selecao)
                    extras.putStringArray(android.content.ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, args)
                    extras.putInt(android.provider.MediaStore.QUERY_ARG_MATCH_PENDING, android.provider.MediaStore.MATCH_INCLUDE)
                    contentResolver.query(tabela, arrayOf(android.provider.MediaStore.MediaColumns._ID), extras, null)
                } else {
                    contentResolver.query(tabela, arrayOf(android.provider.MediaStore.MediaColumns._ID), selecao, args, null)
                }
                cursor?.use { c ->
                    while (c.moveToNext()) achados.add(c.getLong(0).toString())
                }
            } catch (e: Exception) {
                // Sem permissão de leitura: não informa (a varredura não apaga às cegas).
            }
        }
        return ids.filter { achados.contains(it) }
    }

    /**
     * Ficha de cada id pedido que está na galeria: tamanho, datas, nome e pasta. A varredura confere a ficha
     * com a gravada na importação antes de apagar (se o Android reconstruir o catálogo, um id antigo pode
     * apontar para outra foto). Id que não está na galeria não vem.
     */
    private fun fichasDaGaleria(ids: List<String>): List<Map<String, Any?>> {
        val numeros = ids.mapNotNull { it.toLongOrNull() }
        if (numeros.isEmpty()) return emptyList()
        val saida = ArrayList<Map<String, Any?>>()
        val vistos = HashSet<String>()
        val tabelas = listOf(
            android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            android.provider.MediaStore.Video.Media.EXTERNAL_CONTENT_URI)
        val colunas = ArrayList(listOf("_id", "_size", "date_added", "datetaken", "_display_name", "_data", "bucket_display_name"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) colunas.add("relative_path")
        val projecao = colunas.toTypedArray()
        val selecao = "_id IN (${numeros.joinToString(",") { "?" }})"
        val args = numeros.map { it.toString() }.toTypedArray()
        for (tabela in tabelas) {
            try {
                val cursor = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val extras = Bundle()
                    extras.putString(android.content.ContentResolver.QUERY_ARG_SQL_SELECTION, selecao)
                    extras.putStringArray(android.content.ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, args)
                    extras.putInt(android.provider.MediaStore.QUERY_ARG_MATCH_PENDING, android.provider.MediaStore.MATCH_INCLUDE)
                    contentResolver.query(tabela, projecao, extras, null)
                } else {
                    contentResolver.query(tabela, projecao, selecao, args, null)
                }
                cursor?.use { c ->
                    fun texto(nome: String): String? {
                        val i = c.getColumnIndex(nome)
                        return if (i < 0 || c.isNull(i)) null else c.getString(i)
                    }
                    fun numero(nome: String): Long? {
                        val i = c.getColumnIndex(nome)
                        return if (i < 0 || c.isNull(i)) null else c.getLong(i)
                    }
                    while (c.moveToNext()) {
                        val id = numero("_id")?.toString() ?: continue
                        if (!vistos.add(id)) continue
                        val adicionada = numero("date_added")
                        val tomada = numero("datetaken")
                        saida.add(mapOf(
                            "id" to id,
                            "bytes" to numero("_size"),
                            // DATE_ADDED vem em segundos; DATE_TAKEN, em milissegundos.
                            "criadaEmMs" to adicionada?.let { it * 1000L },
                            "tomadaEmMs" to tomada?.takeIf { it > 0 },
                            "nome" to texto("_display_name"),
                            "caminhoRelativo" to texto("relative_path"),
                            "caminhoCompleto" to texto("_data"),
                            "pasta" to texto("bucket_display_name")
                        ))
                    }
                }
            } catch (e: Exception) {
                // Sem permissão de leitura: não informa (a varredura não apaga às cegas).
            }
        }
        return saida
    }

    private fun abrirSobreposicao(): Boolean = tentarAbrir(
        Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")),
        Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION),
        detalhesDoApp()
    )

    private fun abrirBateria(): Boolean = tentarAbrir(
        Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")),
        Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
        detalhesDoApp()
    )

    private fun abrirNotificacoes(): Boolean {
        val intents = ArrayList<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            intents.add(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            )
        }
        intents.add(detalhesDoApp())
        return tentarAbrir(*intents.toTypedArray())
    }

    /** Xiaomi/Redmi/POCO: "Início automático" na Segurança do MIUI/HyperOS. */
    private fun abrirInicioAutomatico(): Boolean = tentarAbrir(
        Intent().setComponent(
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")
        ),
        Intent("miui.intent.action.OP_AUTO_START").addCategory(Intent.CATEGORY_DEFAULT),
        detalhesDoApp()
    )

    /** Xiaomi: "Outras permissões" (janelas em segundo plano, tela de bloqueio…). */
    private fun abrirOutrasPermissoesXiaomi(): Boolean = tentarAbrir(
        Intent("miui.intent.action.APP_PERM_EDITOR")
            .setClassName("com.miui.securitycenter", "com.miui.permcenter.permissions.PermissionsEditorActivity")
            .putExtra("extra_pkgname", packageName),
        Intent("miui.intent.action.APP_PERM_EDITOR")
            .setClassName("com.miui.securitycenter", "com.miui.permcenter.permissions.AppPermissionsEditorActivity")
            .putExtra("extra_pkgname", packageName),
        Intent("miui.intent.action.APP_PERM_EDITOR").putExtra("extra_pkgname", packageName),
        detalhesDoApp()
    )
}
