package org.rescuemesh.device

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

private const val JOB = 7303
private const val FAILURES = "failures"

/** The function in `lib/main.dart`. */
private const val ENTRY_POINT = "workInBackground"

/** When Android ends the work for reasons of its own, it tries again after this. */
private const val AGAIN_AFTER_MS = 60_000L

/** An SOS must not wait for the work that is ending. */
private const val ENDS_WITHIN_MS = 3_000L

/** What comes back from the app: the next plan, or null when none is needed. */
internal typealias Plan = Map<*, *>

/**
 * Android starts this when there is internet, also when the app is closed and after
 * the phone was restarted. WorkManager would do the same with the same JobScheduler.
 */
internal class WorkService : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Worker.start(applicationContext, params.extras.getInt(FAILURES)) { isDone, plan ->
            jobFinished(params, !isDone)
            if (isDone) planWork(applicationContext, plan)
        }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        Worker.stop()
        return true
    }
}

internal fun planWork(context: Context, plan: Plan?) {
    val scheduler = context.getSystemService(JobScheduler::class.java)
    if (plan == null) {
        scheduler.cancel(JOB)
        return
    }
    val after = (plan["afterMilliseconds"] as Number).toLong()
    val isUrgent = plan["isUrgent"] as Boolean
    fun job() = JobInfo.Builder(JOB, ComponentName(context, WorkService::class.java))
        .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
        .setPersisted(true)
        .setBackoffCriteria(AGAIN_AFTER_MS, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
        .setExtras(
            PersistableBundle().apply { putInt(FAILURES, (plan[FAILURES] as Number).toInt()) },
        )
    if (isUrgent && after <= 0 && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        val urgent = job().setExpedited(true).build()
        // Android allows only some of these in a day.
        if (scheduler.schedule(urgent) == JobScheduler.RESULT_SUCCESS) return
    }
    scheduler.schedule(job().setMinimumLatency(after.coerceAtLeast(0)).build())
}

/**
 * Hands the work to the app when it is there, and otherwise starts the app without a
 * screen for it. Everything here happens on the main thread.
 */
internal object Worker {
    private val main = Handler(Looper.getMainLooper())

    /** The app with its screen, also while nobody looks at it. */
    private var app: RescueDevicePlugin? = null

    /** The app without a screen, as soon as it can take work. */
    private var helper: RescueDevicePlugin? = null
    private var engine: FlutterEngine? = null

    private var failures = 0
    private var onEnd: ((isDone: Boolean, plan: Plan?) -> Unit)? = null
    private val waiting = mutableListOf<() -> Unit>()
    private val goOn = Runnable { release() }

    val isWorking get() = onEnd != null

    fun start(context: Context, failures: Int, onEnd: (isDone: Boolean, plan: Plan?) -> Unit) {
        this.failures = failures
        this.onEnd = onEnd
        val app = app
        if (app != null) {
            app.work(failures, ::end)
        } else if (engine == null) {
            val loader = FlutterInjector.instance().flutterLoader()
            engine = FlutterEngine(context).apply {
                dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRY_POINT),
                )
            }
        }
    }

    fun take(plugin: RescueDevicePlugin, hasScreen: Boolean) {
        if (hasScreen) {
            app = plugin
            return
        }
        helper = plugin
        // Somebody may have ended it before it was ready.
        if (onEnd == null) end(isDone = false, plan = null) else plugin.work(failures, ::end)
    }

    /** Android wants the job to end. It starts it again by itself. */
    fun stop() {
        onEnd = null
        endWithoutScreen {}
    }

    /**
     * Calls [then] when nothing without a screen has the storage open any more. If that
     * takes long, both have it open for a moment. Cutting off the work could leave half a
     * change, which nobody could go on with.
     */
    fun endWithoutScreen(then: () -> Unit) {
        if (engine == null) {
            then()
            return
        }
        waiting += then
        val helper = helper
        if (helper == null) {
            // It did not open the storage yet.
            end(isDone = false, plan = null)
        } else if (waiting.size == 1) {
            helper.stopWork()
            main.postDelayed(goOn, ENDS_WITHIN_MS)
        }
    }

    fun left(plugin: RescueDevicePlugin) {
        if (plugin !== app) return
        app = null
        // The person closed the app in the middle of the work.
        if (engine == null) end(isDone = false, plan = null)
    }

    /** A little later, because the app without a screen may be calling this. */
    private fun end(isDone: Boolean, plan: Plan?) {
        val ended = engine
        main.post {
            if (engine !== ended) return@post
            ended?.destroy()
            engine = null
            helper = null
            onEnd.also { onEnd = null }?.invoke(isDone, plan)
            release()
        }
    }

    private fun release() {
        main.removeCallbacks(goOn)
        waiting.toList().also { waiting.clear() }.forEach { it() }
    }
}
