package `in`.edu.iiitnr.campus_mobile

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val REQ_POST_NOTIFICATIONS = 4101
        private const val REQ_LOCATION = 4102
        private const val LOCATION_CHANNEL = "com.northstar.campus/location"
    }

    private var pendingLocationResult: MethodChannel.Result? = null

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
