package co.median.android.wqwnby

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity: FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "beytei/growth")
            .setMethodCallHandler { call, result ->
                if (call.method == "androidScopeId") {
                    // Android's app-signing/user scoped ID; not IMEI or advertising ID.
                    // Used only for first-party referral fraud checks, never attribution.
                    val value = try { Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) }
                        catch (_: Exception) { null }
                    result.success(value)
                    return@setMethodCallHandler
                }
                if (call.method != "installReferrer") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                // Only invoked after consent, no blocking startup/ordering calls.
                val client = InstallReferrerClient.newBuilder(applicationContext).build()
                val done = AtomicBoolean(false)
                val handler = Handler(Looper.getMainLooper())
                fun finish(value: String?) {
                    if (!done.compareAndSet(false, true)) return
                    handler.post {
                        try { client.endConnection() } catch (_: Exception) {}
                        result.success(value)
                    }
                }
                handler.postDelayed({ finish(null) }, 6500)
                try {
                    client.startConnection(object : InstallReferrerStateListener {
                        override fun onInstallReferrerSetupFinished(responseCode: Int) {
                            if (done.get()) return
                            if (responseCode == InstallReferrerClient.InstallReferrerResponse.OK) {
                                // Binder work off the UI thread; close on every exit.
                                Thread {
                                    try { finish(client.installReferrer.installReferrer) }
                                    catch (_: Exception) { finish(null) }
                                }.start()
                            } else finish(null)
                        }
                        override fun onInstallReferrerServiceDisconnected() { finish(null) }
                    })
                } catch (_: Exception) { finish(null) }
            }
    }
}
