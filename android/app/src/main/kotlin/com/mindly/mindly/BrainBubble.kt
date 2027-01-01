package com.mindly.mindly

import android.accessibilityservice.AccessibilityService
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.LinearInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.TextView
import kotlin.math.abs
import kotlin.math.sin

/** The four brain moods, matching Flutter's BrainMood. */
enum class BubbleMood(val drawable: Int, val label: String) {
    FRESH(R.drawable.brain_fresh, "fresh"),
    NORMAL(R.drawable.brain_normal, "normal"),
    TIRED(R.drawable.brain_tired, "tired"),
    EXHAUSTED(R.drawable.brain_exhausted, "exhausted")
}

/**
 * The floating Mindly brain shown at the top of the screen while one of the
 * user's chosen apps is open. Drawn by the accessibility service as an
 * accessibility overlay, so no extra permission is needed.
 *
 * - shows today's scroll count and the brain's mood,
 * - bobs gently (unless the user turned animations off),
 * - can be dragged anywhere; the position is remembered,
 * - tap opens Mindly.
 */
class BrainBubble(private val service: AccessibilityService) {

    private val wm = service.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val prefs = service.getSharedPreferences("mindly_bubble", Context.MODE_PRIVATE)

    private var root: FrameLayout? = null
    private var brain: ImageView? = null
    private var badge: TextView? = null
    private var params: WindowManager.LayoutParams? = null
    private var bob: ValueAnimator? = null
    private var mood: BubbleMood? = null

    val isShowing: Boolean get() = root != null

    private val main = Handler(Looper.getMainLooper())
    private var tip: TextView? = null
    private val tipTimeout = Runnable { dismissTip() }

