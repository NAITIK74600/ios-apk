package com.edufyi.hr_gps_companion

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.database.sqlite.SQLiteDatabase
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID

class ForegroundLocationService : Service() {

    private var locationManager: LocationManager? = null
    private var connectivityManager: ConnectivityManager? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var watchdogRunnable: Runnable? = null

    private var currentEmployeeId: String = ""
    private var currentDeviceRegId: String = ""
    private var currentTrackingSessionId: String = ""
    private var intervalSeconds: Int = 30
    private var accuracyThresholdMeters: Double = 50.0
    private var lastSqlitePersistMs: Long = 0L
    private var isLocationListenerAttached: Boolean = false

    private val locationListener = object : LocationListener {
        override fun onLocationChanged(location: Location) {
            handleIncomingLocation(location)
        }

        @Deprecated("Deprecated in Android API 29")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

        override fun onProviderEnabled(provider: String) {
            updateGpsAndNotify()
        }

        override fun onProviderDisabled(provider: String) {
            updateGpsAndNotify()
        }
    }

    override fun onCreate() {
        super.onCreate()
        locationManager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        connectivityManager = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        ensureNotificationChannel(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val sp = prefs(this)
        val persistedRunning = sp.getBoolean(KEY_IS_RUNNING, false)
        val cleanStop = sp.getBoolean(KEY_CLEAN_STOP, true)

        if (intent == null) {
            if (!persistedRunning || cleanStop) {
                stopSelf()
                return START_NOT_STICKY
            }
        }

        val action = intent?.action ?: ACTION_START
        if (action == ACTION_STOP) {
            val reason = intent?.getStringExtra(EXTRA_STOP_REASON) ?: "manual_stop"
            val message = intent?.getStringExtra(EXTRA_STOP_MESSAGE)
                ?: "Attendance GPS tracking stopped."
            stopTrackingCleanly(reason = reason, message = message)
            return START_NOT_STICKY
        }

        if (!hasAnyLocationPermission(this)) {
            markInterruptedOrRevoked(
                context = this,
                reason = "permission_revoked",
                message = "Location permission is required before starting foreground service."
            )
            emitEvent(
                mapOf(
                    "type" to "stopped",
                    "reason" to "permission_revoked",
                    "message" to "Foreground location permission is missing.",
                    "snapshot" to readTelemetrySnapshot(this)
                )
            )
            stopSelf()
            return START_NOT_STICKY
        }

        if (action == ACTION_UPDATE_INTERVAL) {
            val newInterval = intent?.getIntExtra(EXTRA_INTERVAL_SECONDS, intervalSeconds)
                ?: intervalSeconds
            intervalSeconds = newInterval.coerceIn(5, 300)
            persistConfig(
            context = this,
            employeeId = currentEmployeeId,
            intervalSeconds = intervalSeconds,
            accuracyThresholdMeters = accuracyThresholdMeters,
            deviceRegId = currentDeviceRegId,
            trackingSessionId = currentTrackingSessionId
        )
            reattachLocationListeners()
            startWatchdog()
            updatePersistentNotification()
            emitEvent(
                mapOf(
                    "type" to "status",
                    "snapshot" to readTelemetrySnapshot(this)
                )
            )
            return START_STICKY
        }

        currentEmployeeId = intent?.getStringExtra(EXTRA_EMPLOYEE_ID)?.trim()
            ?: sp.getString(KEY_EMPLOYEE_ID, "")?.trim().orEmpty()
        currentDeviceRegId = intent?.getStringExtra(EXTRA_DEVICE_REG_ID)?.trim()
            ?: sp.getString(KEY_DEVICE_REG_ID, "")?.trim().orEmpty()
        currentTrackingSessionId = intent?.getStringExtra(EXTRA_TRACKING_SESSION_ID)?.trim()
            ?: sp.getString(KEY_TRACKING_SESSION_ID, "")?.trim().orEmpty()
        intervalSeconds = (intent?.getIntExtra(EXTRA_INTERVAL_SECONDS, sp.getInt(KEY_INTERVAL_SECONDS, 30))
            ?: sp.getInt(KEY_INTERVAL_SECONDS, 30)).coerceIn(5, 300)
        accuracyThresholdMeters = (intent?.getDoubleExtra(
            EXTRA_ACCURACY_THRESHOLD,
            sp.getFloat(KEY_ACCURACY_THRESHOLD, 50f).toDouble()
        ) ?: sp.getFloat(KEY_ACCURACY_THRESHOLD, 50f).toDouble()).coerceIn(10.0, 250.0)

        val notification = buildNotification(
            context = this,
            title = if (currentEmployeeId.isNotEmpty()) {
                "Edufyi HR ONE · Shift Active ($currentEmployeeId)"
            } else {
                "Edufyi HR ONE · Shift Active"
            },
            body = "Shift attendance verification active while you are checked in."
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (sec: SecurityException) {
            markInterruptedOrRevoked(
                context = this,
                reason = "permission_revoked",
                message = sec.message ?: "Android rejected foreground location service start."
            )
            emitEvent(
                mapOf(
                    "type" to "stopped",
                    "reason" to "permission_revoked",
                    "message" to "Android denied foreground location service start.",
                    "snapshot" to readTelemetrySnapshot(this)
                )
            )
            stopSelf()
            return START_NOT_STICKY
        }

        isRunning = true
        val nowMs = System.currentTimeMillis()
        prefs(this).edit()
            .putBoolean(KEY_IS_RUNNING, true)
            .putBoolean(KEY_CLEAN_STOP, false)
            .putString(KEY_INTERRUPTION_REASON, "")
            .putLong(KEY_STARTED_AT_MS, nowMs)
            .putLong(KEY_LAST_HEARTBEAT_MS, nowMs)
            .apply()
        persistConfig(
            context = this,
            employeeId = currentEmployeeId,
            intervalSeconds = intervalSeconds,
            accuracyThresholdMeters = accuracyThresholdMeters,
            deviceRegId = currentDeviceRegId,
            trackingSessionId = currentTrackingSessionId
        )

        attachConnectivityMonitor()
        reattachLocationListeners()
        startWatchdog()
        emitEvent(
            mapOf(
                "type" to "started",
                "snapshot" to readTelemetrySnapshot(this)
            )
        )

        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (isRunning) {
            prefs(this).edit()
                .putLong(KEY_LAST_HEARTBEAT_MS, System.currentTimeMillis())
                .apply()
            updatePersistentNotification()
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        isRunning = false
        detachLocationListeners()
        detachConnectivityMonitor()
        stopWatchdog()
        super.onDestroy()
    }

    private fun stopTrackingCleanly(reason: String, message: String) {
        isRunning = false
        detachLocationListeners()
        detachConnectivityMonitor()
        stopWatchdog()

        prefs(this).edit()
            .putBoolean(KEY_IS_RUNNING, false)
            .putBoolean(KEY_CLEAN_STOP, true)
            .putString(KEY_INTERRUPTION_REASON, if (reason == "manual_stop") "" else reason)
            .apply()

        emitEvent(
            mapOf(
                "type" to "stopped",
                "reason" to reason,
                "message" to message,
                "snapshot" to readTelemetrySnapshot(this)
            )
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun reattachLocationListeners() {
        detachLocationListeners()
        val manager = locationManager ?: return
        if (!hasAnyLocationPermission(this)) {
            stopTrackingCleanly(
                reason = "permission_revoked",
                message = "Location permission was revoked."
            )
            return
        }

        val intervalMs = intervalSeconds * 1000L
        val providers = manager.allProviders ?: emptyList()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                providers.contains(LocationManager.FUSED_PROVIDER)
            ) {
                manager.requestLocationUpdates(
                    LocationManager.FUSED_PROVIDER,
                    intervalMs,
                    0f,
                    locationListener,
                    Looper.getMainLooper()
                )
                isLocationListenerAttached = true
            } else {
                var attached = false
                if (providers.contains(LocationManager.GPS_PROVIDER)) {
                    manager.requestLocationUpdates(
                        LocationManager.GPS_PROVIDER,
                        intervalMs,
                        0f,
                        locationListener,
                        Looper.getMainLooper()
                    )
                    attached = true
                }
                if (providers.contains(LocationManager.NETWORK_PROVIDER)) {
                    manager.requestLocationUpdates(
                        LocationManager.NETWORK_PROVIDER,
                        intervalMs,
                        0f,
                        locationListener,
                        Looper.getMainLooper()
                    )
                    attached = true
                }
                isLocationListenerAttached = attached
            }
        } catch (_: SecurityException) {
            stopTrackingCleanly(
                reason = "permission_revoked",
                message = "Location access was revoked by system."
            )
        } catch (_: Exception) {
            isLocationListenerAttached = false
        }
    }

    private fun detachLocationListeners() {
        if (isLocationListenerAttached) {
            try {
                locationManager?.removeUpdates(locationListener)
            } catch (_: Exception) {
            }
            isLocationListenerAttached = false
        }
    }

    private fun attachConnectivityMonitor() {
        detachConnectivityMonitor()
        val cm = connectivityManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val callback = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    updateNetworkAndNotify(true)
                }

                override fun onLost(network: Network) {
                    updateNetworkAndNotify(checkNetworkConnected(this@ForegroundLocationService))
                }

                override fun onCapabilitiesChanged(
                    network: Network,
                    networkCapabilities: NetworkCapabilities
                ) {
                    val validated =
                        networkCapabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                    updateNetworkAndNotify(validated)
                }
            }
            try {
                cm.registerDefaultNetworkCallback(callback)
                networkCallback = callback
            } catch (_: Exception) {
            }
        }
    }

