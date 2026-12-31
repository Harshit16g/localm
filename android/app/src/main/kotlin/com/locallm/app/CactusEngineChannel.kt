package com.locallm.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

/**
 * Lazy, low-RAM Flutter MethodChannel bridge for Cactus Compute native models
 * (Needle 3, Whistle, Mirage).
 *
 * Guarantees:
 * - Zero native memory touched at app boot (library loads only on first call).
 * - All inference runs off the UI thread on a single dedicated worker executor.
 * - Automatic idle unload after [IDLE_UNLOAD_SECONDS] releases resident RAM.
 * - Immediate unload hook on Android `onTrimMemory`.
 */
class CactusEngineChannel(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "com.locallm.app/cactus"
        private const val TAG = "LocaLLMCactus"
        private const val IDLE_UNLOAD_SECONDS = 75L

        private val MODEL_FILES = mapOf(
            "needle" to "needle3.cact",
            "whistle" to "whistle.cact",
            "mirage" to "mirage.cact",
        )

        @Volatile
        private var isNativeLoaded = false

        @JvmStatic external fun nativeLoadModel(modelBytes: ByteArray): Int
        @JvmStatic external fun nativeModelsMask(): Int
        @JvmStatic external fun nativeLastError(): String
        @JvmStatic external fun nativeInitNeedle(systemPrompt: String, toolsJson: String): Int
        @JvmStatic external fun nativeCompleteNeedle(query: String, maxTokens: Int): String
        @JvmStatic external fun nativeEmbedText(input: String): FloatArray
        @JvmStatic external fun nativeTranscribeWhistle(
            pcmSamples: FloatArray,
            language: String?,
            keywords: String?,
            wordTimestamps: Boolean,
        ): String
        @JvmStatic external fun nativeDescribeMirage(
            rgbBytes: ByteArray,
            width: Int,
            height: Int,
            optionsJson: String?,
            language: String?,
            keywords: String?,
        ): String
        @JvmStatic external fun nativeSetThreads(threads: Int)
        @JvmStatic external fun nativeReset()
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val scheduler = Executors.newSingleThreadScheduledExecutor()
    private val loadedModels = mutableSetOf<String>()

    @Volatile
    private var idleUnloadFuture: ScheduledFuture<*>? = null

    @Volatile
    private var needleInitialized = false

    private fun scheduleIdleUnload() {
        idleUnloadFuture?.cancel(false)
        idleUnloadFuture = scheduler.schedule({
            worker.execute { releaseAllLocked("idle_ttl") }
        }, IDLE_UNLOAD_SECONDS, TimeUnit.SECONDS)
    }

    private fun ensureNativeLoaded(): Boolean {
        if (isNativeLoaded) return true
        return try {
            System.loadLibrary("cactus_bridge")
            isNativeLoaded = true
            val threads = Runtime.getRuntime().availableProcessors().coerceIn(2, 4)
            nativeSetThreads(threads)
            Log.i(TAG, "Loaded libcactus_bridge lazily (threads=$threads)")
            true
        } catch (t: Throwable) {
            Log.e(TAG, "Failed loading libcactus_bridge", t)
            false
        }
    }

    private fun findModelFile(key: String): File? {
        val fileName = MODEL_FILES[key] ?: return null
        val candidates = listOfNotNull(
            File(context.filesDir, "models/$fileName"),
            context.getExternalFilesDir(null)?.let { File(it, "models/$fileName") },
            File("/sdcard/cactus/$fileName"),
        )
        return candidates.firstOrNull { it.exists() && it.canRead() }
    }

    private fun ensureModelLoaded(key: String): Boolean {
        if (loadedModels.contains(key)) return true
        if (!ensureNativeLoaded()) return false
        val file = findModelFile(key) ?: return false
        val bytes = file.readBytes()
        val rc = nativeLoadModel(bytes)
        if (rc >= 0) {
            loadedModels.add(key)
            Log.i(TAG, "Loaded $key (${bytes.size / (1024 * 1024)} MB)")
            return true
        }
        Log.e(TAG, "nativeLoadModel($key) failed rc=$rc err=${nativeLastError()}")
        return false
    }

    private fun releaseAllLocked(reason: String) {
        if (!isNativeLoaded && loadedModels.isEmpty()) return
        try {
            nativeReset()
        } catch (t: Throwable) {
            Log.w(TAG, "nativeReset failed ($reason)", t)
        }
        loadedModels.clear()
        needleInitialized = false
        Log.i(TAG, "Released Cactus models ($reason)")
    }

    fun onTrimMemory(level: Int) {
        worker.execute { releaseAllLocked("trim_memory_$level") }
    }

    fun dispose() {
        idleUnloadFuture?.cancel(false)
        worker.execute { releaseAllLocked("dispose") }
        scheduler.shutdownNow()
        worker.shutdown()
    }

    private fun replyOk(result: MethodChannel.Result, value: Any?) {
        mainHandler.post { result.success(value) }
    }

    private fun replyErr(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post { result.error(code, message, null) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                worker.execute {
                    val available = MODEL_FILES.mapValues { (k, _) -> findModelFile(k) != null }
                    replyOk(
                        result,
                        mapOf(
                            "nativeLoaded" to isNativeLoaded,
                            "loadedModels" to loadedModels.toList(),
                            "availableWeights" to available,
                            "modelsMask" to if (isNativeLoaded) nativeModelsMask() else 0,
                        ),
                    )
                }
            }

            "unload" -> {
                worker.execute {
                    idleUnloadFuture?.cancel(false)
                    releaseAllLocked("manual_unload")
                    replyOk(result, true)
                }
            }

            "setThreads" -> {
                val threads = (call.argument<Int>("threads") ?: 2).coerceIn(1, 8)
                worker.execute {
                    if (ensureNativeLoaded()) {
                        nativeSetThreads(threads)
                    }
                    replyOk(result, true)
                }
            }

            "initNeedle" -> {
                val systemPrompt = call.argument<String>("systemPrompt") ?: ""
                val toolsJson = call.argument<String>("toolsJson") ?: "[]"
                worker.execute {
                    if (!ensureModelLoaded("needle")) {
                        replyErr(result, "MODEL_MISSING", "needle3.cact not found in app models dir or /sdcard/cactus/")
                        return@execute
                    }
                    val rc = nativeInitNeedle(systemPrompt, toolsJson)
                    needleInitialized = rc >= 0
                    scheduleIdleUnload()
                    if (needleInitialized) {
                        replyOk(result, true)
                    } else {
                        replyErr(result, "INIT_FAILED", nativeLastError())
                    }
                }
            }

            "completeNeedle" -> {
                val query = call.argument<String>("query") ?: ""
                val maxTokens = (call.argument<Int>("maxTokens") ?: 192).coerceIn(16, 1024)
                val systemPrompt = call.argument<String>("systemPrompt")
                val toolsJson = call.argument<String>("toolsJson")
                worker.execute {
                    if (!ensureModelLoaded("needle")) {
                        replyErr(result, "MODEL_MISSING", "needle3.cact not found")
                        return@execute
                    }
                    if (!needleInitialized && systemPrompt != null && toolsJson != null) {
                        val rc = nativeInitNeedle(systemPrompt, toolsJson)
                        needleInitialized = rc >= 0
                    }
                    val json = nativeCompleteNeedle(query, maxTokens)
                    scheduleIdleUnload()
                    replyOk(result, json)
                }
            }

            "embedText" -> {
                val text = call.argument<String>("text") ?: ""
                worker.execute {
                    if (!ensureModelLoaded("needle")) {
                        replyErr(result, "MODEL_MISSING", "needle3.cact not found")
                        return@execute
                    }
                    val vec = nativeEmbedText(text)
                    scheduleIdleUnload()
                    replyOk(result, vec.toList())
                }
            }

            "transcribeWhistle" -> {
                val pcmList = call.argument<DoubleArray>("pcm")
                val language = call.argument<String>("language")
                val keywords = call.argument<String>("keywords")
                val wordTimestamps = call.argument<Boolean>("wordTimestamps") ?: false
                if (pcmList == null) {
                    replyErr(result, "INVALID_ARGS", "pcm float samples required")
                    return
                }
                val floats = FloatArray(pcmList.size) { pcmList[it].toFloat() }
                worker.execute {
                    if (!ensureModelLoaded("whistle")) {
                        replyErr(result, "MODEL_MISSING", "whistle.cact not found")
                        return@execute
                    }
                    val json = nativeTranscribeWhistle(floats, language, keywords, wordTimestamps)
                    scheduleIdleUnload()
                    replyOk(result, json)
                }
            }

            "describeMirage" -> {
                val rgb = call.argument<ByteArray>("rgb")
                val width = call.argument<Int>("width") ?: 0
                val height = call.argument<Int>("height") ?: 0
                val optionsJson = call.argument<String>("optionsJson") ?: "{}"
                val language = call.argument<String>("language") ?: "en"
                val keywords = call.argument<String>("keywords")
                if (rgb == null || width <= 0 || height <= 0) {
                    replyErr(result, "INVALID_ARGS", "rgb bytes, width, and height required")
                    return
                }
                worker.execute {
                    if (!ensureModelLoaded("mirage")) {
                        replyErr(result, "MODEL_MISSING", "mirage.cact not found")
                        return@execute
                    }
                    val json = nativeDescribeMirage(rgb, width, height, optionsJson, language, keywords)
                    scheduleIdleUnload()
                    replyOk(result, json)
                }
            }

            else -> result.notImplemented()
        }
    }
}
