package com.mindly.mindly

import android.accessibilityservice.AccessibilityService
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.util.concurrent.ConcurrentHashMap

/**
 * Full-screen "your time is over" message, drawn by the accessibility service
 * as an accessibility overlay.
 *
 * Why not just start an activity: Android blocks background services from
 * opening screens (and some phone makers block it even with "Display over
 * other apps"), so that screen sometimes never appeared. An accessibility
 * overlay is not subject to those rules, so it shows reliably.
 */
class LimitOverlay(private val service: AccessibilityService) {

    enum class Kind { APP_LIMIT, REEL_LIMIT, SCHEDULE }

    data class Info(
        val packageName: String,
        val name: String,
        val usedMinutes: Int,
        val limitMinutes: Int,
        /** Opens Mindly's own "time is over" screen (tasks, emergency access). */
        val openMindly: Intent,
        val kind: Kind = Kind.APP_LIMIT,
        /** Replaces the default title / message when set. */
        val title: String? = null,
        val message: String? = null,
        /** Label of the second button; null hides it. */
        val secondaryLabel: String? = "Do a quick task"
    )

    companion object {
        /**
         * Apps that are over their limit right now (no temporary access).
         * Filled by GuardService; read by the accessibility service so the
         * message can appear the instant a blocked app comes to the front.
         */
        val blocked = ConcurrentHashMap<String, Info>()
    }

    private val wm = service.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var root: View? = null
    var current: Info? = null
        private set

    val isShowing: Boolean get() = root != null

    private fun dp(v: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, service.resources.displayMetrics).toInt()

    fun show(info: Info) {
        if (root != null && current?.packageName == info.packageName && current?.kind == info.kind &&
            current?.message == info.message) return
        hide()
        val view = build(info)
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            lp.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        view.alpha = 0f
        try {
            wm.addView(view, lp)
        } catch (e: Exception) {
            return
        }
        view.animate().alpha(1f).setDuration(200).start()
        root = view
        current = info
        view.requestFocus()
    }

    fun hide() {
        val r = root ?: return
        root = null
        current = null
        try {
            wm.removeView(r)
        } catch (e: Exception) {
            // Already removed.
        }
    }

    private fun goHome() {
        hide()
        service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)
    }

    private fun openMindly(info: Info) {
        hide()
        try {
            service.startActivity(info.openMindly)
        } catch (e: Exception) {
            // Falls back to the notification the guard already posted.
        }
    }

    /** Back key behaves like "Take a break" instead of returning to the app. */
    private inner class Root(context: Context) : FrameLayout(context) {
        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                if (event.action == KeyEvent.ACTION_UP) goHome()
                return true
            }
            return super.dispatchKeyEvent(event)
        }
    }

    @SuppressLint("SetTextI18n")
    private fun build(info: Info): View {
        val frame = Root(service).apply {
            setBackgroundColor(0xF2171132.toInt())
            isFocusable = true
            isFocusableInTouchMode = true
            isClickable = true // swallow touches so the app underneath is not usable
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
            contentDescription = info.title ?: "Your time for ${info.name} is over"
        }

        val column = LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28f), dp(24f), dp(28f), dp(24f))
        }

        column.addView(ImageView(service).apply {
            setImageResource(BubbleMood.EXHAUSTED.drawable)
            layoutParams = LinearLayout.LayoutParams(dp(120f), dp(120f))
        })
        column.addView(text(info.title ?: "Your time is over!", 26f, Color.WHITE, bold = true).apply {
            setPadding(0, dp(16f), 0, dp(8f))
        })
        column.addView(
            text(
                info.message ?: ("You've used today's ${format(info.limitMinutes)} for ${info.name}. " +
                    "Take a break, or do a quick task to earn a little more time."),
                16f, 0xCCFFFFFF.toInt(), bold = false
            ).apply { setPadding(0, 0, 0, dp(28f)) }
        )
        column.addView(button("Take a break", filled = true) { goHome() })
        info.secondaryLabel?.let { label ->
            column.addView(button(label, filled = false) { openMindly(info) })
        }

        frame.addView(
            column,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
        )
        return frame
    }

    private fun text(value: String, sp: Float, color: Int, bold: Boolean) = TextView(service).apply {
        text = value
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
        gravity = Gravity.CENTER
        if (bold) setTypeface(Typeface.DEFAULT_BOLD)
    }

    private fun button(label: String, filled: Boolean, onClick: () -> Unit) =
        text(label, 16f, Color.WHITE, bold = true).apply {
            background = GradientDrawable().apply {
                cornerRadius = dp(28f).toFloat()
                if (filled) setColor(0xFF7866D8.toInt()) else setStroke(dp(1.5f), 0x99FFFFFF.toInt())
            }
            minimumHeight = dp(52f)
            setOnClickListener { onClick() }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(12f) }
        }

    private fun format(minutes: Int): String {
        if (minutes < 60) return "${minutes}m"
        val h = minutes / 60
        val m = minutes % 60
        return if (m == 0) "${h}h" else "${h}h ${m}m"
    }
}
