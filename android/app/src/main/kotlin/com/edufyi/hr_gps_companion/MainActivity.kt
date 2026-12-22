package com.edufyi.hr_gps_companion

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.print.PrintAttributes
import android.print.PrintManager
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Base64
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val DEVICE_INFO_CHANNEL = "com.edufyi.hr_gps_companion/device_info"
        private const val TRACKING_METHOD_CHANNEL =
            "com.edufyi.hr_gps_companion/background_tracking"
        private const val TRACKING_EVENT_CHANNEL =
            "com.edufyi.hr_gps_companion/background_tracking_events"
        private const val PLATFORM_BRIDGE_CHANNEL =
            "com.edufyi.hr_gps_companion/platform_bridge"
        private const val REQUEST_CODE_PICK_FILE = 4901
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4902
    }

    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingNotifPermResult: MethodChannel.Result? = null
    private var pendingPickMaxBytes: Int = 10 * 1024 * 1024
    private var pendingPickCompressMaxDim: Int = 1400
    private var activePrintWebView: WebView? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEVICE_INFO_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDeviceInfo" -> result.success(readDeviceInfo())
                "getWifiInfo" -> result.success(readWifiInfo())
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            TRACKING_METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startTrackingService" -> {
                    val employeeId = call.argument<String>("employeeId") ?: ""
                    val deviceRegId = call.argument<String>("deviceRegistrationId") ?: ""
                    val trackingSessionId = call.argument<String>("trackingSessionId") ?: ""
                    val intervalSeconds = call.argument<Int>("intervalSeconds") ?: 30
                    val accuracyThreshold =
                        call.argument<Double>("accuracyThresholdMeters") ?: 50.0
                    if (!ForegroundLocationService.hasAnyLocationPermission(this)) {
                        result.error(
                            "PERMISSION_DENIED",
                            "Foreground location permission is required.",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    ForegroundLocationService.startService(
                        context = this,
                        employeeId = employeeId,
                        intervalSeconds = intervalSeconds,
                        accuracyThresholdMeters = accuracyThreshold,
                        deviceRegistrationId = deviceRegId,
                        trackingSessionId = trackingSessionId
                    )
                    result.success(ForegroundLocationService.readTelemetrySnapshot(this))
                }

                "stopTrackingService" -> {
                    val reason = call.argument<String>("reason") ?: "manual_stop"
                    val message = call.argument<String>("message")
                        ?: "Attendance GPS tracking stopped."
                    ForegroundLocationService.stopService(
                        context = this,
                        reason = reason,
                        message = message
                    )
                    result.success(ForegroundLocationService.readTelemetrySnapshot(this))
                }

                "updateTrackingInterval" -> {
                    val intervalSeconds = call.argument<Int>("intervalSeconds") ?: 30
                    ForegroundLocationService.updateInterval(this, intervalSeconds)
                    result.success(true)
                }

                "getTrackingSnapshot" -> {
                    result.success(ForegroundLocationService.readTelemetrySnapshot(this))
                }

                "clearInterruptionFlag" -> {
                    ForegroundLocationService.clearInterruptionFlag(this)
                    result.success(true)
                }

                "openBatteryOptimizationSettings" -> {
                    result.success(openBatterySettings())
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PLATFORM_BRIDGE_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickFile" -> {
                    if (pendingPickResult != null) {
                        result.error("PICKER_BUSY", "File picker is already open.", null)
                        return@setMethodCallHandler
                    }
                    val imagesOnly = call.argument<Boolean>("imagesOnly") ?: false
                    pendingPickMaxBytes = call.argument<Int>("maxBytes") ?: (10 * 1024 * 1024)
                    pendingPickCompressMaxDim = call.argument<Int>("compressMaxDim") ?: 1400
                    pendingPickResult = result
                    launchDocumentPicker(imagesOnly)
                }

                "printOrSavePayslipHtml" -> {
                    val htmlContent = call.argument<String>("htmlContent") ?: ""
                    val jobName = call.argument<String>("jobName") ?: "Edufyi_Payslip"
                    if (htmlContent.isBlank()) {
                        result.error("INVALID_HTML", "Payslip HTML content is empty.", null)
                    } else {
                        printHtmlDocument(htmlContent, jobName, result)
                    }
                }

                "exportStructuredPayslipPdf" -> {
                    val payload = call.arguments as? Map<*, *>
                    if (payload == null) {
                        result.error("INVALID_PAYLOAD", "Payslip data is required.", null)
                    } else {
                        try {
                            val filePath = buildStructuredPayslipPdf(payload)
                            result.success(filePath)
                        } catch (ex: Exception) {
                            result.error("PDF_ERROR", ex.message ?: "Unable to create PDF.", null)
                        }
                    }
                }

                "shareFile" -> {
                    val filePath = call.argument<String>("filePath") ?: ""
                    val mimeType = call.argument<String>("mimeType") ?: "application/pdf"
                    val title = call.argument<String>("title") ?: "Share Document"
                    result.success(shareLocalFile(filePath, mimeType, title))
                }

                "openFile" -> {
                    val filePath = call.argument<String>("filePath") ?: ""
                    val mimeType = call.argument<String>("mimeType") ?: "application/pdf"
                    result.success(openLocalFile(filePath, mimeType))
                }

                "openExternalUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    result.success(openUrl(url))
                }

                "setTrackingContext" -> {
                    val devId = call.argument<String>("deviceRegistrationId") ?: ""
                    val sessId = call.argument<String>("trackingSessionId") ?: ""
                    getSharedPreferences("edufyi_tracking_state", Context.MODE_PRIVATE)
                        .edit()
                        .putString("device_registration_id", devId)
                        .putString("tracking_session_id", sessId)
                        .apply()
                    result.success(true)
                }

                "canCheckBiometrics" -> {
                    result.success(canAuthenticateWithBiometrics())
                }

                "authenticateBiometric" -> {
                    val title = call.argument<String>("title") ?: "Sign in to Edufyi HR ONE"
                    val subtitle = call.argument<String>("subtitle") ?: "Verify your fingerprint to continue"
                    triggerBiometricPrompt(title, subtitle, result)
                }

                "playNotificationChime" -> {
                    val type = call.argument<String>("type") ?: "notification"
                    playSynthesizedChime(type)
                    result.success(true)
                }

                "showLocalNotification" -> {
                    val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 100000).toInt()
                    val title = call.argument<String>("title") ?: "Edufyi HR ONE"
                    val body = call.argument<String>("body") ?: ""
                    val playSound = call.argument<Boolean>("playSound") ?: true
                    val enableVibration = call.argument<Boolean>("enableVibration") ?: true
                    showLiveNotificationAlert(id, title, body, playSound, enableVibration)
                    result.success(true)
                }

                "areNotificationsEnabled" -> {
                    result.success(areOsNotificationsEnabled())
                }

                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                            PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            result.success(areOsNotificationsEnabled())
                        } else {
                            pendingNotifPermResult?.success(false)
                            pendingNotifPermResult = result
                            @Suppress("DEPRECATION")
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_CODE_POST_NOTIFICATIONS
                            )
                        }
                    } else {
                        result.success(areOsNotificationsEnabled())
                    }
                }

                "syncAppBadgeCount" -> {
                    result.success(true)
                }

                "openAppNotificationSettings" -> {
                    result.success(openNotificationSettings())
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            TRACKING_EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                ForegroundLocationService.setEventSink(events)
            }

            override fun onCancel(arguments: Any?) {
                ForegroundLocationService.setEventSink(null)
            }
        })
    }

    private fun launchDocumentPicker(imagesOnly: Boolean) {
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = if (imagesOnly) "image/*" else "*/*"
                if (!imagesOnly) {
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf(
                            "application/pdf",
                            "image/*",
                            "application/msword",
                            "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                        )
                    )
                }
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_CODE_PICK_FILE)
        } catch (ex: Exception) {
            val res = pendingPickResult
            pendingPickResult = null
            res?.error("PICKER_FAILED", ex.message ?: "Unable to launch file picker.", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_CODE_PICK_FILE) {
            val res = pendingPickResult
            pendingPickResult = null
            if (res == null) {
                super.onActivityResult(requestCode, resultCode, data)
                return
            }
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res.success(null)
                return
            }
            try {
                val uri = data.data!!
                val picked = readPickedUri(uri)
                res.success(picked)
            } catch (ex: Exception) {
                res.error("FILE_READ_FAILED", ex.message ?: "Unable to read selected file.", null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    @Deprecated("Deprecated in Java")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == REQUEST_CODE_POST_NOTIFICATIONS) {
            val res = pendingNotifPermResult
            pendingNotifPermResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            res?.success(granted && areOsNotificationsEnabled())
            return
        }
        @Suppress("DEPRECATION")
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun areOsNotificationsEnabled(): Boolean {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        val channelEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            manager?.areNotificationsEnabled() ?: true
        } else {
            true
        }
        val runtimeGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        return channelEnabled && runtimeGranted
    }

    private fun openNotificationSettings(): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun readPickedUri(uri: Uri): Map<String, Any?> {
        val resolver = contentResolver
        var fileName = "document"
        var declaredSize = -1L
        resolver.query(uri, null, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                if (nameIdx >= 0) fileName = cursor.getString(nameIdx) ?: fileName
                if (sizeIdx >= 0) declaredSize = cursor.getLong(sizeIdx)
            }
        }
        var mimeType = resolver.getType(uri) ?: "application/octet-stream"
        if (declaredSize > 30L * 1024L * 1024L && !mimeType.startsWith("image/")) {
            throw IllegalArgumentException("File exceeds maximum permitted upload size.")
        }

        val rawBytes = resolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw IllegalStateException("Could not open selected file.")

        var outBytes = rawBytes
        if (mimeType.startsWith("image/") && rawBytes.isNotEmpty()) {
            val bitmap = BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size)
            if (bitmap != null) {
                val scaled = scaleBitmap(bitmap, pendingPickCompressMaxDim)
                val baos = ByteArrayOutputStream()
                var quality = 84
                scaled.compress(Bitmap.CompressFormat.JPEG, quality, baos)
                while (baos.size() > pendingPickMaxBytes && quality > 45) {
                    baos.reset()
                    quality -= 10
                    scaled.compress(Bitmap.CompressFormat.JPEG, quality, baos)
                }
                if (scaled !== bitmap) {
                    scaled.recycle()
                }
                bitmap.recycle()
                outBytes = baos.toByteArray()
                mimeType = "image/jpeg"
                if (!fileName.lowercase(Locale.US).endsWith(".jpg") &&
                    !fileName.lowercase(Locale.US).endsWith(".jpeg")
                ) {
                    val dot = fileName.lastIndexOf('.')
                    fileName = (if (dot > 0) fileName.substring(0, dot) else fileName) + ".jpg"
                }
            }
        }

        if (outBytes.size > pendingPickMaxBytes) {
            val mb = String.format(Locale.US, "%.1f", pendingPickMaxBytes / (1024.0 * 1024.0))
            throw IllegalArgumentException("Selected file exceeds ${mb} MB limit.")
        }

        val base64Data = Base64.encodeToString(outBytes, Base64.NO_WRAP)
        val dataUrl = "data:$mimeType;base64,$base64Data"
        return mapOf(
            "fileName" to fileName,
            "mimeType" to mimeType,
            "sizeBytes" to outBytes.size,
            "base64Data" to base64Data,
            "dataUrl" to dataUrl
        )
    }

    private fun scaleBitmap(src: Bitmap, maxDim: Int): Bitmap {
        val w = src.width
        val h = src.height
        if (w <= maxDim && h <= maxDim) return src
        val ratio = maxDim.toFloat() / maxOf(w, h).toFloat()
        val nw = maxOf(1, (w * ratio).toInt())
        val nh = maxOf(1, (h * ratio).toInt())
        return Bitmap.createScaledBitmap(src, nw, nh, true)
    }

    private fun printHtmlDocument(
        htmlContent: String,
        jobName: String,
        result: MethodChannel.Result
    ) {
        runOnUiThread {
            try {
                val webView = WebView(this)
                activePrintWebView = webView
                webView.settings.javaScriptEnabled = false
                webView.webViewClient = object : WebViewClient() {
                    override fun shouldOverrideUrlLoading(
                        view: WebView?,
                        request: WebResourceRequest?
                    ): Boolean = true

                    override fun onPageFinished(view: WebView?, url: String?) {
                        try {
                            val printManager =
                                getSystemService(Context.PRINT_SERVICE) as? PrintManager
                            if (printManager == null) {
                                result.error("PRINT_UNAVAILABLE", "Android print service unavailable.", null)
                                return
                            }
                            val adapter = webView.createPrintDocumentAdapter(jobName)
                            printManager.print(
                                jobName,
                                adapter,
                                PrintAttributes.Builder()
                                    .setMediaSize(PrintAttributes.MediaSize.ISO_A4)
                                    .build()
                            )
                            result.success(true)
                        } catch (ex: Exception) {
                            result.error("PRINT_FAILED", ex.message ?: "Print failed.", null)
                        }
                    }
                }
                webView.loadDataWithBaseURL(null, htmlContent, "text/html", "UTF-8", null)
            } catch (ex: Exception) {
                result.error("PRINT_INIT_FAILED", ex.message ?: "Failed to initialize print preview.", null)
            }
        }
    }

    private fun buildStructuredPayslipPdf(payload: Map<*, *>): String {
        val doc = PdfDocument()
        val pageInfo = PdfDocument.PageInfo.Builder(595, 842, 1).create()
        val page = doc.startPage(pageInfo)
        val canvas: Canvas = page.canvas

        val brandPaint = Paint().apply {
            color = Color.parseColor("#006E6F")
            style = Paint.Style.FILL
        }
        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val subtitlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#E1F1F0")
            textSize = 10.5f
        }
        val headingPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#0A2328")
            textSize = 12f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#586D72")
            textSize = 10f
        }
        val valuePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#0A2328")
            textSize = 10.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val borderPaint = Paint().apply {
            color = Color.parseColor("#D6E2E3")
            strokeWidth = 1f
            style = Paint.Style.STROKE
        }
        val softBgPaint = Paint().apply {
            color = Color.parseColor("#F3F8F8")
            style = Paint.Style.FILL
        }

        fun str(key: String, fallback: String = "-"): String {
            val v = payload[key]?.toString()?.trim()
            return if (v.isNullOrEmpty()) fallback else v
        }

        // Header banner
        canvas.drawRect(0f, 0f, 595f, 82f, brandPaint)
        canvas.drawText(str("companyName", "Elythra Edufyi Tech Solutions Pvt. Ltd."), 32f, 36f, titlePaint)
        canvas.drawText("Payslip · ${str("month", "")}  |  ${str("companyAddress", "Ignite Campus")}", 32f, 56f, subtitlePaint)

        var y = 108f
        canvas.drawText("Employee & Pay Period Details", 32f, y, headingPaint)
        y += 10f
        canvas.drawRect(32f, y, 563f, y + 92f, softBgPaint)
        canvas.drawRect(32f, y, 563f, y + 92f, borderPaint)

        fun drawPair(x: Float, rowY: Float, label: String, value: String) {
            canvas.drawText(label, x, rowY, labelPaint)
            canvas.drawText(value.take(36), x, rowY + 13f, valuePaint)
        }

        drawPair(44f, y + 18f, "Employee Name", str("employeeName"))
        drawPair(230f, y + 18f, "Employee ID", str("employeeId"))
        drawPair(405f, y + 18f, "Department", str("department"))

        drawPair(44f, y + 54f, "Designation", str("designation"))
        drawPair(230f, y + 54f, "Paid / Working Days", "${str("paidDays", "0")} / ${str("workingDays", "30")} (LOP: ${str("lopDays", "0")})")
        drawPair(405f, y + 54f, "Bank / IFSC", "${str("bankName")} · ${str("accountNumber")}")

        y += 116f

        val earnings = (payload["earningsList"] as? List<*>) ?: emptyList<Any>()
        val deductions = (payload["deductionsList"] as? List<*>) ?: emptyList<Any>()
        val rowCount = maxOf(earnings.size, deductions.size, 1)

        canvas.drawText("Earnings", 32f, y, headingPaint)
        canvas.drawText("Deductions", 312f, y, headingPaint)
        y += 8f
        val tableTop = y
        val tableBottom = y + 24f + rowCount * 22f
        canvas.drawRect(32f, tableTop, 563f, tableBottom, borderPaint)
        canvas.drawLine(297f, tableTop, 297f, tableBottom, borderPaint)

        var ey = tableTop + 18f
        for (i in 0 until rowCount) {
            if (i < earnings.size) {
                val item = earnings[i] as? Map<*, *>
                val name = item?.get("name")?.toString() ?: ""
                val amt = item?.get("amount")?.toString() ?: "0"
                canvas.drawText(name.take(26), 42f, ey, labelPaint)
                canvas.drawText(amt, 215f, ey, valuePaint)
            }
            if (i < deductions.size) {
                val item = deductions[i] as? Map<*, *>
                val name = item?.get("name")?.toString() ?: ""
                val amt = item?.get("amount")?.toString() ?: "0"
                canvas.drawText(name.take(26), 308f, ey, labelPaint)
                canvas.drawText(amt, 480f, ey, valuePaint)
            }
            ey += 22f
        }

        y = tableBottom + 18f
        canvas.drawRect(32f, y, 563f, y + 66f, softBgPaint)
        canvas.drawRect(32f, y, 563f, y + 66f, borderPaint)
        drawPair(44f, y + 22f, "Gross Earnings", str("grossEarningsFormatted", "0"))
        drawPair(220f, y + 22f, "Total Deductions", str("totalDeductionsFormatted", "0"))
        drawPair(400f, y + 22f, "Net Pay", str("netPayFormatted", "0"))

        val netWords = str("netPayInWords", "")
        if (netWords != "-") {
            canvas.drawText("In words: $netWords".take(85), 44f, y + 54f, labelPaint)
        }

        canvas.drawText(
            "System-generated official payslip from Edufyi HR ONE",
            32f,
            806f,
            labelPaint
        )

        doc.finishPage(page)

        val safeEmp = str("employeeId", "EMP").replace(Regex("[^A-Za-z0-9_-]"), "_")
        val safeMonth = str("month", "Payslip").replace(Regex("[^A-Za-z0-9_-]"), "_")
        val outFile = File(cacheDir, "Payslip_${safeEmp}_${safeMonth}.pdf")
        FileOutputStream(outFile).use { fos ->
            doc.writeTo(fos)
        }
        doc.close()
        return outFile.absolutePath
    }

    private fun shareLocalFile(filePath: String, mimeType: String, title: String): Boolean {
        return try {
            val file = File(filePath)
            if (!file.exists()) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, title)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, title))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openLocalFile(filePath: String, mimeType: String): Boolean {
        return try {
            val file = File(filePath)
            if (!file.exists()) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mimeType)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openUrl(url: String): Boolean {
        return try {
            if (url.isBlank()) return false
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun readWifiInfo(): Map<String, Any?> {
        var ssid: String? = null
        var bssid: String? = null
        var isWifiConnected = false

        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && cm != null) {
                val active = cm.activeNetwork
                val caps = if (active != null) cm.getNetworkCapabilities(active) else null
                isWifiConnected = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && caps != null) {
                    val info = caps.transportInfo as? WifiInfo
                    if (info != null) {
                        val rawSsid = info.ssid?.removePrefix("\"")?.removeSuffix("\"")
                        if (!rawSsid.isNullOrBlank() && rawSsid != "<unknown ssid>") {
                            ssid = rawSsid
                        }
                        val rawBssid = info.bssid
                        if (!rawBssid.isNullOrBlank() && rawBssid != "02:00:00:00:00:00") {
                            bssid = rawBssid.uppercase(Locale.US)
                        }
                    }
                }
            }
            if ((ssid == null || bssid == null)) {
                @Suppress("DEPRECATION")
                val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                @Suppress("DEPRECATION")
                val info = wm?.connectionInfo
                if (info != null && info.networkId != -1) {
                    isWifiConnected = true
                    if (ssid == null) {
                        val rawSsid = info.ssid?.removePrefix("\"")?.removeSuffix("\"")
                        if (!rawSsid.isNullOrBlank() && rawSsid != "<unknown ssid>") {
                            ssid = rawSsid
                        }
                    }
                    if (bssid == null && !info.bssid.isNullOrBlank() && info.bssid != "02:00:00:00:00:00") {
                        bssid = info.bssid.uppercase(Locale.US)
                    }
                }
            }
        } catch (_: Exception) {
        }

        return mapOf(
            "isWifiConnected" to isWifiConnected,
            "ssid" to ssid,
            "bssid" to bssid
        )
    }

    private fun canAuthenticateWithBiometrics(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return try {
                val mgr = getSystemService(android.hardware.biometrics.BiometricManager::class.java)
                val status = mgr?.canAuthenticate()
                status == android.hardware.biometrics.BiometricManager.BIOMETRIC_SUCCESS
            } catch (_: Exception) {
                packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            return packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
        }
        return false
    }

    private fun triggerBiometricPrompt(
        title: String,
        subtitle: String,
        result: MethodChannel.Result
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            result.error("BIOMETRIC_UNSUPPORTED", "Android 9 or higher is required for biometric login.", null)
            return
        }
        try {
            var completed = false
            val cancellationSignal = android.os.CancellationSignal()
            val promptBuilder = android.hardware.biometrics.BiometricPrompt.Builder(this)
                .setTitle(title)
                .setSubtitle(subtitle)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                promptBuilder.setAllowedAuthenticators(
                    android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_STRONG or
                        android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK
                )
            }
            promptBuilder.setNegativeButton(
                "Use Password",
                mainExecutor
            ) { _, _ ->
                if (!completed) {
                    completed = true
                    result.success(false)
                }
            }

            val callback = object : android.hardware.biometrics.BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(authResult: android.hardware.biometrics.BiometricPrompt.AuthenticationResult?) {
                    super.onAuthenticationSucceeded(authResult)
                    if (!completed) {
                        completed = true
                        result.success(true)
                    }
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                    super.onAuthenticationError(errorCode, errString)
                    if (!completed) {
                        completed = true
                        if (errorCode == 13 ||
                            errorCode == android.hardware.biometrics.BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED ||
                            errorCode == android.hardware.biometrics.BiometricPrompt.BIOMETRIC_ERROR_CANCELED
                        ) {
                            result.success(false)
                        } else {
                            result.error("BIOMETRIC_ERROR", errString?.toString() ?: "Biometric authentication failed.", null)
                        }
                    }
                }
            }

            promptBuilder.build().authenticate(cancellationSignal, mainExecutor, callback)
        } catch (ex: Exception) {
            result.error("BIOMETRIC_EXCEPTION", ex.message ?: "Unable to start biometric authentication.", null)
        }
    }

    private fun playSynthesizedChime(type: String) {
        val audioMgr = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (audioMgr != null && audioMgr.ringerMode != AudioManager.RINGER_MODE_NORMAL) {
            return
        }
        Thread {
            try {
                val sampleRate = 44100
                // Match web soundHelper.js chimes: D5->A5 for notification, C5->E5->G5 for announcement
                val tones: List<Triple<Double, Double, Double>> = when (type) {
                    "announcement" -> listOf(
                        Triple(523.25, 0.0, 0.16),
                        Triple(659.25, 0.10, 0.20),
                        Triple(783.99, 0.21, 0.32)
                    )
                    "success" -> listOf(
                        Triple(659.25, 0.0, 0.14),
                        Triple(987.77, 0.08, 0.24)
                    )
                    else -> listOf(
                        Triple(587.33, 0.0, 0.15),
                        Triple(880.00, 0.09, 0.25)
                    )
                }
                val totalSeconds = 0.62
                val totalSamples = (sampleRate * totalSeconds).toInt()
                val pcm = ShortArray(totalSamples)
                for ((freq, startSec, durSec) in tones) {
                    val startSample = (startSec * sampleRate).toInt()
                    val endSample = minOf(totalSamples, ((startSec + durSec) * sampleRate).toInt())
                    for (i in startSample until endSample) {
                        val localT = (i - startSample).toDouble() / sampleRate.toDouble()
                        val attack = minOf(1.0, localT / 0.015)
                        val decay = kotlin.math.exp(-localT * (6.0 / durSec))
                        val sample = kotlin.math.sin(2.0 * Math.PI * freq * localT) * 0.32 * attack * decay
                        val mixed = pcm[i] + (sample * Short.MAX_VALUE).toInt()
                        pcm[i] = mixed.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                    }
                }
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(pcm.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(pcm, 0, pcm.size)
                track.play()
                Thread.sleep((totalSeconds * 1000).toLong() + 120)
                track.release()
            } catch (_: Exception) {
            }
        }.start()
    }

    private fun showLiveNotificationAlert(
        id: Int,
        title: String,
        body: String,
        playSound: Boolean,
        enableVibration: Boolean
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) return
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val channelId = if (playSound) "edufyi_hr_live_alerts_sound" else "edufyi_hr_live_alerts_silent"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (manager.getNotificationChannel(channelId) == null) {
                val ch = NotificationChannel(
                    channelId,
                    if (playSound) "Edufyi HR Alerts (Sound)" else "Edufyi HR Alerts (Silent)",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Real-time leaves, attendance, tasks and HR announcements"
                    enableVibration(enableVibration)
                    if (!playSound) setSound(null, null)
                }
                manager.createNotificationChannel(ch)
            }
        }
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pending = PendingIntent.getActivity(this, id, launchIntent, pendingFlags)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notif = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        manager.notify(id, notif)
    }

    override fun onDestroy() {
        activePrintWebView?.destroy()
        activePrintWebView = null
        ForegroundLocationService.setEventSink(null)
        super.onDestroy()
    }

    private fun openBatterySettings(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val generalIntent =
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                startActivity(generalIntent)
                return true
            } catch (_: Exception) {
                try {
                    val appSettingsIntent =
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                    startActivity(appSettingsIntent)
                    return true
                } catch (_: Exception) {
                    return false
                }
            }
        }
        return true
    }

    private fun readDeviceInfo(): Map<String, Any?> {
        val packageInfo = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
        } catch (_: Exception) {
            null
        }

        val versionCode = if (packageInfo != null) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageInfo.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                packageInfo.versionCode.toLong()
            }
        } else {
            1L
        }

        return mapOf(
            "platform" to "Android",
            "manufacturer" to Build.MANUFACTURER,
            "brand" to Build.BRAND,
            "model" to Build.MODEL,
            "device" to Build.DEVICE,
            "hardware" to Build.HARDWARE,
            "osVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "securityPatch" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) Build.VERSION.SECURITY_PATCH else null,
            "packageName" to packageName,
            "appVersion" to (packageInfo?.versionName ?: "2.0.0"),
            "buildNumber" to versionCode.toString(),
            "isPhysicalDevice" to !isEmulator(),
            "hasForegroundPermission" to ForegroundLocationService.hasAnyLocationPermission(this),
            "hasBackgroundPermission" to ForegroundLocationService.hasBackgroundPermission(this),
            "isLocationServiceEnabled" to ForegroundLocationService.isLocationServiceEnabled(this)
        )
    }

    private fun isEmulator(): Boolean {
        return (Build.FINGERPRINT.startsWith("generic")
            || Build.FINGERPRINT.startsWith("unknown")
            || Build.MODEL.contains("google_sdk")
            || Build.MODEL.contains("Emulator")
            || Build.MODEL.contains("Android SDK built for x86")
            || Build.MANUFACTURER.contains("Genymotion")
            || (Build.BRAND.startsWith("generic") && Build.DEVICE.startsWith("generic"))
            || Build.PRODUCT == "google_sdk")
    }
}
