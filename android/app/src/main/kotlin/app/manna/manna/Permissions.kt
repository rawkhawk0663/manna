package app.manna.manna

import android.Manifest
import android.annotation.SuppressLint
import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.provider.Settings

/** Die Freigaben, die Android für die Sperre verlangt. */
object Permissions {
    fun usage(c: Context): Boolean {
        val ops = c.getSystemService(AppOpsManager::class.java)
        @Suppress("DEPRECATION")
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun overlay(c: Context) = Settings.canDrawOverlays(c)

    fun notify(c: Context) = Build.VERSION.SDK_INT < 33 ||
        c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    fun battery(c: Context) =
        c.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(c.packageName)

    /** Ohne diese beiden kann die Sperre nicht arbeiten. */
    fun ready(c: Context) = usage(c) && overlay(c)

    @SuppressLint("BatteryLife")
    fun settingsFor(c: Context, kind: String): Intent {
        val self = Uri.parse("package:${c.packageName}")
        return when (kind) {
            "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, self)
            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, self)
            "battery" -> Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, self)
            "notify" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, c.packageName)
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, self)
        }
    }
}
