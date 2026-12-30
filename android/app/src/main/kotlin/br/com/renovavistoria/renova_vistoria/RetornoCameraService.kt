package br.com.renovavistoria.renova_vistoria

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.database.ContentObserver
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.MediaStore
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

/**
 * Bolha "Voltar ao Renova" por cima da câmera do celular, mais a mesma ação
 * na notificação (funciona mesmo se o celular bloquear a bolha). Conta as
 * fotos novas na galeria e mostra na bolha e na notificação. NUNCA volta
 * sozinho: quem decide a hora de voltar é o vistoriador. O serviço é parado
 * pelo app quando ele volta para a frente.
 */
class RetornoCameraService : Service() {

    companion object {
        private const val CANAL = "retorno_camera"
        private const val NOTIFICACAO_ID = 4711

        /** Serviço no ar (para o Dart armar o ditado do plano B). */
        @Volatile var instancia: RetornoCameraService? = null
            private set

        /** Ponte para o Dart (MainActivity liga): eventos do ditado e "foto nova". */
        @Volatile var aoEvento: ((String, Map<String, Any?>) -> Unit)? = null

        /** O Dart pediu o ditado antes de o serviço subir: arma assim que subir. */
        @Volatile var armarAoIniciar = false
        @Volatile var ouvirAoIniciar = true
    }

    /** Quando este serviço subiu (relógio do aparelho ligado), para saber se é de antes da volta ao app. */
    @Volatile var noArDesde: Long = 0L
        private set

    private var ditado: DitadoNativo? = null

    private fun emitir(evento: String, dados: Map<String, Any?>) {
        handler.post {
            try { aoEvento?.invoke(evento, dados) } catch (e: Exception) { }
        }
    }

    /** Liga o ditado do plano B (Android 13+). Falso = não dá neste aparelho. */
    fun armarDitado(ouvirAgora: Boolean): Boolean {
        val d = ditado ?: DitadoNativo(this) { e, m -> emitir(e, m) }.also { ditado = it }
        return d.armar(ouvirAgora)
    }

    fun desarmarDitado() {
        ditado?.desarmar()
    }

    fun ditadoOuvindo(): Boolean = ditado?.ouvindo == true

    private val handler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var bolha: View? = null
    private var textoContador: TextView? = null
    private var textoAjuda: TextView? = null
    private var observador: ContentObserver? = null

    // Segundos (mesma unidade de MediaStore DATE_ADDED).
    private var inicioSegundos: Long = 0L
    private var fotos: Int = 0
    private var ativo = false

    // Se o app não vier para a frente logo após o toque, a bolha ensina a usar a notificação.
    private val dicaNotificacao = Runnable {
        textoAjuda?.visibility = View.VISIBLE
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // startForeground precisa vir logo, senão o Android derruba o app.
        iniciarPrimeiroPlano()
        instancia = this
        if (!ativo) {
            ativo = true
            noArDesde = SystemClock.elapsedRealtime()
            inicioSegundos = System.currentTimeMillis() / 1000L
            fotos = 0
            if (armarAoIniciar) {
                armarAoIniciar = false
                val ouvir = ouvirAoIniciar
                handler.post { if (!armarDitado(ouvir)) emitir("ditadoNativoIndisponivel", emptyMap()) }
            }
            // Sem permissão de sobreposição fica só a notificação com "Voltar ao Renova".
            if (podeSobrepor()) mostrarBolha()
            observarGaleria()
        }
        return START_NOT_STICKY
    }

    /**
     * O vistoriador fechou o Renova (tirou da lista de apps abertos) com a câmera do celular na frente: a bolha, a
     * notificação e o microfone saem junto. Antes ficavam presos na tela, porque só o Dart sabia parar o serviço
     * (Tiago, 25/12/2026). As fotos já tiradas entram no item na próxima abertura (a saída fica gravada no disco).
     */
    override fun onTaskRemoved(rootIntent: Intent?) {
        ditado?.desarmar()
        removerBolha()
        @Suppress("DEPRECATION")
        stopForeground(true)
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        ditado?.desarmar()
        ditado = null
        if (instancia === this) instancia = null
        handler.removeCallbacks(dicaNotificacao)
        handler.removeCallbacks(recontagem)
        observador?.let {
            try {
                contentResolver.unregisterContentObserver(it)
            } catch (e: Exception) {
            }
        }
        observador = null
        removerBolha()
        ativo = false
        super.onDestroy()
    }

    private fun podeSobrepor(): Boolean = Settings.canDrawOverlays(this)

    // ---------- Notificação / primeiro plano ----------

