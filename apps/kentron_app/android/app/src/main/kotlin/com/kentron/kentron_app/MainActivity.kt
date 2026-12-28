package com.kentron.kentron_app

import android.app.Activity
import android.os.Bundle
import android.app.ActivityManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.CalendarContract
import android.provider.ContactsContract
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kentron/memoria")
            .setMethodCallHandler { call, result ->
                if (call.method != "memoryInfo") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                val mi = ActivityManager.MemoryInfo()
                am.getMemoryInfo(mi)
                result.success(
                    mapOf(
                        "availMem" to mi.availMem,
                        "totalMem" to mi.totalMem,
                        "threshold" to mi.threshold,
                        "lowMemory" to mi.lowMemory,
                        "memoryClass" to am.memoryClass,
                        "largeMemoryClass" to am.largeMemoryClass,
                        "lowRamDevice" to am.isLowRamDevice,
                    )
                )
            }
        val canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kentron/nativo")
        canalNativo = canal
        canal
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "escolherContato" -> {
                        if (contatoPendente != null) {
                            result.error("contato", "já existe um picker aberto", null)
                            return@setMethodCallHandler
                        }
                        contatoPendente = result
                        val intent = Intent(
                            Intent.ACTION_PICK,
                            ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                        )
                        try {
                            startActivityForResult(intent, PICK_CONTACT)
                        } catch (erro: Exception) {
                            contatoPendente = null
                            result.error("contato", erro.message, null)
                        }
                    }
                    "abrirArquivo" -> {
                        try {
                            val arquivo = java.io.File(call.argument<String>("caminho") ?: "")
                            val endereco = FileProvider.getUriForFile(this, "$packageName.arquivos", arquivo)
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(endereco, call.argument<String>("tipo"))
                                // Só leitura, e só deste arquivo.
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: ActivityNotFoundException) {
                            result.success(false)
                        } catch (erro: Exception) {
                            result.error("arquivo", erro.message, null)
                        }
                    }
                    "manterTelaAcesa" -> {
                        val sinal = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        if (call.arguments == true) window.addFlags(sinal) else window.clearFlags(sinal)
                        result.success(null)
                    }
                    "consumirIcsRecebido" -> {
                        val texto = icsPendente
                        icsPendente = null
                        result.success(texto)
                    }
                    "adicionarAoCalendario" -> {
                        try {
                            val titulo = call.argument<String>("titulo") ?: ""
                            val descricao = call.argument<String>("descricao") ?: ""
                            val diaInteiro = call.argument<Boolean>("diaInteiro") ?: false
                            val inicio = call.argument<Number>("inicioMs")?.toLong()
                            val fim = call.argument<Number>("fimMs")?.toLong()
                            val intent = Intent(Intent.ACTION_INSERT).apply {
                                data = CalendarContract.Events.CONTENT_URI
                                putExtra(CalendarContract.Events.TITLE, titulo)
                                putExtra(CalendarContract.Events.DESCRIPTION, descricao)
                                if (inicio != null) putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, inicio)
                                if (fim != null) putExtra(CalendarContract.EXTRA_EVENT_END_TIME, fim)
                                putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, diaInteiro)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (erro: Exception) {
                            result.error("calendario", erro.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private var contatoPendente: MethodChannel.Result? = null
    private var icsPendente: String? = null
    private var canalNativo: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        capturarIcs(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        capturarIcs(intent)
        if (icsPendente != null) canalNativo?.invokeMethod("icsRecebido", null)
    }

    private fun capturarIcs(intent: Intent?) {
        if (intent == null) return
        val acao = intent.action
        if (acao != Intent.ACTION_VIEW && acao != Intent.ACTION_SEND) return
        var texto: String? = null
        val uri: Uri? = if (acao == Intent.ACTION_VIEW) {
            intent.data
        } else {
            intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
                ?: (intent.extras?.get(Intent.EXTRA_STREAM) as? Uri)
        }
        if (uri != null) {
            try {
                contentResolver.openInputStream(uri)?.use { entrada ->
                    val saida = java.io.ByteArrayOutputStream()
                    val bloco = ByteArray(8192)
                    var total = 0
                    while (true) {
                        val lidos = entrada.read(bloco)
                        if (lidos < 0) break
                        total += lidos
                        if (total > LIMITE_ICS) return@use
                        saida.write(bloco, 0, lidos)
                    }
                    texto = saida.toString(Charsets.UTF_8.name())
                }
            } catch (_: Exception) {
                texto = null
            }
        }
        if (texto == null) {
            val extra = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            if (extra != null && extra.contains("BEGIN:VCALENDAR")) texto = extra.trim()
        }
        if (texto != null && texto.contains("BEGIN:VCALENDAR")) {
            icsPendente = texto
        }
    }

    @Deprecated("Activity result do picker de contato (Android)")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_CONTACT) return
        val resultado = contatoPendente ?: return
        contatoPendente = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            resultado.success(null)
            return
        }
        try {
            // Só o URI devolvido pelo picker (com permissão temporária dele): o
            // app não declara READ_CONTACTS e não varre a agenda inteira.
            val uri = data.data!!
            var nome = ""
            val telefones = LinkedHashSet<String>()
            val emails = LinkedHashSet<String>()
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idxNome = cursor.getColumnIndex(ContactsContract.Contacts.DISPLAY_NAME)
                    if (idxNome >= 0) nome = cursor.getString(idxNome) ?: ""
                    val idxMime = cursor.getColumnIndex(ContactsContract.Contacts.Data.MIMETYPE)
                    val mime = if (idxMime >= 0) cursor.getString(idxMime) else null
                    val idxValor = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
                    if (idxValor >= 0) {
                        val valor = cursor.getString(idxValor)?.takeIf { it.isNotBlank() }
                        if (valor != null) {
                            if (mime == ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE) {
                                emails.add(valor)
                            } else {
                                telefones.add(valor)
                            }
                        }
                    }
                }
            }
            if (nome.isBlank()) {
                resultado.error("contato", "contato sem nome", null)
            } else {
                resultado.success(
                    mapOf(
                        "nome" to nome,
                        "telefones" to telefones.toList(),
                        "emails" to emails.toList(),
                    )
                )
            }
        } catch (erro: Exception) {
            resultado.error("contato", erro.message, null)
        }
    }

    companion object {
        private const val PICK_CONTACT = 9001
        private const val LIMITE_ICS = 8 * 1024 * 1024
    }
}
