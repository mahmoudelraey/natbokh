package sa.natbokh.natbokh_eh

import android.content.pm.PackageManager
import android.content.pm.Signature
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The SHA-1 of the key this installed copy is signed with: Google login only works when
        // an Android client in Google Cloud has the same one. Shown in the Google login error.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "natbokh/app_signature")
            .setMethodCallHandler { call, result ->
                if (call.method == "sha1") {
                    try {
                        result.success(signingSha1s())
                    } catch (e: Exception) {
                        result.error("unavailable", e.toString(), null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun signingSha1s(): List<String> {
        val signatures: Array<Signature> =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val signing = packageManager
                    .getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo
                when {
                    signing == null -> emptyArray()
                    signing.hasMultipleSigners() -> signing.apkContentsSigners ?: emptyArray()
                    else -> signing.signingCertificateHistory ?: emptyArray()
                }
            } else {
                packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures
                    ?: emptyArray()
            }
        return signatures.map { sig ->
            MessageDigest.getInstance("SHA-1").digest(sig.toByteArray())
                .joinToString(":") { "%02X".format(it) }
        }
    }
}
