package br.com.renovavistoria.renova_vistoria

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import java.io.IOException
import java.io.OutputStream

/**
 * Plano B do ditado com a câmera do celular na frente (Tiago, 20/12/2026).
 *
 * Com outro app na frente, o reconhecedor de voz do Google não recebe o microfone (o Android só libera o
 * microfone em segundo plano para quem tem serviço de primeiro plano do tipo microfone, e o Renova tem).
 * Então o próprio Renova grava o áudio (AudioRecord, dentro do serviço "Voltar ao Renova") e entrega o
 * áudio ao reconhecedor do aparelho, que transcreve no celular (Android 13+). O áudio não é guardado.
 *
 * Regra do microfone: para depois de 5 s sem fala reconhecida; parado, volta sozinho quando chega uma foto
 * nova da câmera ([fotoNova]). Só o Renova (Dart) desarma.
 */
class DitadoNativo(private val ctx: Context, private val aoEvento: (String, Map<String, Any?>) -> Unit) {

    companion object {
        private const val TAXA = 16000
        private const val SILENCIO_MS = 5000L

        fun disponivel(ctx: Context): Boolean =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                SpeechRecognizer.isRecognitionAvailable(ctx)
    }

    private val handler = Handler(Looper.getMainLooper())
    private var gravador: AudioRecord? = null
    private var bomba: Thread? = null
    @Volatile private var saida: OutputStream? = null
    private var reconhecedor: SpeechRecognizer? = null
    private var noAparelho = true
    private var baixouModelo = false

    var armado = false
        private set
    var ouvindo = false
        private set
    private var ultimaFala = 0L
    private var trecho = -1
    private var falhasSeguidas = 0

    private val vigia = object : Runnable {
        override fun run() {
            if (!ouvindo) return
            if (System.currentTimeMillis() - ultimaFala >= SILENCIO_MS) {
                pararMicrofone("silencio")
                return
            }
            handler.postDelayed(this, 500L)
        }
    }

    /**
     * Arma o ditado. [ouvirAgora]: o microfone já estava aberto no Renova e continua aberto; falso = ele
     * tinha parado pelo silêncio e só liga na próxima foto. Falso no retorno = não dá neste aparelho (o Dart
     * usa o plano A).
     */
    fun armar(ouvirAgora: Boolean): Boolean {
        if (!disponivel(ctx)) return false
        if (ctx.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return false
        armado = true
        if (ouvirAgora && !ligar()) tentarDeNovo(1)
        return true
    }

    /** O microfone ainda estava com o reconhecedor do Google (acabou de ser solto): tenta mais 4 vezes, a cada 300 ms. */
    private fun tentarDeNovo(vez: Int) {
        handler.postDelayed({
            if (armado && !ouvindo && !ligar()) {
                if (vez < 4) tentarDeNovo(vez + 1) else aoEvento("ditadoParou", mapOf("motivo" to "nao_abriu"))
            }
        }, 300L)
    }

    /** Desarma de vez (o vistoriador tocou no microfone, ou o Renova voltou para a frente). */
    fun desarmar() {
        armado = false
        pararMicrofone(null)
    }

    /** Foto nova da câmera do celular: armado e parado, liga de novo; ouvindo, dá mais 5 s. */
    fun fotoNova() {
        if (!armado) return
        if (ouvindo) {
            ultimaFala = System.currentTimeMillis()
            return
        }
        if (ligar()) aoEvento("ditadoReiniciou", emptyMap())
    }

    private fun ligar(): Boolean {
        if (ouvindo) {
            ultimaFala = System.currentTimeMillis()
            return true
        }
        val minimo = AudioRecord.getMinBufferSize(TAXA, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (minimo <= 0) return false
        val rec = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION, TAXA,
                AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(minimo, TAXA * 2)
            )
        } catch (e: Exception) {
            null
        } ?: return false
        if (rec.state != AudioRecord.STATE_INITIALIZED) {
            rec.release()
            return false
        }
        try {
            rec.startRecording()
        } catch (e: Exception) {
            rec.release()
            return false
        }
        // startRecording pode não lançar e mesmo assim não gravar (microfone ocupado ou negado pelo sistema).
        if (rec.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
            rec.release()
            return false
        }
        gravador = rec
        ouvindo = true
        falhasSeguidas = 0
        ultimaFala = System.currentTimeMillis()
        bombear(rec)
        abrirTrecho()
        handler.removeCallbacks(vigia)
        handler.postDelayed(vigia, 500L)
        aoEvento("ditadoOuvindo", mapOf("ouvindo" to true))
        return true
    }

