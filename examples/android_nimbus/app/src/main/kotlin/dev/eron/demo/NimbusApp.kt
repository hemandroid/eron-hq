package dev.eron.demo

import android.app.Application
import dev.eron.android.EronConfig
import dev.eron.android.EronSDK

class NimbusApp : Application() {
    override fun onCreate() {
        super.onCreate()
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
