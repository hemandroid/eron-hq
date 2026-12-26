package dev.eron.android.ndk

import android.content.Intent
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import dev.eron.android.DeviceInfo
import dev.eron.android.EronStore
import dev.eron.android.KeystoreCipher
import dev.eron.android.MinidumpUploader
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.util.concurrent.TimeUnit

@RunWith(AndroidJUnit4::class)
class NativeCaptureTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val database = File(context.noBackupFilesDir, "incident/crashpad")
    private val queueDir = File(context.noBackupFilesDir, "incident/ndk-test-queue")
    private val server = MockWebServer()

    @Before fun clean() {
        database.deleteRecursively()
        queueDir.deleteRecursively()
    }

    @After fun cleanUp() {
        server.shutdown()
        database.deleteRecursively()
        queueDir.deleteRecursively()
    }

    @Test fun nativeCrashBecomesOneUploadedEvent() {
        // Started before the crasher so the two processes never initialise the database at once.
        val native = checkNotNull(EronNative.start(context, TEST_CONFIG))
        context.startService(Intent(context, CrasherService::class.java))
        // The handler finalises the dump after the crasher dies, so wait for the report, not the process.
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(15)
        var reports = native.pending()
        while (reports.isEmpty() && System.nanoTime() < deadline) {
            Thread.sleep(100)
            reports = native.pending()
        }
        assertEquals(1, reports.size)
        assertEquals("MDMP", reports[0].file.inputStream().use { input -> ByteArray(4).also { input.read(it) }.decodeToString() })

        val minidumpId = "0123456789abcdef0123456789abcdef"
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"minidump":"$minidumpId"}"""))
        val store = EronStore(queueDir, KeystoreCipher())
        MinidumpUploader(server.url("/ingest").toString(), "fake-token").uploadPending(native, store, DeviceInfo.snapshot())

        val request = checkNotNull(server.takeRequest(5, TimeUnit.SECONDS))
        assertEquals("/minidump", request.path)
        assertTrue(request.body.readUtf8(4) == "MDMP")
        val events = store.readAll()
        assertEquals(1, events.size)
        assertEquals("native", events[0].second.getString("runtime"))
        assertEquals(minidumpId, events[0].second.getJSONObject("context").getString("minidump"))
        assertTrue(native.pending().isEmpty())
    }
}