    /** Lê o microfone sem parar e escreve no trecho atual (entre um trecho e outro, o áudio é descartado). */
    private fun bombear(rec: AudioRecord) {
        val t = Thread {
            val buffer = ByteArray(3200) // 100 ms
            while (ouvindo && gravador === rec) {
                val n = try { rec.read(buffer, 0, buffer.size) } catch (e: Exception) { -1 }
                if (n <= 0) {
                    try { Thread.sleep(20) } catch (e: InterruptedException) { break }
                    continue
                }
                val s = saida ?: continue
                try {
                    s.write(buffer, 0, n)
                } catch (e: IOException) {
                    // O reconhecedor fechou este trecho: espera o próximo.
                    if (saida === s) saida = null
                }
            }
        }
        t.isDaemon = true
        t.start()
        bomba = t
    }

    private fun criarReconhecedor(): SpeechRecognizer {
        reconhecedor?.let { return it }
        val r = if (noAparelho && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(ctx)
        ) {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(ctx)
        } else {
            noAparelho = false
            SpeechRecognizer.createSpeechRecognizer(ctx)
        }
        r.setRecognitionListener(ouvinte)
        reconhecedor = r
        return r
    }

    private fun intencao(leitura: ParcelFileDescriptor): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "pt-BR")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, ctx.packageName)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, leitura)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, TAXA)
            }
            // Pausas para pensar não encerram o trecho cedo demais (quem desliga é a regra dos 5 s).
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 4000L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 4000L)
        }

    private fun abrirTrecho() {
        if (!ouvindo) return
        try {
            fecharSaida()
            val tubo = ParcelFileDescriptor.createPipe()
            trecho++
            val r = criarReconhecedor()
            r.startListening(intencao(tubo[0]))
            // O reconhecedor recebeu a ponta de leitura; a nossa cópia pode fechar.
            try { tubo[0].close() } catch (e: Exception) { }
            saida = ParcelFileDescriptor.AutoCloseOutputStream(tubo[1])
        } catch (e: Exception) {
            falhasSeguidas++
            reabrirDepois()
        }
    }

    private fun reabrirDepois() {
        if (!ouvindo) return
        val espera = minOf(1500L, 200L * (falhasSeguidas + 1))
        handler.postDelayed({ if (ouvindo) abrirTrecho() }, espera)
    }

    private fun fecharSaida() {
        val s = saida
        saida = null
        try { s?.close() } catch (e: Exception) { }
    }

    private val ouvinte = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}

        override fun onPartialResults(partialResults: Bundle?) = entregar(partialResults, false)

        override fun onResults(results: Bundle?) {
            entregar(results, true)
            // Trecho encerrado: abre outro na hora (o microfone continua gravando).
            handler.post { abrirTrecho() }
        }

        override fun onError(error: Int) {
            if (!ouvindo) return
            when (error) {
                SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> {
                    armado = false
                    pararMicrofone("sem_permissao")
                    return
                }
                SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED, SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> {
                    // Português do reconhecedor do aparelho ainda não baixado: pede o download (para a próxima)
                    // e segue agora pelo reconhecedor padrão do celular, com o mesmo áudio.
                    if (noAparelho) {
                        if (!baixouModelo && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            baixouModelo = true
                            try { reconhecedor?.triggerModelDownload(intencaoSemAudio()) } catch (e: Exception) { }
                        }
                        noAparelho = false
                        try { reconhecedor?.destroy() } catch (e: Exception) { }
                        reconhecedor = null
                    }
                }
                SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> {}
                else -> falhasSeguidas++
            }
            if (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY || error == SpeechRecognizer.ERROR_CLIENT) {
                try { reconhecedor?.destroy() } catch (e: Exception) { }
                reconhecedor = null
            }
            reabrirDepois()
        }
    }

    private fun intencaoSemAudio(): Intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, "pt-BR")
    }

    private fun entregar(b: Bundle?, final: Boolean) {
        val palavras = b?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim() ?: return
        if (palavras.isEmpty()) return
        ultimaFala = System.currentTimeMillis()
        falhasSeguidas = 0
        aoEvento("ditado", mapOf("trecho" to trecho, "palavras" to palavras, "final" to final))
    }

    private fun pararMicrofone(motivo: String?) {
        val estava = ouvindo
        ouvindo = false
        handler.removeCallbacks(vigia)
        fecharSaida()
        try { reconhecedor?.cancel() } catch (e: Exception) { }
        try { reconhecedor?.destroy() } catch (e: Exception) { }
        reconhecedor = null
        val rec = gravador
        gravador = null
        try { rec?.stop() } catch (e: Exception) { }
        try { rec?.release() } catch (e: Exception) { }
        bomba = null
        if (estava) aoEvento("ditadoParou", mapOf("motivo" to (motivo ?: "renova")))
    }
}
