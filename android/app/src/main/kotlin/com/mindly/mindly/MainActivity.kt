package com.mindly.mindly

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    private var guard: GuardChannel? = null
    private var steps: StepCounter? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Phase 2: installed apps and usage.
        MindlyNative(applicationContext).register(flutterEngine)
        // Phase 3: limit guard, permissions and the "time is over" screen.
        val channel = GuardChannel(this)
        channel.register(flutterEngine)
        channel.handleIntent(intent)
        guard = channel
        // Phase 4: step counting for unlock tasks.
        steps = StepCounter(this).also { it.register(flutterEngine) }
        // Scroll counter and floating brain.
        ScrollChannel(this).register(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        guard?.handleIntent(intent)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        guard?.onPermissionResult(requestCode, grantResults)
        steps?.onPermissionResult(requestCode, grantResults)
    }
}
