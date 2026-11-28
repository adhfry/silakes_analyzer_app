package id.ac.uniba.silakes_analyzer

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity diperlukan dialog sidik jari (paket local_auth).
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Gerbang izin: memeriksa izin notifikasi, dan membuka pengaturan notifikasi aplikasi bila dialog izin sistem
        // tidak lagi ditampilkan.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "silakes_analyzer/pengaturan")
            .setMethodCallHandler { call, hasil ->
                if (call.method == "izinNotifikasi") {
                    // Android 13 ke atas: izin POST_NOTIFICATIONS; semua versi: sakelar notifikasi aplikasi.
                    val izin = Build.VERSION.SDK_INT < 33 ||
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                    hasil.success(izin && getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                } else if (call.method == "bukaNotifikasi") {
                    startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                    hasil.success(null)
                } else {
                    hasil.notImplemented()
                }
            }
    }
}
