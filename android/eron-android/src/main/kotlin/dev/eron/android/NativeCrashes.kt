package dev.eron.android

import android.content.Context
import android.util.Log
import java.io.File

/** Source of minidumps left by a native crash; implemented by the optional eron-android-ndk module. */
interface NativeCrashes {
    fun pending(): List<PendingMinidump>
    fun delete(uuid: String)
}

/** Version fields belong to the build that crashed, which may differ from the build now running. */
data class PendingMinidump(
    val uuid: String,
    val file: File,
    val createdAtMs: Long,
    val appVersion: String,
    val commitSha: String,
)

internal object NativeHook {
    /** Finds the NDK module by reflection so apps without native code carry none of it. */
    fun start(context: Context, config: EronConfig): NativeCrashes? = try {
        Class.forName("dev.eron.android.ndk.EronNative")
            .getMethod("start", Context::class.java, EronConfig::class.java)
            .invoke(null, context, config) as NativeCrashes?
    } catch (_: ClassNotFoundException) {
        null
    } catch (e: Throwable) {
        Log.w("EronSDK", "native crash capture unavailable: ${e.javaClass.simpleName}")
        null
    }
}
