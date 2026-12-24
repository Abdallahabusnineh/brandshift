package dev.iconlab.flutter_seasonal_branding

import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val store by lazy { getSharedPreferences("branding", MODE_PRIVATE) }
    private var pending: String? = null
    private var failure: String? = null
    private val entries by lazy {
        @Suppress("DEPRECATION")
        val info = packageManager.getPackageInfo(packageName,
            PackageManager.GET_ACTIVITIES or PackageManager.GET_META_DATA or
                PackageManager.MATCH_DISABLED_COMPONENTS)
        info.activities.orEmpty().mapNotNull { activity ->
            val id = activity.metaData?.getString("brandshift.campaign")
            if (activity.targetActivity == null || id == null || activity.icon == 0) null
            else id to ComponentName(packageName, activity.name)
        }.toMap()
    }

    private fun enabled() = entries.filter { (id, component) ->
        when (packageManager.getComponentEnabledSetting(component)) {
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> id == "default"
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            else -> false
        }
    }.keys

    private fun switchTo(id: String) {
        val target = entries.getValue(id)
        if (enabled() == setOf(id)) return
        val changes = (listOf(target) + (entries.values - target)).map {
            it to if (it == target) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                  else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        }
        val flags = PackageManager.DONT_KILL_APP
        if (Build.VERSION.SDK_INT >= 33) {
            packageManager.setComponentEnabledSettings(changes.map { (component, state) ->
                PackageManager.ComponentEnabledSetting(component, state, flags)
            })
        } else {
            changes.forEach { (component, state) ->
                packageManager.setComponentEnabledSetting(component, state, flags)
            }
        }
        check(enabled() == setOf(id))
    }

    override fun onStop() {
        super.onStop()
        prepareSystemSplash()
        val id = pending ?: return
        pending = null
        failure = runCatching { switchTo(id) }.exceptionOrNull()?.toString()
        // Android removes a task whose launcher alias was disabled, about a second later.
        // Someone who reopens the app in that gap sees it vanish, so close the old task now.
        val launchedBy = intent.component
        if (failure == null && launchedBy in entries.values && launchedBy != entries[id]) {
            finishAndRemoveTask()
        }
    }

    /**
     * Android 12+ draws its splash before this activity exists. The system stores this theme
     * and uses it for the next cold start, so it reflects the campaign as of now.
     */
    private fun prepareSystemSplash() {
        if (Build.VERSION.SDK_INT < 31) return
        val id = runCatching { launchId() }.getOrDefault("default")
        val theme = themeFor(id)
        if (theme != 0) splashScreen.setSplashScreenTheme(theme)
    }

    private fun themeFor(id: String): Int = resources.getIdentifier("LaunchTheme.$id", "style",
        resources.getResourcePackageName(R.style.LaunchTheme))

    private fun launchId(): String {
        val data = JSONObject(store.getString("schedule", null) ?: return "default")
        val now = System.currentTimeMillis()
        @Suppress("DEPRECATION")
        val version = packageManager.getPackageInfo(packageName, 0).versionName
        if (data.getString("version") != version || now >= data.getLong("expires")) return "default"
        val clock = data.optLong("preview", now)
        val steps = data.getJSONArray("transitions")
        for (i in steps.length() - 1 downTo 0) {
            val step = steps.getJSONObject(i)
            if (step.getLong("at") <= clock) return step.getString("id")
        }
        return "default"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val id = runCatching { launchId() }.getOrDefault("default")
        val pkg = resources.getResourcePackageName(R.style.LaunchTheme)
        val theme = themeFor(id)
        val background = resources.getIdentifier("launch_$id", "drawable", pkg)
        if (theme != 0 && background != 0) setTheme(theme)
        super.onCreate(savedInstanceState)
        window.setBackgroundDrawableResource(if (background != 0 && theme != 0) background else R.drawable.launch_default)
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        window.setBackgroundDrawableResource(android.R.color.transparent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "brandshift/icons")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "schedule" -> {
                            val value = call.arguments as String
                            JSONObject(value)
                            store.edit().putString("schedule", value).apply()
                            prepareSystemSplash()
                            result.success(null)
                        }
                        "current" -> result.success(enabled().singleOrNull() ?: "unknown")
                        "pending" -> result.success(pending)
                        "failure" -> { result.success(failure); failure = null }
                        "apply" -> {
                            val id = call.arguments as String
                            require(id in entries)
                            pending = if (enabled() == setOf(id)) null else id
                            result.success(if (pending == null) id else "queued")
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("icon_error", e.message, null)
                }
            }
    }
}
