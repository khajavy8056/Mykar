package com.mykar.app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ClipData
import android.content.ContentResolver
import android.content.Intent
import android.content.pm.PackageManager
import android.content.ActivityNotFoundException
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * Activity اصلی اپ Mykar.
 * از FlutterFragmentActivity استفاده می‌شود تا local_auth (اثر انگشت) کار کند.
 *
 * کانال بومی «com.mykar.app/native»:
 *  - ping                     → pong
 *  - canInstallPackages       → آیا اجازه نصب بسته (منابع ناشناس) داده شده است
 *  - openInstallSettings      → باز کردن صفحه اجازه نصب همین برنامه
 *  - installApk(path)         → باز کردن نصب‌کننده اندروید برای APK دانلودشده
 *  - hasSmsPermission         → آیا اجازه خواندن پیامک داده شده است
 *  - requestSmsPermission     → درخواست اجازه خواندن پیامک (پاسخ در قالب وضعیت فعلی)
 *  - readInboxSms(since, limit)→ خواندن پیامک‌های ورودی بانکی (فقط متن/فرستنده/زمان)
 *  - notifyBankSms(title,body)→ اعلان با صداي اختصاصی برنامه (res/raw/mykar_chime)
 *  - playSound(name, volume)  → پخش صدای اختصاصی رویداد (ورود/خروج/دریافت/هزینه/حقوق/موفقیت)
 *  - stopSounds               → توقف همهٔ صداها
 */
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.mykar.app/native"
    private val smsPermissionRequest = 4711

    // صداهای اختصاصی برنامه (SoundPool: تأخیر کم، هم‌زمانی کنترل‌شده)
    private var soundPool: SoundPool? = null
    private val soundIds = HashMap<String, Int>()
    private var lastSoundAt = 0L
    private var lastSoundName = ""

    private fun ensureSounds() {
        if (soundPool != null) return
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val pool = SoundPool.Builder().setMaxStreams(2).setAudioAttributes(attrs).build()
        val map = mapOf(
            "checkin" to R.raw.snd_checkin,
            "checkout" to R.raw.snd_checkout,
            "income" to R.raw.snd_income,
            "expense" to R.raw.snd_expense,
            "salary" to R.raw.snd_salary,
            "success" to R.raw.snd_success
        )
        for ((name, res) in map) {
            soundIds[name] = pool.load(this, res, 1)
        }
        soundPool = pool
    }

    private fun playSound(name: String, volume: Float, result: MethodChannel.Result) {
        try {
            ensureSounds()
            val pool = soundPool ?: run { result.success(false); return }
            val id = soundIds[name] ?: run { result.success(false); return }

            // احترام به حالت بی‌صدا/لرزان دستگاه
            val am = getSystemService(AUDIO_SERVICE) as? AudioManager
            val mode = am?.ringerMode ?: AudioManager.RINGER_MODE_NORMAL
            if (mode != AudioManager.RINGER_MODE_NORMAL) {
                result.success(false)
                return
            }
            // جلوگیری از پخش هم‌زمان/تکراری پشت سر هم (حداقل ۲۵۰ میلی‌ثانیه فاصله)
            val now = System.currentTimeMillis()
            if (name == lastSoundName && now - lastSoundAt < 250) {
                result.success(false)
                return
            }
            lastSoundAt = now
            lastSoundName = name
            val vol = volume.coerceIn(0f, 1f)
            pool.play(id, vol, vol, 1, 0, 1f)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "ping" -> result.success("pong")

                "canInstallPackages" -> {
                    val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        packageManager.canRequestPackageInstalls()
                    } else {
                        true
                    }
                    result.success(allowed)
                }

                "openInstallSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                            intent.data = Uri.parse("package:$packageName")
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            fallback.data = Uri.parse("package:$packageName")
                            fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(fallback)
                            result.success(true)
                        } catch (e2: Exception) {
                            result.success(false)
                        }
                    }
                }

                "installApk" -> {
                    val path = call.argument<String>("path")
                    val file = if (path.isNullOrEmpty()) null else File(path)
                    if (file == null || !file.exists() || file.length() == 0L) {
                        result.success(mapOf("ok" to false, "code" to "file_missing", "detail" to "فایل APK پیدا نشد"))
                        return@setMethodCallHandler
                    }
                    // اجازه «نصب از منابع ناشناس» باید پیش از باز کردن نصب‌کننده داده شده باشد
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                        openInstallSettingsSafely()
                        result.success(mapOf("ok" to false, "code" to "permission_required", "detail" to "اجازهٔ نصب برنامه‌های ناشناس داده نشده است"))
                        return@setMethodCallHandler
                    }
                    result.success(openInstaller(file, packageName))
                }

                "hasSmsPermission" -> result.success(hasSmsPermission())

                "requestSmsPermission" -> {
                    try {
                        if (!hasSmsPermission()) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.READ_SMS),
                                smsPermissionRequest
                            )
                        }
                        result.success(hasSmsPermission())
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }

                "readInboxSms" -> {
                    if (!hasSmsPermission()) {
                        result.error("no_permission", "اجازه خواندن پیامک داده نشده است", null)
                        return@setMethodCallHandler
                    }
                    val since = call.argument<Number>("since")?.toLong() ?: 0L
                    val limit = call.argument<Number>("limit")?.toInt() ?: 200
                    try {
                        result.success(readInboxSms(since, limit))
                    } catch (e: Exception) {
                        result.error("sms_error", e.message, null)
                    }
                }

                "notifyBankSms" -> {
                    val title = call.argument<String>("title") ?: "پیامک بانکی"
                    val body = call.argument<String>("body") ?: ""
                    val smsId = call.argument<String>("id") ?: ""
                    try {
                        showBankSmsNotification(title, body, smsId)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }

                "playSound" -> {
                    val name = call.argument<String>("name") ?: "success"
                    val volume = (call.argument<Double>("volume") ?: 0.8).toFloat()
                    playSound(name, volume, result)
                }

                "stopSounds" -> {
                    try {
                        soundPool?.autoPause()
                    } catch (_: Exception) {}
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }


    /** رفتن به صفحهٔ اجازهٔ نصب (با fallback به صفحهٔ جزئیات برنامه) */
    private fun openInstallSettingsSafely() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                intent.data = Uri.parse("package:$packageName")
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
            }
        } catch (e: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                fallback.data = Uri.parse("package:$packageName")
                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(fallback)
            } catch (_: Exception) {}
        }
    }

    /**
     * فایل ممکن است بیرون از مسیرهای مجاز FileProvider باشد (مثلاً دانلود در حافظهٔ خارجی)؛
     * در این حالت یک کپی در cacheDir می‌سازیم و همان را به نصب‌کننده می‌دهیم.
     */
    private fun providerUriFor(file: File): Uri {
        return try {
            FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
        } catch (e: IllegalArgumentException) {
            val safe = File(cacheDir, "mykar-update.apk")
            file.inputStream().use { input ->
                FileOutputStream(safe).use { output -> input.copyTo(output) }
            }
            FileProvider.getUriForFile(this, "$packageName.fileprovider", safe)
        }
    }

    /** باز کردن نصب‌کنندهٔ اندروید با چند مسیر و گزارش دقیق خطا */
    private fun openInstaller(file: File, packageName: String): Map<String, Any?> {
        val uri = try {
            providerUriFor(file)
        } catch (e: Exception) {
            return mapOf("ok" to false, "code" to "uri_failed", "detail" to e.toString())
        }
        val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK
        // مسیر ۱: ACTION_INSTALL_PACKAGE (روی اکثر دستگاه‌ها پایدارترین)
        try {
            val intent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                data = uri
                putExtra(Intent.EXTRA_NOT_UNKNOWN_SOURCE, true)
                putExtra(Intent.EXTRA_INSTALLER_PACKAGE_NAME, packageName)
                putExtra(Intent.EXTRA_RETURN_RESULT, false)
                addFlags(flags)
                clipData = ClipData.newRawUri("apk", uri)
            }
            startActivity(intent)
            return mapOf("ok" to true, "code" to "started", "detail" to "install_package")
        } catch (_: ActivityNotFoundException) {
        } catch (_: SecurityException) {
        } catch (_: Exception) {
        }
        // مسیر ۲: ACTION_VIEW با نوع APK
        try {
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(flags)
                clipData = ClipData.newRawUri("apk", uri)
            }
            startActivity(intent)
            return mapOf("ok" to true, "code" to "started", "detail" to "view")
        } catch (e: ActivityNotFoundException) {
            return mapOf("ok" to false, "code" to "no_installer", "detail" to "نصب‌کنندهٔ اندروید پیدا نشد")
        } catch (e: Exception) {
            return mapOf("ok" to false, "code" to "start_failed", "detail" to e.toString())
        }
    }

    private fun hasSmsPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    /** خواندن پیامک‌های ورودی از زمان مشخص (فقط فرستنده/متن/زمان) */
    private fun readInboxSms(since: Long, limit: Int): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val resolver: ContentResolver = contentResolver
        val uri = Telephony.Sms.Inbox.CONTENT_URI
        val projection = arrayOf(Telephony.Sms._ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE)
        val selection = if (since > 0) "${Telephony.Sms.DATE} > ?" else null
        val args = if (since > 0) arrayOf(since.toString()) else null
        resolver.query(uri, projection, selection, args, "${Telephony.Sms.DATE} DESC")?.use { cursor ->
            var count = 0
            while (cursor.moveToNext() && count < limit) {
                out.add(
                    mapOf(
                        "id" to cursor.getString(0),
                        "sender" to (cursor.getString(1) ?: ""),
                        "body" to (cursor.getString(2) ?: ""),
                        "date" to cursor.getLong(3)
                    )
                )
                count++
            }
        }
        return out
    }

    /** اعلان با صداي اختصاصی برنامه (بدون نیاز به سرویس ابری) */
    private fun showBankSmsNotification(title: String, body: String, smsId: String) {
        val channelId = "mykar_bank_sms_v1"
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (nm.getNotificationChannel(channelId) == null) {
                val channel = NotificationChannel(channelId, "پیامک بانکی", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "تراکنش‌هایی که از پیامک بانکی شناسایی می‌شوند"
                    val soundUri = Uri.parse("android.resource://$packageName/raw/mykar_chime")
                    val attrs = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                    setSound(soundUri, attrs)
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }
        }
        val launch = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pending = PendingIntent.getActivity(this, 0, launch, flags)
        val builder = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pending)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
            ) {
                return
            }
            val id = if (smsId.isEmpty()) System.currentTimeMillis().toInt() else smsId.hashCode()
            NotificationManagerCompat.from(this).notify(id, builder.build())
        } catch (e: Exception) {
            // اعلان نباید هیچ‌وقت باعث خطای برنامه شود
        }
    }
}
