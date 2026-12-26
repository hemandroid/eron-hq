package dev.eron.android.ndk

import android.content.Context
import android.os.Build
import android.util.Log
import dev.eron.android.EronConfig
import dev.eron.android.NativeCrashes
import dev.eron.android.PendingMinidump
import java.io.File
import java.io.IOException
import java.util.zip.ZipFile

/** Starts Crashpad; found by reflection from EronSDK.init, so apps without it carry no native code. */
object EronNative {
    private const val TAG = "EronSDK"
    private const val TRAMPOLINE = "libcrashpad_handler_trampoline.so"

    @JvmStatic
    fun start(context: Context, config: EronConfig): NativeCrashes? {
        System.loadLibrary("eron_native_jni")
        val handler = handlerPath(context) ?: run {
            Log.w(TAG, "native crash capture not started: no $TRAMPOLINE for this device's 64-bit ABI in the APK")
            return null
        }
        val database = File(context.noBackupFilesDir, "incident/crashpad")
        // Crashpad creates only the last path component, so the parents must exist.
        if (!database.isDirectory && !database.mkdirs()) {
            Log.w(TAG, "native crash capture not started: cannot create the crash database directory")
            return null
        }
        val code = nativeStart(handler, database.path, config.appVersion, config.commitSha)
        if (code != 0) {
            Log.w(TAG, "native crash capture not started: $code")
            return null
        }
        return object : NativeCrashes {
            override fun pending(): List<PendingMinidump> {
                val fields = checkNotNull(nativePending()) { "crashpad database unreadable" }
                return fields.toList().chunked(5).map { (uuid, path, createdAtMs, appVersion, commitSha) ->
                    PendingMinidump(uuid, File(path), createdAtMs.toLong(), appVersion, commitSha)
                }
            }

            override fun delete(uuid: String) {
                val code = nativeDelete(uuid)
                check(code == 0) { "crashpad delete failed: $code" }
            }
        }
    }

    // The linker loads the handler straight from the APK, so the trampoline is addressed as
    // <apk>!/lib/<abi>/<name>. Split APKs: the library lives in the one that carries the ABI.
    private fun handlerPath(context: Context): String? {
        val abi = Build.SUPPORTED_64_BIT_ABIS.firstOrNull() ?: return null
        val entry = "lib/$abi/$TRAMPOLINE"
        val info = context.applicationInfo
        val apk = (listOf(info.sourceDir) + info.splitSourceDirs.orEmpty()).firstOrNull { hasEntry(it, entry) }
        return apk?.let { "$it!/$entry" }
    }

    private fun hasEntry(apk: String, entry: String): Boolean = try {
        ZipFile(apk).use { it.getEntry(entry) != null }
    } catch (_: IOException) {
        false
    }

    @JvmStatic private external fun nativeStart(handlerPath: String?, databaseDir: String?, appVersion: String?, commitSha: String?): Int

    @JvmStatic private external fun nativePending(): Array<String>?

    @JvmStatic private external fun nativeDelete(uuid: String?): Int
}
