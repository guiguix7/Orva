package com.appguilherme.orva

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.appguilherme.orva.reminders.OrvaReminderScheduler
import java.io.File
import com.appguilherme.orva.widgets.OrvaWidgetStore
import com.appguilherme.orva.widgets.WIDGET_ROUTE_EXTRA
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetRoute: String? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.appguilherme.orva/device_info",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "androidSdkVersion" -> result.success(Build.VERSION.SDK_INT)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.appguilherme.orva/app_icon",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setIcon" -> {
                    val id = call.argument<String>("id") ?: "classico"
                    result.success(applyLauncherIcon(id))
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.appguilherme.orva/reminders",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasNotificationPermission" -> result.success(hasNotificationPermission())
                "requestNotificationPermission" -> {
                    if (hasNotificationPermission()) {
                        result.success(true)
                    } else {
                        pendingPermissionResult = result
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            4401,
                        )
                    }
                }
                "schedule" -> {
                    val trigger = call.argument<Number>("triggerAtMillis")?.toLong()
                    if (trigger == null) {
                        result.error("invalid_trigger", "Horário ausente.", null)
                    } else {
                        val minute = call.argument<Number>("minute")?.toInt() ?: 540
                        val weekdays = call.argument<List<Number>>("activeWeekdays")
                            ?.map { it.toInt() }
                        val pausedUntil = call.argument<String>("pausedUntil")
                        OrvaReminderScheduler.schedule(
                            this,
                            trigger,
                            minute,
                            weekdays,
                            pausedUntil,
                        )
                        result.success(true)
                    }
                }
                "cancel" -> {
                    OrvaReminderScheduler.cancel(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.appguilherme.orva/updater",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "canInstallPackages" -> result.success(canInstallPackages())
                "openInstallSettings" -> {
                    try {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (error: Exception) {
                        result.error("settings_failed", error.message, null)
                    }
                }
                "cacheDirectory" -> result.success(cacheDir.absolutePath)
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("invalid_path", "Arquivo ausente.", null)
                    } else {
                        try {
                            installApk(path)
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("install_failed", error.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        pendingWidgetRoute = routeFromIntent(intent)

        widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.appguilherme.orva/widgets",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveSnapshot" -> {
                        val json = call.argument<String>("json")
                        if (json == null) {
                            result.error(
                                "invalid_snapshot",
                                "Snapshot ausente.",
                                null,
                            )
                        } else {
                            result.success(OrvaWidgetStore.save(this, json))
                        }
                    }
                    "consumeInitialRoute" -> {
                        val route = pendingWidgetRoute
                        pendingWidgetRoute = null
                        result.success(route)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun canInstallPackages(): Boolean {
        if (Build.VERSION.SDK_INT < 26) return true
        return packageManager.canRequestPackageInstalls()
    }

    /** Opens the system package installer for a downloaded APK in app cache. */
    private fun installApk(path: String) {
        val file = File(path)
        if (!file.exists() || file.length() == 0L) {
            throw IllegalArgumentException("Arquivo de atualização inválido.")
        }
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.updates",
            file,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4401) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    /**
     * Enables one launcher alias (Classic/Chama/Sol) and disables the others.
     * MainActivity itself stays enabled so widgets and shortcuts keep working.
     */
    private fun applyLauncherIcon(id: String): Boolean {
        val normalized = when (id) {
            "chama", "sol" -> id
            else -> "classico"
        }
        val aliases = mapOf(
            "classico" to "com.appguilherme.orva.LauncherClassic",
            "chama" to "com.appguilherme.orva.LauncherChama",
            "sol" to "com.appguilherme.orva.LauncherSol",
        )
        return try {
            val manager = packageManager
            for ((key, name) in aliases) {
                manager.setComponentEnabledSetting(
                    ComponentName(this, name),
                    if (key == normalized) {
                        PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    } else {
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                    },
                    PackageManager.DONT_KILL_APP,
                )
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = routeFromIntent(intent) ?: return
        pendingWidgetRoute = route
        widgetChannel?.invokeMethod("openRoute", route)
    }

    /**
     * Resolves a deep-link route from a widget tap (string extra) or from a
     * static launcher shortcut (explicit action, see res/xml/shortcuts.xml).
     */
    private fun routeFromIntent(intent: Intent?): String? {
        if (intent == null) return null
        val extra = intent.getStringExtra(WIDGET_ROUTE_EXTRA)
        if (!extra.isNullOrBlank()) {
            intent.removeExtra(WIDGET_ROUTE_EXTRA)
            return extra
        }
        return when (intent.action) {
            "com.appguilherme.orva.action.NEW_BLOCK" -> "new_block"
            "com.appguilherme.orva.action.NEW_TASK" -> "new_task"
            "com.appguilherme.orva.action.AGENDA" -> "agenda"
            "com.appguilherme.orva.action.GOOGLE_AGENDA" -> "google"
            else -> null
        }
    }
}
