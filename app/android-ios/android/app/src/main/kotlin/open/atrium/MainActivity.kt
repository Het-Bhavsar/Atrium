// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

package open.atrium

import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// A FragmentActivity, not a plain FlutterActivity: the health plugin asks for Health Connect permissions through it.
class MainActivity : FlutterFragmentActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val messenger = flutterEngine.dartExecutor.binaryMessenger
    PodHostApi.setUp(messenger, PodHost(applicationContext, PodFlutterApi(messenger)))
    FilesHostApi.setUp(messenger, object : FilesHostApi {
      // Backup is off in the manifest (allowBackup, dataExtractionRules), so nothing leaves the phone.
      override fun keepOnDevice(path: String) {}
    })
    ScreenHostApi.setUp(messenger, object : ScreenHostApi {
      override fun keepOn(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) window.addFlags(flag) else window.clearFlags(flag)
      }
    })
    PermissionHostApi.setUp(messenger, PermissionHost(this))
    SpeechHostApi.setUp(messenger, SpeechHost(this, SpeechFlutterApi(messenger)))
  }
}

/** Bluetooth and notification permissions are asked from Dart (permission_handler); this side checks that
 *  location services are on, which BLE scans need before Android 12, and opens their settings page. */
class PermissionHost(private val activity: FlutterFragmentActivity) : PermissionHostApi {
  override suspend fun requestBluetooth(): Boolean = true

  override fun hasBluetooth(): Boolean = true

  override suspend fun requestNotifications(): Boolean = true

  override fun locationServicesOn(): Boolean {
    val lm = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      lm.isLocationEnabled
    } else {
      @Suppress("DEPRECATION")
      Settings.Secure.getInt(activity.contentResolver, Settings.Secure.LOCATION_MODE, Settings.Secure.LOCATION_MODE_OFF) !=
        Settings.Secure.LOCATION_MODE_OFF
    }
  }

  override fun openLocationSettings() {
    activity.startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
  }

  /** False while battery optimisation may hold back the background sync job (Doze defers it to maintenance windows). */
  override fun backgroundAllowed(): Boolean {
    val pm = activity.getSystemService(Context.POWER_SERVICE) as PowerManager
    return pm.isIgnoringBatteryOptimizations(activity.packageName)
  }

  /** The system's battery optimisation list (no direct exemption request: the user decides there). Falls back to the
   *  app's own settings page on phones without that screen. */
  override fun openBackgroundSettings() {
    runCatching { activity.startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) }.onFailure {
      activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${activity.packageName}")))
    }
  }
}
