package app.maestro.maestro

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Hosts the M4A export channel. Encoding runs on a worker thread so a long
 * track never freezes the UI; the reply lands back on the platform thread.
 */
class MainActivity : FlutterActivity() {

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "maestro/m4a"
        ).setMethodCallHandler { call, result ->
            if (call.method != "encode") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val wavPath = call.argument<String>("wavPath")
            val bitRate = call.argument<Int>("bitRate") ?: 192000
            if (wavPath == null) {
                result.error("bad-args", "محتاج مسار الـWAV", null)
                return@setMethodCallHandler
            }
            worker.execute {
                try {
                    val outPath = wavPath.substring(0, wavPath.length - 4) + ".m4a"
                    val out = M4aEncoder().encode(wavPath, outPath, bitRate)
                    val size = File(out).length()
                    main.post { result.success(mapOf("path" to out, "bytes" to size)) }
                } catch (e: Exception) {
                    main.post { result.error("encode-failed", e.message ?: "فشل الترميز", null) }
                }
            }
        }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }
}