    private fun detachConnectivityMonitor() {
        val cm = connectivityManager
        val cb = networkCallback
        if (cm != null && cb != null) {
            try {
                cm.unregisterNetworkCallback(cb)
            } catch (_: Exception) {
            }
        }
        networkCallback = null
    }

    private fun startWatchdog() {
        stopWatchdog()
        val stepMs = (intervalSeconds.coerceAtMost(15) * 1000L).coerceAtLeast(5000L)
        val runnable = object : Runnable {
            override fun run() {
                if (!isRunning) {
                    return
                }
                if (!hasAnyLocationPermission(this@ForegroundLocationService)) {
                    stopTrackingCleanly(
                        reason = "permission_revoked",
                        message = "Location permission was revoked while tracking."
                    )
                    return
                }

                val nowMs = System.currentTimeMillis()
                prefs(this@ForegroundLocationService).edit()
                    .putLong(KEY_LAST_HEARTBEAT_MS, nowMs)
                    .apply()

                updatePersistentNotification()
                emitEvent(
                    mapOf(
                        "type" to "heartbeat",
                        "snapshot" to readTelemetrySnapshot(this@ForegroundLocationService)
                    )
                )

                mainHandler.postDelayed(this, stepMs)
            }
        }
        watchdogRunnable = runnable
        mainHandler.postDelayed(runnable, stepMs)
    }

