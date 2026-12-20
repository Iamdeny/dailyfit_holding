package com.iamdeny.dailyfood

import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dailyfood/alerts").setMethodCallHandler { call, result ->
            when (call.method) {
                "newOrderAlert" -> {
                    try {
                        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        RingtoneManager.getRingtone(applicationContext, uri)?.play()

                        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
                        } else {
                            @Suppress("DEPRECATION")
                            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            vibrator.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 300, 150, 400), -1))
                        } else {
                            @Suppress("DEPRECATION")
                            vibrator.vibrate(500)
                        }
                    } catch (_: Exception) {}
                    result.success(null)
                }
                "openDialer" -> {
                    val phone = call.argument<String>("phone") ?: ""
                    if (phone.isNotEmpty()) {
                        val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:+$phone"))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                    }
                    result.success(null)
                }
                "openMaps" -> {
                    val lat = call.argument<Double>("lat") ?: 62.5477
                    val lon = call.argument<Double>("lon") ?: 113.9809
                    val rawAddress = call.argument<String>("address")?.trim() ?: ""
                    val query = if (rawAddress.isNotEmpty() && rawAddress != "Адрес не указан") {
                        Uri.encode(rawAddress)
                    } else {
                        "$lat,$lon"
                    }
                                        val geoUri = if (rawAddress.isNotEmpty() && rawAddress != "Адрес не указан") {
                        Uri.parse("geo:0,0?q=${Uri.encode(rawAddress)}")
                    } else {
                        Uri.parse("geo:$lat,$lon?q=$lat,$lon")
                    }

                    val intent = Intent(Intent.ACTION_VIEW, geoUri)
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    try {
                        startActivity(intent)
                    } catch (_: Exception) {
                        val webUri = Uri.parse("https://yandex.ru")
                        startActivity(Intent(Intent.ACTION_VIEW, webUri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