    private fun iniciarPrimeiroPlano() {
        val gerenciador = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel(CANAL, "Voltar da câmera", NotificationManager.IMPORTANCE_LOW)
            canal.description = "Botão para voltar ao Renova depois de fotografar"
            canal.setShowBadge(false)
            gerenciador.createNotificationChannel(canal)
        }
        val notificacao = montarNotificacao()
        // Com o microfone liberado, o serviço também é do tipo "microfone": o ditado do Renova continua ouvindo
        // enquanto a câmera do celular está na frente. Sem a permissão o tipo microfone derrubaria o app.
        val microfone = checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            var tipo = ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            if (microfone) tipo = tipo or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            startForeground(NOTIFICACAO_ID, notificacao, tipo)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            startForeground(NOTIFICACAO_ID, notificacao,
                if (microfone) ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE else 0)
        } else {
            startForeground(NOTIFICACAO_ID, notificacao)
        }
    }

    private fun montarNotificacao(): Notification {
        // PendingIntent de Activity direto (sem passar pelo serviço): o Android 12+
        // bloqueia "trampolim" de notificação, e assim o toque traz o app na hora.
        val abrir = PendingIntent.getActivity(
            this,
            0,
            intentDoApp(),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val voltar = Notification.Action.Builder(
            Icon.createWithResource(this, android.R.drawable.ic_menu_revert),
            "Voltar ao Renova",
            abrir
        ).build()

        val builder: Notification.Builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CANAL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        return builder
            .setContentTitle(if (fotos == 0) "Câmera do celular aberta" else "${textoFotos()} para a vistoria")
            .setContentText("Quando terminar, toque em \"Voltar ao Renova\"")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentIntent(abrir)
            .addAction(voltar)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .build()
    }

    private fun atualizarNotificacao() {
        try {
            val gerenciador = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            gerenciador.notify(NOTIFICACAO_ID, montarNotificacao())
        } catch (e: Exception) {
        }
    }

    /** Traz a MESMA tela do app para a frente (sem recriar). */
    private fun intentDoApp(): Intent =
        Intent(this, MainActivity::class.java).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
        )

    // ---------- Bolha ----------

    private fun dp(valor: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, valor.toFloat(), resources.displayMetrics).toInt()

    private fun mostrarBolha() {
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = wm

        val fundo = GradientDrawable()
        fundo.setColor(Color.parseColor("#0B1650"))
        fundo.cornerRadius = dp(26).toFloat()
        fundo.setStroke(dp(2), Color.parseColor("#F26B1D"))

        val caixa = LinearLayout(this)
        caixa.orientation = LinearLayout.VERTICAL
        caixa.gravity = Gravity.CENTER
        caixa.background = fundo
        caixa.setPadding(dp(18), dp(10), dp(18), dp(10))
        caixa.elevation = dp(8).toFloat()

        val titulo = TextView(this)
        titulo.text = "← Voltar ao Renova"
        titulo.setTextColor(Color.WHITE)
        titulo.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
        titulo.typeface = Typeface.DEFAULT_BOLD
        titulo.gravity = Gravity.CENTER

        // Contador em pílula laranja: quantas fotos novas já foram tiradas.
        val fundoContador = GradientDrawable()
        fundoContador.setColor(Color.parseColor("#F26B1D"))
        fundoContador.cornerRadius = dp(12).toFloat()
        val contador = TextView(this)
        contador.setTextColor(Color.WHITE)
        contador.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
        contador.typeface = Typeface.DEFAULT_BOLD
        contador.gravity = Gravity.CENTER
        contador.background = fundoContador
        contador.setPadding(dp(10), dp(2), dp(10), dp(2))
        val margem = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        )
        margem.topMargin = dp(6)
        contador.layoutParams = margem
        textoContador = contador

        val ajuda = TextView(this)
        ajuda.text = "Não voltou? Use a notificação"
        ajuda.setTextColor(Color.parseColor("#C9D0EA"))
        ajuda.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
        ajuda.gravity = Gravity.CENTER
        ajuda.visibility = View.GONE
        textoAjuda = ajuda

        caixa.addView(titulo)
        caixa.addView(contador)
        caixa.addView(ajuda)
        atualizarContador()

        val tipo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            tipo,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.TOP or Gravity.START
        params.x = dp(16)
        params.y = dp(120)

        caixa.setOnTouchListener(ArrastarOuTocar(params))

        try {
            wm.addView(caixa, params)
            bolha = caixa
        } catch (e: Exception) {
            // Celular bloqueou a bolha: segue só com a notificação.
            bolha = null
            textoContador = null
            textoAjuda = null
        }
    }

    /** Arrasta a bolha; toque sem arrastar volta ao app. */
    private inner class ArrastarOuTocar(
        private val params: WindowManager.LayoutParams
    ) : View.OnTouchListener {
        private var xInicial = 0
        private var yInicial = 0
        private var toqueX = 0f
        private var toqueY = 0f
        private var arrastou = false

        override fun onTouch(v: View, evento: MotionEvent): Boolean {
            when (evento.action) {
                MotionEvent.ACTION_DOWN -> {
                    xInicial = params.x
                    yInicial = params.y
                    toqueX = evento.rawX
                    toqueY = evento.rawY
                    arrastou = false
                    v.alpha = 0.8f
                    return true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = evento.rawX - toqueX
                    val dy = evento.rawY - toqueY
                    if (!arrastou && (abs(dx) > dp(8) || abs(dy) > dp(8))) arrastou = true
                    if (arrastou) {
                        params.x = xInicial + dx.toInt()
                        params.y = yInicial + dy.toInt()
                        try {
                            windowManager?.updateViewLayout(v, params)
                        } catch (e: Exception) {
                        }
                    }
                    return true
                }
                MotionEvent.ACTION_UP -> {
                    v.alpha = 1f
                    if (!arrastou) {
                        v.performClick()
                        voltarAoApp()
                    }
                    return true
                }
                MotionEvent.ACTION_CANCEL -> {
                    v.alpha = 1f
                    return true
                }
            }
            return false
        }
    }

    private fun textoFotos(): String = when (fotos) {
        0 -> "Nenhuma foto nova"
        1 -> "1 foto nova"
        else -> "$fotos fotos novas"
    }

    private fun atualizarContador() {
        textoContador?.text = if (fotos == 0) "Nenhuma foto nova ainda" else "📷 ${textoFotos()}"
    }

    private fun removerBolha() {
        val v = bolha ?: return
        bolha = null
        textoContador = null
        textoAjuda = null
        try {
            windowManager?.removeView(v)
        } catch (e: Exception) {
        }
    }

    // ---------- Galeria ----------

    private fun observarGaleria() {
        val obs = object : ContentObserver(handler) {
            // A galeria avisa várias vezes por foto: conta uma vez, depois que os avisos param.
            override fun onChange(selfChange: Boolean) {
                recontarJaJa()
            }

            override fun onChange(selfChange: Boolean, uri: Uri?) {
                recontarJaJa()
            }
        }
        observador = obs
        try {
            contentResolver.registerContentObserver(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                true,
                obs
            )
        } catch (e: Exception) {
            observador = null
        }
    }

    /** Só as fotos da câmera (DCIM, sem prints): print e WhatsApp não contam nem religam o ditado. */
    private fun contarFotosNovas(): Int {
        return try {
            val soCamera = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
            val selecao = if (soCamera) {
                "${MediaStore.Images.Media.DATE_ADDED} >= ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} LIKE 'DCIM/%' " +
                    "AND ${MediaStore.MediaColumns.RELATIVE_PATH} NOT LIKE '%creenshot%'"
            } else {
                "${MediaStore.Images.Media.DATE_ADDED} >= ?"
            }
            contentResolver.query(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                arrayOf(MediaStore.Images.Media._ID),
                selecao,
                arrayOf(inicioSegundos.toString()),
                null
            )?.use { it.count } ?: 0
        } catch (e: Exception) {
            // Sem permissão de leitura das fotos: só não conta.
            0
        }
    }

    private val recontagem = Runnable { recontar() }

    private fun recontarJaJa() {
        handler.removeCallbacks(recontagem)
        handler.postDelayed(recontagem, 400L)
    }

    private fun recontar() {
        if (!ativo) return
        val n = contarFotosNovas()
        if (n == fotos) return
        val novas = n > fotos
        fotos = n
        if (novas) {
            // Foto nova da câmera do celular: o ditado parado pelo silêncio volta sozinho (regra do Tiago).
            ditado?.fotoNova()
            emitir("fotoNova", mapOf("total" to n))
        }
        atualizarContador()
        atualizarNotificacao()
    }

    // ---------- Voltar ----------

    /**
     * Traz a tarefa do app para a frente na hora. A bolha e o serviço só somem
     * quando o app de fato voltar (ele chama "parar"); se o celular bloquear a
     * volta, a bolha continua ali e avisa para usar a notificação.
     */
    private fun voltarAoApp() {
        try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.appTasks.firstOrNull()?.moveToFront()
        } catch (e: Exception) {
        }
        try {
            startActivity(intentDoApp())
        } catch (e: Exception) {
        }
        handler.removeCallbacks(dicaNotificacao)
        handler.postDelayed(dicaNotificacao, 1500L)
    }
}