    /**
     * Shows a short message from the brain next to it for a few seconds.
     * It never takes touches, so the app underneath stays usable.
     */
    fun nudge(message: String) {
        val p = params ?: return
        if (root == null) return
        dismissTip()
        val dm = service.resources.displayMetrics
        val view = TextView(service).apply {
            text = message
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setTypeface(Typeface.DEFAULT_BOLD)
            gravity = Gravity.CENTER
            maxWidth = (dm.widthPixels - dp(48f)).coerceAtMost(dp(300f))
            setPadding(dp(16f), dp(10f), dp(16f), dp(10f))
            background = GradientDrawable().apply {
                cornerRadius = dp(18f).toFloat()
                setColor(0xF2312A66.toInt())
                setStroke(dp(1.5f), 0xFF7866D8.toInt())
            }
            alpha = 0f
        }
        // Below the brain, or above it when the brain is in the lower half.
        val below = p.y < dm.heightPixels / 2
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = if (below) p.y + dp(86f) else (p.y - dp(64f)).coerceAtLeast(0)
        }
        try {
            wm.addView(view, lp)
        } catch (e: Exception) {
            return
        }
        view.animate().alpha(1f).setDuration(200).start()
        tip = view
        main.postDelayed(tipTimeout, 4500)
    }

    private fun dismissTip() {
        main.removeCallbacks(tipTimeout)
        val t = tip ?: return
        tip = null
        try {
            wm.removeView(t)
        } catch (e: Exception) {
            // Already removed.
        }
    }

    private fun dp(v: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, service.resources.displayMetrics).toInt()

    fun show(count: Int, newMood: BubbleMood) {
        if (root == null) create()
        update(count, newMood, animate = false)
    }

    fun hide() {
        dismissTip()
        val r = root ?: return
        bob?.cancel()
        bob = null
        r.animate().alpha(0f).scaleX(0.6f).scaleY(0.6f).setDuration(150).withEndAction {
            try {
                wm.removeView(r)
            } catch (e: Exception) {
                // Already removed.
            }
        }.start()
        root = null
        brain = null
        badge = null
        mood = null
    }

    fun update(count: Int, newMood: BubbleMood, animate: Boolean = true) {
        val b = brain ?: return
        val t = badge ?: return
        t.text = if (count > 999) "999+" else count.toString()
        root?.contentDescription = "Mindly brain, ${newMood.label}, $count scrolls today"

        if (newMood != mood) {
            val first = mood == null
            mood = newMood
            if (first || !animate) {
                b.setImageResource(newMood.drawable)
            } else {
                // Smooth mood change: fade out, swap, fade back in.
                b.animate().alpha(0f).setDuration(180).withEndAction {
                    b.setImageResource(newMood.drawable)
                    b.animate().alpha(1f).setDuration(220).start()
                }.start()
            }
        }
        if (animate) {
            // Small "pop" on every counted scroll.
            t.scaleX = 1.25f
            t.scaleY = 1.25f
            t.animate().scaleX(1f).scaleY(1f).setDuration(260)
                .setInterpolator(OvershootInterpolator()).start()
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun create() {
        val size = dp(64f)
        val frame = FrameLayout(service)

        val image = ImageView(service).apply {
            layoutParams = FrameLayout.LayoutParams(size, size, Gravity.TOP or Gravity.CENTER_HORIZONTAL)
            scaleType = ImageView.ScaleType.FIT_CENTER
        }
        val label = TextView(service).apply {
            setTextColor(Color.WHITE)
            setTypeface(Typeface.DEFAULT_BOLD)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            gravity = Gravity.CENTER
            minWidth = dp(26f)
            setPadding(dp(6f), dp(1f), dp(6f), dp(1f))
            background = GradientDrawable().apply {
                cornerRadius = dp(10f).toFloat()
                colors = intArrayOf(0xFF7866D8.toInt(), 0xFF5141A8.toInt())
                orientation = GradientDrawable.Orientation.LEFT_RIGHT
                setStroke(dp(1.5f), Color.WHITE)
            }
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            )
        }
        frame.addView(image)
        frame.addView(label)
        frame.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES

        val screenW = service.resources.displayMetrics.widthPixels
        val lp = WindowManager.LayoutParams(
            dp(76f),
            dp(80f),
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            // Clamp so a position saved before a rotation or screen-size change
            // can never leave the brain off-screen.
            val dm = service.resources.displayMetrics
            x = prefs.getInt("x", screenW - dp(76f) - dp(12f)).coerceIn(0, (dm.widthPixels - dp(76f)).coerceAtLeast(0))
            y = prefs.getInt("y", dp(56f)).coerceIn(0, (dm.heightPixels - dp(80f)).coerceAtLeast(0))
        }

        frame.setOnTouchListener(DragListener(lp, frame))
        frame.alpha = 0f
        frame.scaleX = 0.6f
        frame.scaleY = 0.6f
        try {
            wm.addView(frame, lp)
        } catch (e: Exception) {
            return
        }
        frame.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(220)
            .setInterpolator(OvershootInterpolator()).start()

        root = frame
        brain = image
        badge = label
        params = lp
        startBob(image)
    }

    /** Gentle idle float, like the mascot inside the app. */
    private fun startBob(image: ImageView) {
        if (!ValueAnimator.areAnimatorsEnabled()) return
        val amp = dp(3f).toFloat()
        bob = ValueAnimator.ofFloat(0f, (2 * Math.PI).toFloat()).apply {
            duration = 2600
            repeatCount = ValueAnimator.INFINITE
            interpolator = LinearInterpolator()
            addUpdateListener { image.translationY = sin(it.animatedValue as Float) * amp }
            start()
        }
    }

    private fun openMindly() {
        val intent = service.packageManager.getLaunchIntentForPackage(service.packageName) ?: return
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        try {
            service.startActivity(intent)
        } catch (e: Exception) {
            // Ignore; the bubble stays.
        }
    }

    /** Drag to move; a short tap opens Mindly. */
    private inner class DragListener(
        private val lp: WindowManager.LayoutParams,
        private val view: View
    ) : View.OnTouchListener {
        private var startX = 0
        private var startY = 0
        private var touchX = 0f
        private var touchY = 0f
        private var moved = false

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouch(v: View, e: MotionEvent): Boolean {
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = lp.x
                    startY = lp.y
                    touchX = e.rawX
                    touchY = e.rawY
                    moved = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - touchX
                    val dy = e.rawY - touchY
                    if (abs(dx) > dp(6f) || abs(dy) > dp(6f)) moved = true
                    if (moved) {
                        val dm = service.resources.displayMetrics
                        lp.x = (startX + dx.toInt()).coerceIn(0, (dm.widthPixels - dp(76f)).coerceAtLeast(0))
                        lp.y = (startY + dy.toInt()).coerceIn(0, (dm.heightPixels - dp(80f)).coerceAtLeast(0))
                        try {
                            wm.updateViewLayout(view, lp)
                        } catch (ex: Exception) {
                            // View was removed meanwhile.
                        }
                    }
                }
                MotionEvent.ACTION_UP -> {
                    if (moved) {
                        prefs.edit().putInt("x", lp.x).putInt("y", lp.y).apply()
                    } else {
                        openMindly()
                    }
                }
            }
            return true
        }
    }
}
