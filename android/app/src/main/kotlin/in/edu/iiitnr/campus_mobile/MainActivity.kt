package `in`.edu.iiitnr.campus_mobile

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val REQ_POST_NOTIFICATIONS = 4101
        private const val REQ_LOCATION = 4102
        private const val REQ_PICK_FILE = 4103
        private const val LOCATION_CHANNEL = "com.northstar.campus/location"
        private const val FILES_CHANNEL = "com.northstar.campus/files"
    }

    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingFileResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestNotificationPermissionIfNeeded()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "getCurrentLocation") {
                    handleGetCurrentLocation(result)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "pickFile") {
                    pendingFileResult?.error("CANCELLED", "Superseded by a newer file picker request.", null)
                    pendingFileResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, REQ_PICK_FILE)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_FILE) {
            val pending = pendingFileResult
            pendingFileResult = null
            if (pending == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return
            }
            val uri: Uri = data.data!!
            Thread {
                try {
                    var displayName = "document"
                    contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                        if (cursor.moveToFirst()) {
                            val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                            if (idx >= 0) {
                                displayName = cursor.getString(idx) ?: displayName
                            }
                        }
                    }
                    val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    if (bytes == null || bytes.isEmpty()) {
                        runOnUiThread { pending.error("EMPTY_FILE", "Selected file was empty.", null) }
                        return@Thread
                    }
                    if (bytes.size > 25 * 1024 * 1024) {
                        runOnUiThread { pending.error("TOO_LARGE", "File exceeds 25 MB mobile upload limit.", null) }
                        return@Thread
                    }
                    runOnUiThread {
                        pending.success(
                            mapOf(
                                "name" to displayName,
                                "bytes" to bytes,
                                "size" to bytes.size,
                            ),
                        )
                    }
                } catch (e: Exception) {
                    runOnUiThread { pending.error("READ_ERROR", e.message ?: "Failed to read file.", null) }
                }
            }.start()
        }
    }

    private fun hasLocationPermission(): Boolean {
        return checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun handleGetCurrentLocation(result: MethodChannel.Result) {
        if (hasLocationPermission()) {
            fetchBestLocation(result)
            return
        }
        pendingLocationResult?.error("CANCELLED", "Superseded by a newer location request.", null)
        pendingLocationResult = result
        requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            REQ_LOCATION,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_LOCATION) {
            val pending = pendingLocationResult
            pendingLocationResult = null
            if (pending != null) {
                if (hasLocationPermission()) {
                    fetchBestLocation(pending)
                } else {
                    pending.error("PERMISSION_DENIED", "Location permission denied by user.", null)
                }
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun fetchBestLocation(result: MethodChannel.Result) {
        val manager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (manager == null) {
            result.error("UNAVAILABLE", "Android LocationManager unavailable.", null)
            return
        }

        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER,
        )

        var bestLast: Location? = null
        for (provider in providers) {
            try {
                val loc = manager.getLastKnownLocation(provider) ?: continue
                if (bestLast == null || loc.time > bestLast.time) {
                    bestLast = loc
                }
            } catch (_: SecurityException) {
            }
        }

        val twoMinutesAgo = System.currentTimeMillis() - 120_000L
        if (bestLast != null && bestLast.time >= twoMinutesAgo) {
            result.success(locationToMap(bestLast))
            return
        }

        val activeProvider = when {
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) -> LocationManager.GPS_PROVIDER
            manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER) -> LocationManager.NETWORK_PROVIDER
            else -> null
        }

        if (activeProvider == null) {
            if (bestLast != null) {
                result.success(locationToMap(bestLast))
            } else {
                result.error("DISABLED", "Location services are turned off.", null)
            }
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val signal = CancellationSignal()
            val handler = Handler(Looper.getMainLooper())
            var replied = false
            handler.postDelayed({
                if (!replied) {
                    replied = true
                    signal.cancel()
                    if (bestLast != null) {
                        result.success(locationToMap(bestLast))
                    } else {
                        result.error("TIMEOUT", "GPS signal timed out.", null)
                    }
                }
            }, 7000L)

            try {
                manager.getCurrentLocation(
                    activeProvider,
                    signal,
                    mainExecutor,
                ) { location ->
                    if (replied) return@getCurrentLocation
                    replied = true
                    handler.removeCallbacksAndMessages(null)
                    val chosen = location ?: bestLast
                    if (chosen != null) {
                        result.success(locationToMap(chosen))
                    } else {
                        result.error("UNAVAILABLE", "Unable to acquire GPS fix.", null)
                    }
                }
            } catch (_: Exception) {
                if (!replied) {
                    replied = true
                    handler.removeCallbacksAndMessages(null)
                    if (bestLast != null) {
                        result.success(locationToMap(bestLast))
                    } else {
                        result.error("UNAVAILABLE", "Unable to acquire GPS fix.", null)
                    }
                }
            }
            return
        }

        @Suppress("DEPRECATION")
        run {
            var replied = false
            val handler = Handler(Looper.getMainLooper())
            lateinit var listener: LocationListener
            listener = object : LocationListener {
                override fun onLocationChanged(location: Location) {
                    if (replied) return
                    replied = true
                    handler.removeCallbacksAndMessages(null)
                    manager.removeUpdates(listener)
                    result.success(locationToMap(location))
                }

                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                override fun onProviderEnabled(provider: String) {}
                override fun onProviderDisabled(provider: String) {}
            }

            handler.postDelayed({
                if (!replied) {
                    replied = true
                    manager.removeUpdates(listener)
                    if (bestLast != null) {
                        result.success(locationToMap(bestLast))
                    } else {
                        result.error("TIMEOUT", "GPS signal timed out.", null)
                    }
                }
            }, 7000L)

            try {
                manager.requestSingleUpdate(activeProvider, listener, Looper.getMainLooper())
            } catch (_: Exception) {
                if (!replied) {
                    replied = true
                    handler.removeCallbacksAndMessages(null)
                    if (bestLast != null) {
                        result.success(locationToMap(bestLast))
                    } else {
                        result.error("UNAVAILABLE", "Unable to acquire GPS fix.", null)
                    }
                }
            }
        }
    }

    private fun locationToMap(loc: Location): Map<String, Any> {
        return mapOf(
            "lat" to loc.latitude,
            "lng" to loc.longitude,
            "accuracy" to loc.accuracy.toDouble(),
            "source" to "android_gps",
        )
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_POST_NOTIFICATIONS,
                )
            }
        }
    }
}
