package pk.darearqam.dar_arqam_school

import android.app.Notification
import android.app.PendingIntent
import android.app.NotificationChannel
import android.app.NotificationManager
import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val notices = "school_announcements"
    private val manager get() = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
    private val requestId = 7312
    private var pending: MethodChannel.Result? = null

    private fun enabled(): Boolean {
        if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(notices, "School announcements", NotificationManager.IMPORTANCE_DEFAULT)
            )
            return manager.getNotificationChannel(notices)?.importance != NotificationManager.IMPORTANCE_NONE
        }
        return true
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "school/announcements")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(enabled())
                    "configure" -> {
                        val prefs = getSharedPreferences(notices, MODE_PRIVATE)
                        if (pending != null) {
                            result.success(enabled())
                        } else if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
                            (!prefs.getBoolean("asked", false) ||
                                shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))) {
                            prefs.edit().putBoolean("asked", true).apply()
                            pending = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), requestId)
                        } else {
                            val intent = if (Build.VERSION.SDK_INT >= 26) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            }
                            startActivity(intent)
                            result.success(enabled())
                        }
                    }
                    "show" -> {
                        if (enabled()) {
                            @Suppress("DEPRECATION")
                            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, notices)
                                          else Notification.Builder(this)
                            val notification = builder.setSmallIcon(R.drawable.ic_school_notice)
                                .setContentIntent(PendingIntent.getActivity(this, 0,
                                    Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
                                .setContentTitle("Dar-e-Arqam School")
                                .setContentText("New announcement in School hub")
                                .setAutoCancel(true).build()
                            try {
                                manager.notify(7313, notification)
                            } catch (_: SecurityException) {
                                // Permission changed during delivery.
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == requestId) {
            pending?.success(enabled())
            pending = null
        }
    }
}