    private fun stopWatchdog() {
        watchdogRunnable?.let { mainHandler.removeCallbacks(it) }
        watchdogRunnable = null
    }

    private fun handleIncomingLocation(location: Location) {
        val isMocked = isMockLocationCompat(location)
        val nowMs = System.currentTimeMillis()

        val altitude = if (location.hasAltitude()) location.altitude else null
        val altitudeAccuracy = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && location.hasVerticalAccuracy()) {
            location.verticalAccuracyMeters.toDouble()
        } else {
            null
        }
        val speed = if (location.hasSpeed()) location.speed.toDouble() else null
        val speedAccuracy = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && location.hasSpeedAccuracy()) {
            location.speedAccuracyMetersPerSecond.toDouble()
        } else {
            null
        }

        val currentPrefs = prefs(this)
        val prevCount = currentPrefs.getInt(KEY_TOTAL_FIXES, 0)
        val editor = currentPrefs.edit()
            .putLong(KEY_LAST_HEARTBEAT_MS, nowMs)

        if (!isMocked &&
            location.latitude.isFinite() &&
            location.longitude.isFinite() &&
            !(location.latitude == 0.0 && location.longitude == 0.0) &&
            location.accuracy.isFinite() &&
            location.accuracy >= 0f
        ) {
            editor
                .putString(KEY_LAST_LAT, location.latitude.toString())
                .putString(KEY_LAST_LNG, location.longitude.toString())
                .putFloat(KEY_LAST_ACCURACY, location.accuracy)
                .putLong(KEY_LAST_FIX_TIME_MS, location.time)
                .putLong(KEY_LAST_RECEIVED_MS, nowMs)
                .putInt(KEY_TOTAL_FIXES, prevCount + 1)

            // Persist directly to SQLite queue when Flutter UI engine is detached so background fixes are never lost.
            if (eventSink == null &&
                currentEmployeeId.isNotEmpty() &&
                currentDeviceRegId.isNotEmpty() &&
                currentTrackingSessionId.isNotEmpty() &&
                (nowMs - lastSqlitePersistMs) >= 5000L
            ) {
                lastSqlitePersistMs = nowMs
                persistPendingEventDirectToSqlite(
                    context = this,
                    employeeId = currentEmployeeId,
                    deviceRegId = currentDeviceRegId,
                    trackingSessionId = currentTrackingSessionId,
                    latitude = location.latitude,
                    longitude = location.longitude,
                    accuracy = location.accuracy.toDouble(),
                    altitude = altitude,
                    speed = speed,
                    capturedAtMs = location.time,
                    createdAtMs = nowMs
                )
            }
        }
        editor.apply()

        updatePersistentNotification(
            accuracyMeters = location.accuracy.toDouble(),
            fixTimestampMs = location.time
        )

        emitEvent(
            mapOf(
                "type" to "location",
                "location" to mapOf(
                    "latitude" to location.latitude,
                    "longitude" to location.longitude,
                    "accuracy" to location.accuracy.toDouble(),
                    "timestampMs" to location.time,
                    "altitude" to altitude,
                    "altitudeAccuracy" to altitudeAccuracy,
                    "speed" to speed,
                    "speedAccuracy" to speedAccuracy,
                    "isMocked" to isMocked,
                    "provider" to (location.provider ?: "unknown")
                ),
                "snapshot" to readTelemetrySnapshot(this)
            )
        )
    }

    private fun updateGpsAndNotify() {
        updatePersistentNotification()
        emitEvent(
            mapOf(
                "type" to "status",
                "snapshot" to readTelemetrySnapshot(this)
            )
        )
    }

    private fun updateNetworkAndNotify(connected: Boolean) {
        updatePersistentNotification(networkConnectedOverride = connected)
        emitEvent(
            mapOf(
                "type" to "status",
                "snapshot" to readTelemetrySnapshot(this)
            )
        )
    }

    private fun updatePersistentNotification(
        accuracyMeters: Double? = null,
        fixTimestampMs: Long? = null,
        networkConnectedOverride: Boolean? = null
    ) {
        val gpsEnabled = isLocationServiceEnabled(this)
        val netConnected = networkConnectedOverride ?: checkNetworkConnected(this)
        val powerSave = isPowerSaveEnabled(this)

        val title = if (currentEmployeeId.isNotEmpty()) {
            "Edufyi HR ONE · Shift Active ($currentEmployeeId)"
        } else {
            "Edufyi HR ONE · Shift Verification Active"
        }

        val timeFormatter = SimpleDateFormat("hh:mm:ss a", Locale.getDefault())
        val savedAcc = prefs(this).getFloat(KEY_LAST_ACCURACY, -1f)
        val savedTimeMs = prefs(this).getLong(KEY_LAST_FIX_TIME_MS, 0L)

        val effectiveAcc = accuracyMeters ?: if (savedAcc >= 0f) savedAcc.toDouble() else null
        val effectiveTimeMs = fixTimestampMs ?: if (savedTimeMs > 0L) savedTimeMs else null

        val body = when {
            !gpsEnabled ->
                "Paused: Device GPS / Location services disabled. Turn on GPS to resume."
            !netConnected && effectiveAcc != null && effectiveTimeMs != null ->
                "Offline · Monitoring locally (±${effectiveAcc.toInt()}m at ${timeFormatter.format(Date(effectiveTimeMs))})"
            powerSave && effectiveAcc != null && effectiveTimeMs != null ->
                "Battery Saver active · Last GPS ±${effectiveAcc.toInt()}m (${timeFormatter.format(Date(effectiveTimeMs))})"
            effectiveAcc != null && effectiveTimeMs != null ->
                "Active (${intervalSeconds}s) · Last GPS ±${effectiveAcc.toInt()}m at ${timeFormatter.format(Date(effectiveTimeMs))}"
            else ->
                "Active (${intervalSeconds}s) · Waiting for initial GPS fix..."
        }

        val notification = buildNotification(this, title = title, body = body)
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.notify(NOTIFICATION_ID, notification)
        } catch (_: Exception) {
        }
    }

    private fun buildNotification(
        context: Context,
        title: String,
        body: String
    ): Notification {
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(contentIntent)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            builder.setVisibility(Notification.VISIBILITY_PUBLIC)
            builder.setCategory(Notification.CATEGORY_SERVICE)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }

        return builder.build()
    }

    companion object {
        const val CHANNEL_ID = "edufyi_hr_gps_tracking"
        const val NOTIFICATION_ID = 4401

        const val ACTION_START = "com.edufyi.hr_gps_companion.action.START_TRACKING"
        const val ACTION_STOP = "com.edufyi.hr_gps_companion.action.STOP_TRACKING"
        const val ACTION_UPDATE_INTERVAL =
            "com.edufyi.hr_gps_companion.action.UPDATE_INTERVAL"

        const val EXTRA_EMPLOYEE_ID = "employeeId"
        const val EXTRA_DEVICE_REG_ID = "deviceRegistrationId"
        const val EXTRA_TRACKING_SESSION_ID = "trackingSessionId"
        const val EXTRA_INTERVAL_SECONDS = "intervalSeconds"
        const val EXTRA_ACCURACY_THRESHOLD = "accuracyThresholdMeters"
        const val EXTRA_STOP_REASON = "stopReason"
        const val EXTRA_STOP_MESSAGE = "stopMessage"

        private const val PREFS_NAME = "edufyi_tracking_state"
        private const val KEY_IS_RUNNING = "is_running"
        private const val KEY_CLEAN_STOP = "clean_stop"
        private const val KEY_INTERRUPTION_REASON = "interruption_reason"
        private const val KEY_EMPLOYEE_ID = "employee_id"
        private const val KEY_DEVICE_REG_ID = "device_registration_id"
        private const val KEY_TRACKING_SESSION_ID = "tracking_session_id"
        private const val KEY_INTERVAL_SECONDS = "interval_seconds"
        private const val KEY_ACCURACY_THRESHOLD = "accuracy_threshold"
        private const val KEY_STARTED_AT_MS = "started_at_ms"
        private const val KEY_LAST_HEARTBEAT_MS = "last_heartbeat_ms"
        private const val KEY_LAST_FIX_TIME_MS = "last_fix_time_ms"
        private const val KEY_LAST_RECEIVED_MS = "last_received_ms"
        private const val KEY_LAST_LAT = "last_lat"
        private const val KEY_LAST_LNG = "last_lng"
        private const val KEY_LAST_ACCURACY = "last_accuracy"
        private const val KEY_TOTAL_FIXES = "total_fixes"

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        private var eventSink: EventChannel.EventSink? = null

        private val uiHandler = Handler(Looper.getMainLooper())

        fun setEventSink(sink: EventChannel.EventSink?) {
            eventSink = sink
        }

        fun startService(
            context: Context,
            employeeId: String,
            intervalSeconds: Int,
            accuracyThresholdMeters: Double,
            deviceRegistrationId: String = "",
            trackingSessionId: String = ""
        ) {
            val intent = Intent(context, ForegroundLocationService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_EMPLOYEE_ID, employeeId)
                putExtra(EXTRA_INTERVAL_SECONDS, intervalSeconds)
                putExtra(EXTRA_ACCURACY_THRESHOLD, accuracyThresholdMeters)
                if (deviceRegistrationId.isNotEmpty()) {
                    putExtra(EXTRA_DEVICE_REG_ID, deviceRegistrationId)
                }
                if (trackingSessionId.isNotEmpty()) {
                    putExtra(EXTRA_TRACKING_SESSION_ID, trackingSessionId)
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stopService(context: Context, reason: String, message: String) {
            if (!isRunning && !prefs(context).getBoolean(KEY_IS_RUNNING, false)) {
                prefs(context).edit()
                    .putBoolean(KEY_IS_RUNNING, false)
                    .putBoolean(KEY_CLEAN_STOP, true)
                    .apply()
                return
            }
            val intent = Intent(context, ForegroundLocationService::class.java).apply {
                action = ACTION_STOP
                putExtra(EXTRA_STOP_REASON, reason)
                putExtra(EXTRA_STOP_MESSAGE, message)
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {
                isRunning = false
                prefs(context).edit()
                    .putBoolean(KEY_IS_RUNNING, false)
                    .putBoolean(KEY_CLEAN_STOP, true)
                    .apply()
            }
        }

        fun updateInterval(context: Context, intervalSeconds: Int) {
            if (!isRunning) {
                return
            }
            val intent = Intent(context, ForegroundLocationService::class.java).apply {
                action = ACTION_UPDATE_INTERVAL
                putExtra(EXTRA_INTERVAL_SECONDS, intervalSeconds)
            }
            context.startService(intent)
        }

        fun clearInterruptionFlag(context: Context) {
            prefs(context).edit()
                .putBoolean(KEY_CLEAN_STOP, true)
                .putString(KEY_INTERRUPTION_REASON, "")
                .apply()
        }

        fun readTelemetrySnapshot(context: Context): Map<String, Any?> {
            val sp = prefs(context)
            val persistedRunning = sp.getBoolean(KEY_IS_RUNNING, false)
            val cleanStop = sp.getBoolean(KEY_CLEAN_STOP, true)
            val wasInterruptedUnexpectedly = persistedRunning && !isRunning && !cleanStop

            if (wasInterruptedUnexpectedly) {
                sp.edit()
                    .putBoolean(KEY_IS_RUNNING, false)
                    .putString(KEY_INTERRUPTION_REASON, "os_process_interrupted")
                    .apply()
            }

            val storedLat = sp.getString(KEY_LAST_LAT, null)?.toDoubleOrNull()
            val storedLng = sp.getString(KEY_LAST_LNG, null)?.toDoubleOrNull()
            val storedAcc = sp.getFloat(KEY_LAST_ACCURACY, -1f)
            val fixTimeMs = sp.getLong(KEY_LAST_FIX_TIME_MS, 0L)
            val heartbeatMs = sp.getLong(KEY_LAST_HEARTBEAT_MS, 0L)
            val startedMs = sp.getLong(KEY_STARTED_AT_MS, 0L)
            val totalFixes = sp.getInt(KEY_TOTAL_FIXES, 0)
            val interruptionReason = sp.getString(KEY_INTERRUPTION_REASON, "") ?: ""

            return mapOf(
                "isServiceRunning" to isRunning,
                "employeeId" to (sp.getString(KEY_EMPLOYEE_ID, "") ?: ""),
                "intervalSeconds" to sp.getInt(KEY_INTERVAL_SECONDS, 30),
                "accuracyThresholdMeters" to sp.getFloat(KEY_ACCURACY_THRESHOLD, 50f).toDouble(),
                "startedAtMs" to if (startedMs > 0L) startedMs else null,
                "lastHeartbeatMs" to if (heartbeatMs > 0L) heartbeatMs else null,
                "lastFixTimestampMs" to if (fixTimeMs > 0L) fixTimeMs else null,
                "lastLatitude" to storedLat,
                "lastLongitude" to storedLng,
                "lastAccuracyMeters" to if (storedAcc >= 0f) storedAcc.toDouble() else null,
                "totalFixes" to totalFixes,
                "hasForegroundPermission" to hasAnyLocationPermission(context),
                "hasBackgroundPermission" to hasBackgroundPermission(context),
                "hasNotificationPermission" to hasNotificationPermission(context),
                "isGpsEnabled" to isLocationServiceEnabled(context),
                "isIgnoringBatteryOptimizations" to isIgnoringBatteryOptimizations(context),
                "isBatterySaverEnabled" to isPowerSaveEnabled(context),
                "isNetworkConnected" to checkNetworkConnected(context),
                "wasInterruptedUnexpectedly" to (
                    wasInterruptedUnexpectedly ||
                        interruptionReason == "os_process_interrupted" ||
                        interruptionReason == "device_rebooted"
                    ),
                "interruptionReason" to interruptionReason
            )
        }

        fun readPersistedResumeConfig(context: Context): Triple<String, Int, Double>? {
            val sp = prefs(context)
            val persistedRunning = sp.getBoolean(KEY_IS_RUNNING, false)
            val cleanStop = sp.getBoolean(KEY_CLEAN_STOP, true)
            if (!persistedRunning || cleanStop) {
                return null
            }
            val empId = sp.getString(KEY_EMPLOYEE_ID, "")?.trim().orEmpty()
            val interval = sp.getInt(KEY_INTERVAL_SECONDS, 30).coerceIn(5, 300)
            val threshold = sp.getFloat(KEY_ACCURACY_THRESHOLD, 50f).toDouble().coerceIn(10.0, 250.0)
            return Triple(empId, interval, threshold)
        }

        fun markInterruptedAfterReboot(context: Context, employeeId: String) {
            prefs(context).edit()
                .putBoolean(KEY_IS_RUNNING, false)
                .putBoolean(KEY_CLEAN_STOP, false)
                .putString(KEY_INTERRUPTION_REASON, "device_rebooted")
                .apply()

            ensureNotificationChannel(context)
            val title = if (employeeId.isNotEmpty()) {
                "Resume Shift Verification · $employeeId"
            } else {
                "Resume Shift Attendance"
            }
            val body = "Phone restarted while your shift was active. Tap to open Edufyi HR ONE."
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val pendingIntent = PendingIntent.getActivity(context, 4402, openAppIntent, pendingFlags)
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            val notification = builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()
            try {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                nm?.notify(NOTIFICATION_ID + 1, notification)
            } catch (_: Exception) {
            }
        }

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        private fun persistConfig(
            context: Context,
            employeeId: String,
            intervalSeconds: Int,
            accuracyThresholdMeters: Double,
            deviceRegId: String = "",
            trackingSessionId: String = ""
        ) {
            val editor = prefs(context).edit()
                .putString(KEY_EMPLOYEE_ID, employeeId)
                .putInt(KEY_INTERVAL_SECONDS, intervalSeconds)
                .putFloat(KEY_ACCURACY_THRESHOLD, accuracyThresholdMeters.toFloat())
            if (deviceRegId.isNotEmpty()) {
                editor.putString(KEY_DEVICE_REG_ID, deviceRegId)
            }
            if (trackingSessionId.isNotEmpty()) {
                editor.putString(KEY_TRACKING_SESSION_ID, trackingSessionId)
            }
            editor.apply()
        }

        private fun persistPendingEventDirectToSqlite(
            context: Context,
            employeeId: String,
            deviceRegId: String,
            trackingSessionId: String,
            latitude: Double,
            longitude: Double,
            accuracy: Double,
            altitude: Double?,
            speed: Double?,
            capturedAtMs: Long,
            createdAtMs: Long
        ) {
            var db: SQLiteDatabase? = null
            try {
                val dbFile = context.getDatabasePath("edufyi_gps_events.db")
                dbFile.parentFile?.mkdirs()
                db = SQLiteDatabase.openOrCreateDatabase(dbFile, null)
                db.execSQL(
                    """
                    CREATE TABLE IF NOT EXISTS gps_location_events (
                        event_id TEXT PRIMARY KEY,
                        employee_id TEXT NOT NULL,
                        device_registration_id TEXT NOT NULL,
                        tracking_session_id TEXT NOT NULL,
                        latitude REAL NOT NULL,
                        longitude REAL NOT NULL,
                        accuracy REAL NOT NULL,
                        altitude REAL,
                        speed REAL,
                        is_mocked INTEGER NOT NULL DEFAULT 0,
                        captured_at_ms INTEGER NOT NULL,
                        captured_at_iso TEXT NOT NULL,
                        sync_status TEXT NOT NULL,
                        attempt_count INTEGER NOT NULL DEFAULT 0,
                        next_retry_at_ms INTEGER,
                        last_attempt_at_ms INTEGER,
                        synced_at_ms INTEGER,
                        last_error_code TEXT,
                        last_error_message TEXT,
                        created_at_ms INTEGER NOT NULL
                    )
                    """.trimIndent()
                )
                val isoFmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
                    timeZone = TimeZone.getTimeZone("UTC")
                }
                val isoStr = isoFmt.format(Date(capturedAtMs))
                val eventId = UUID.randomUUID().toString()
                db.execSQL(
                    """
                    INSERT OR IGNORE INTO gps_location_events (
                        event_id, employee_id, device_registration_id, tracking_session_id,
                        latitude, longitude, accuracy, altitude, speed, is_mocked,
                        captured_at_ms, captured_at_iso, sync_status, attempt_count, created_at_ms
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, 'pending', 0, ?)
                    """.trimIndent(),
                    arrayOf<Any?>(
                        eventId,
                        employeeId.trim().uppercase(Locale.US),
                        deviceRegId,
                        trackingSessionId,
                        latitude,
                        longitude,
                        accuracy,
                        altitude,
                        speed,
                        capturedAtMs,
                        isoStr,
                        createdAtMs
                    )
                )
            } catch (_: Exception) {
            } finally {
                try {
                    db?.close()
                } catch (_: Exception) {
                }
            }
        }

        private fun markInterruptedOrRevoked(
            context: Context,
            reason: String,
            message: String
        ) {
            prefs(context).edit()
                .putBoolean(KEY_IS_RUNNING, false)
                .putBoolean(KEY_CLEAN_STOP, true)
                .putString(KEY_INTERRUPTION_REASON, reason)
                .apply()
        }

        private fun emitEvent(payload: Map<String, Any?>) {
            uiHandler.post {
                try {
                    eventSink?.success(payload)
                } catch (_: Exception) {
                }
            }
        }

        fun hasAnyLocationPermission(context: Context): Boolean {
            val fine = context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
            val coarse = context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
            return fine || coarse
        }

        fun hasBackgroundPermission(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                return hasAnyLocationPermission(context)
            }
            return context.checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        }

        fun hasNotificationPermission(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                return true
            }
            return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        }

        fun isLocationServiceEnabled(context: Context): Boolean {
            val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                ?: return false
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                lm.isLocationEnabled
            } else {
                @Suppress("DEPRECATION")
                lm.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
            }
        }

        fun isIgnoringBatteryOptimizations(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                return true
            }
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                ?: return true
            return pm.isIgnoringBatteryOptimizations(context.packageName)
        }

        fun isPowerSaveEnabled(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) {
                return false
            }
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                ?: return false
            return pm.isPowerSaveMode
        }

        fun checkNetworkConnected(context: Context): Boolean {
            val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val activeNetwork = cm.activeNetwork ?: return false
                val caps = cm.getNetworkCapabilities(activeNetwork) ?: return false
                return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            }
            @Suppress("DEPRECATION")
            return cm.activeNetworkInfo?.isConnected == true
        }

        private fun isMockLocationCompat(location: Location): Boolean {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                location.isMock
            } else {
                @Suppress("DEPRECATION")
                location.isFromMockProvider
            }
        }

        private fun ensureNotificationChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                if (nm != null && nm.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "Shift Attendance Verification",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply {
                        description =
                            "Visible persistent status notification during active Edufyi HR ONE shift verification."
                        setShowBadge(false)
                        enableVibration(false)
                        setSound(null, null)
                    }
                    nm.createNotificationChannel(channel)
                }
            }
        }
    }
}
