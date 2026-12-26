package dev.eron.hybrid

import android.app.Application
import dev.eron.android.EronConfig
import dev.eron.android.EronSDK

class HybridApp : Application() {
    override fun onCreate() {
        super.onCreate()
        // The host initialises first; the Flutter plugin sees EronSDK.isInitialized and
        // skips its own init, so the process keeps exactly one crash handler and one queue.
        EronSDK.init(
            this,
            EronConfig(
                endpoint = BuildConfig.ERON_ENDPOINT,
                appToken = BuildConfig.ERON_APP_TOKEN,
                appVersion = BuildConfig.VERSION_NAME,
                commitSha = BuildConfig.COMMIT_SHA,
            ),
        )
    }
}
