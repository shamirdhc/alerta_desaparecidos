package com.shamirdhc.alerta_desaparecidos

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.PowerManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val DEVICE_CAPABILITY_CHANNEL =
            "com.shamirdhc.alerta_desaparecidos/device_capability"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEVICE_CAPABILITY_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDeviceMetrics" -> {
                    try {
                        result.success(collectDeviceMetrics())
                    } catch (e: Exception) {
                        result.error("DEVICE_METRICS_ERROR", e.message, null)
                    }
                }
                "getDistributionChannel" -> {
                    try {
                        val isPlayStore = try {
                            resources.getBoolean(R.bool.is_play_store_distribution)
                        } catch (_: Exception) {
                            false
                        }
                        val storeChannel = try {
                            resources.getString(R.string.store_channel)
                        } catch (_: Exception) {
                            if (isPlayStore) "play_store" else "direct_ota"
                        }
                        result.success(
                            mapOf(
                                "isPlayStoreDistribution" to isPlayStore,
                                "storeChannel" to storeChannel
                            )
                        )
                    } catch (e: Exception) {
                        result.error("DISTRIBUTION_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun collectDeviceMetrics(): Map<String, Any> {
        val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memoryInfo = ActivityManager.MemoryInfo()
        activityManager?.getMemoryInfo(memoryInfo)

        val totalRamMb = if (memoryInfo.totalMem > 0L) {
            (memoryInfo.totalMem / (1024L * 1024L)).toInt()
        } else {
            0
        }
        val availRamMb = if (memoryInfo.availMem > 0L) {
            (memoryInfo.availMem / (1024L * 1024L)).toInt()
        } else {
            0
        }
        val isLowRamDevice = activityManager?.isLowRamDevice ?: false
        val isLowMemoryNow = memoryInfo.lowMemory

        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val isPowerSaveMode = powerManager?.isPowerSaveMode ?: false
        val thermalStatus = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                powerManager?.currentThermalStatus ?: 0
            } catch (_: Exception) {
                0
            }
        } else {
            0
        }

        val mediaPerformanceClass = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.VERSION.MEDIA_PERFORMANCE_CLASS
        } else {
            0
        }

        val refreshRateHz = resolveDisplayRefreshRateHz()
        val cpuCores = Runtime.getRuntime().availableProcessors().coerceAtLeast(1)
        val primaryAbi = Build.SUPPORTED_ABIS.firstOrNull() ?: ""

        return mapOf(
            "totalRamMb" to totalRamMb,
            "availRamMb" to availRamMb,
            "isLowRamDevice" to isLowRamDevice,
            "isLowMemoryNow" to isLowMemoryNow,
            "cpuCores" to cpuCores,
            "sdkInt" to Build.VERSION.SDK_INT,
            "mediaPerformanceClass" to mediaPerformanceClass,
            "isPowerSaveMode" to isPowerSaveMode,
            "thermalStatus" to thermalStatus,
            "refreshRateHz" to refreshRateHz,
            "primaryAbi" to primaryAbi,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}".trim()
        )
    }

    @Suppress("DEPRECATION")
    private fun resolveDisplayRefreshRateHz(): Double {
        return try {
            val rate = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display?.refreshRate
            } else {
                val wm = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                wm?.defaultDisplay?.refreshRate
            }
            (rate ?: 60.0f).toDouble()
        } catch (_: Exception) {
            60.0
        }
    }
}
