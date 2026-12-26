package dev.eron.android

import android.app.Activity
import android.content.Intent
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.json.JSONArray
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.util.concurrent.TimeUnit

class TestScreenActivity : Activity()

@RunWith(AndroidJUnit4::class)
class ContextCaptureTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val queueDir = File(context.noBackupFilesDir, "incident/queue")
    private val server = MockWebServer()

    @Before fun clean() { queueDir.deleteRecursively() }

    @After fun tearDown() {
        EronSDK.resetForTest()
        server.shutdown()
        queueDir.deleteRecursively()
    }

    @Test fun reportedEventCarriesScreensBreadcrumbsAndDevice() {
        server.enqueue(MockResponse().setResponseCode(200))
        EronSDK.init(context, EronConfig(server.url("/v1/incidents").toString(), "fake-token", "1.0", "abc1234"))

        val intent = Intent(context, TestScreenActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity = instrumentation.startActivitySync(intent)
        instrumentation.waitForIdleSync()
        EronSDK.breadcrumb("opened cart")
        EronSDK.breadcrumb("tapped pay")
        EronSDK.report(RuntimeException("x"))

        val req = server.takeRequest(10, TimeUnit.SECONDS)!!
        val ctx = JSONArray(req.body.readUtf8()).getJSONObject(0).getJSONObject("context")
        assertEquals("TestScreenActivity", ctx.getJSONArray("routes").getJSONObject(0).getString("screen"))
        val crumbs = ctx.getJSONArray("breadcrumbs")
        assertEquals("opened cart", crumbs.getJSONObject(0).getString("m"))
        assertEquals("tapped pay", crumbs.getJSONObject(1).getString("m"))
        assertTrue(ctx.getJSONObject("device").getInt("sdk_int") > 0)
        instrumentation.runOnMainSync { activity.finish() }
    }
}
