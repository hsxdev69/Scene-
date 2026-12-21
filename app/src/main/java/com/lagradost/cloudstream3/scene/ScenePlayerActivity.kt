package com.lagradost.cloudstream3.scene

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.TextUtils
import android.util.Rational
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.SeekBar
import android.widget.TextView
import android.widget.Toast
import androidx.activity.addCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.core.widget.NestedScrollView
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.AnimeLoadResponse
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.Episode
import com.lagradost.cloudstream3.LoadResponse
import com.lagradost.cloudstream3.R
import com.lagradost.cloudstream3.SearchResponse
import com.lagradost.cloudstream3.TvSeriesLoadResponse
import com.lagradost.cloudstream3.ui.player.CSPlayerEvent
import com.lagradost.cloudstream3.ui.player.ExtractorUri
import com.lagradost.cloudstream3.ui.player.GeneratorPlayer
import com.lagradost.cloudstream3.ui.player.NoVideoGenerator
import com.lagradost.cloudstream3.ui.player.PlayerEventSource
import com.lagradost.cloudstream3.ui.player.PlayerResize
import com.lagradost.cloudstream3.ui.player.SubtitleData
import com.lagradost.cloudstream3.ui.player.SubtitleOrigin
import com.lagradost.cloudstream3.utils.ExtractorLink
import com.lagradost.cloudstream3.utils.ExtractorLinkType
import com.lagradost.cloudstream3.utils.ImageModuleCoil.loadImage
import com.lagradost.cloudstream3.utils.Qualities
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.roundToInt

data class CachedSourceBundle(
    val mediaId: String,
    val episodeId: String?,
    val links: List<ExtractorLink>,
    val subtitles: List<SubtitleData>,
    val detail: LoadResponse? = null,
)

object SceneSourceCache {
    val bundles = ConcurrentHashMap<String, CachedSourceBundle>()
}

class SceneLinkListGenerator(
    private val links: List<ExtractorLink>,
    private val subtitles: List<SubtitleData>,
    id: Int?,
) : NoVideoGenerator(id) {
    override suspend fun generateLinks(
        clearCache: Boolean,
        sourceTypes: Set<ExtractorLinkType>,
        callback: (Pair<ExtractorLink?, ExtractorUri?>) -> Unit,
        subtitleCallback: (SubtitleData) -> Unit,
        offset: Int,
        isCasting: Boolean,
    ): Boolean {
        for (link in links) {
            callback(link to null)
        }
        for (sub in subtitles) {
            subtitleCallback(sub)
        }
        return links.isNotEmpty()
    }
}

/**
 * SCENE Cream/Red Portrait-First Player hosting CloudStream's Media3 [GeneratorPlayer].
 * Keeps the Media3/ExoPlayer engine untouched while providing SCENE's Portrait & Landscape HUD,
 * orientation-aware Cream/Dark bottom sheets (no stock CloudStream dialogs), More Like This
 * 2:3 poster cards, Lock (1s hold), Resize, and PiP.
 */
class ScenePlayerActivity : AppCompatActivity() {

    companion object {
        const val EXTRA_CACHE_KEY = "scene_cache_key"
        const val EXTRA_SELECTED_INDEX = "scene_selected_index"
        const val EXTRA_MEDIA_ID = "scene_media_id"
        const val EXTRA_EPISODE_ID = "scene_episode_id"
        const val EXTRA_POSITION_MS = "scene_position_ms"
        const val EXTRA_DURATION_MS = "scene_duration_ms"
        const val EXTRA_COMPLETED = "scene_completed"
        const val EXTRA_RESUME_POSITION_MS = "scene_resume_position_ms"

        private const val PREFS_PLAYER = "scene_player_prefs"
        private const val KEY_RESIZE_PREFIX = "resize_"

        private const val COLOR_PAPER = 0xFFF4EDE1.toInt()
        private const val COLOR_PAPER_RAISED = 0xFFFBF7EE.toInt()
        private const val COLOR_INK = 0xFF17130E.toInt()
        private const val COLOR_INK_RAISED = 0xFF231D16.toInt()
        private const val COLOR_INK_MUTED = 0xFF6E6455.toInt()
        private const val COLOR_HAIRLINE = 0xFFE3D8C4.toInt()
        private const val COLOR_DARK_HAIRLINE = 0xFF3A3127.toInt()
        private const val COLOR_RED = 0xFFC1272D.toInt()
        private const val COLOR_CREAM = 0xFFF5F0E6.toInt()
        private const val COLOR_FROST = 0x8A17130E.toInt()
    }

    private var playerFragment: GeneratorPlayer? = null
    private var mediaId: String = ""
    private var episodeId: String? = null
    private var cacheKey: String = ""
    private var selectedIndex: Int = 0
    private var resumePositionMs: Long = 0L
    private var resumeApplied: Boolean = false

    private var bundle: CachedSourceBundle? = null
    private var episodesList: List<Episode> = emptyList()
    private val activityScope = CoroutineScope(Dispatchers.Main + SupervisorJob())

    private lateinit var videoWrapper: FrameLayout
    private lateinit var videoContainer: FrameLayout
    private lateinit var overlayLayer: FrameLayout
    private lateinit var portraitPanel: NestedScrollView
    private lateinit var portraitContent: LinearLayout

    // Overlay views
    private lateinit var controlsContainer: FrameLayout
    private lateinit var thinProgressBar: ProgressBar
    private lateinit var bufferingSpinner: ProgressBar
    private lateinit var lockBlocker: FrameLayout
    private lateinit var unlockPill: TextView
    private lateinit var leftLockBtn: ImageButton
    private lateinit var playPauseBtn: ImageButton
    private lateinit var seekBar: SeekBar
    private lateinit var timeText: TextView
    private lateinit var landscapeHeader: LinearLayout
    private lateinit var landscapeTitle: TextView
    private lateinit var landscapeSubtitle: TextView
    private lateinit var landscapeSourcesBtn: ImageButton
    private lateinit var portraitPrevBtn: ImageButton
    private lateinit var portraitNextBtn: ImageButton
    private lateinit var landscapeRewindWrap: LinearLayout
    private lateinit var landscapeForwardWrap: LinearLayout
    private lateinit var landscapeControlsGroup: LinearLayout
    private lateinit var pipBtn: ImageButton
    private lateinit var fullscreenBtn: ImageButton

    // Portrait panel chips
    private var portraitSubtitlesChip: TextView? = null
    private var portraitQualityChip: TextView? = null
    private var portraitSpeedChip: TextView? = null

    private var controlsVisible = true
    private var isLocked = false
    private var isInPip = false
    private var currentSpeed = 1.0f
    private var currentResize = PlayerResize.Fit
    private var currentSubtitleLabel = "Off"
    private var isSeeking = false
    private var lastPositionTickMs = -1L

    private val uiHandler = Handler(Looper.getMainLooper())
    private val autoHideRunnable = Runnable { setControlsVisible(false) }
    private val unlockHoldRunnable = Runnable {
        setLocked(false)
        Toast.makeText(this, "Screen unlocked", Toast.LENGTH_SHORT).show()
    }
    private val progressTickRunnable = object : Runnable {
        override fun run() {
            updatePlaybackTick()
            uiHandler.postDelayed(this, 450L)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        CommonActivity.loadThemes(this)
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_scene_player)

        videoWrapper = findViewById(R.id.scene_player_video_wrapper)
        videoContainer = findViewById(R.id.scene_player_video_container)
        overlayLayer = findViewById(R.id.scene_player_overlay_layer)
        portraitPanel = findViewById(R.id.scene_portrait_panel)
        portraitContent = findViewById(R.id.scene_portrait_content)

        mediaId = intent.getStringExtra(EXTRA_MEDIA_ID).orEmpty()
        episodeId = intent.getStringExtra(EXTRA_EPISODE_ID)
        cacheKey = intent.getStringExtra(EXTRA_CACHE_KEY).orEmpty()
        selectedIndex = intent.getIntExtra(EXTRA_SELECTED_INDEX, 0)
        resumePositionMs = intent.getLongExtra(EXTRA_RESUME_POSITION_MS, 0L)

        bundle = SceneSourceCache.bundles[cacheKey]
        val currentBundle = bundle
        if (currentBundle == null || currentBundle.links.isEmpty()) {
            setResult(Activity.RESULT_CANCELED)
            finish()
            return
        }

        episodesList = extractEpisodes(currentBundle.detail)
        currentResize = loadSavedResize()

        // Start in Portrait first; release to UNSPECIFIED after 450ms so system auto-rotate works if ON.
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        uiHandler.postDelayed({
            if (!isFinishing && !isDestroyed) {
                requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            }
        }, 450L)

        attachPlayerFragment(currentBundle, selectedIndex)
        buildOverlayHud()
        buildPortraitInfoPanel()
        applyOrientationLayout(resources.configuration.orientation)

        onBackPressedDispatcher.addCallback(this) {
            when {
                isLocked -> {
                    Toast.makeText(
                        this@ScenePlayerActivity,
                        "Screen locked — press & hold lock to unlock",
                        Toast.LENGTH_SHORT,
                    ).show()
                }
                resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE -> {
                    exitToPortrait()
                }
                else -> {
                    finishWithPlaybackResult()
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        uiHandler.post(progressTickRunnable)
    }

    override fun onStop() {
        super.onStop()
        uiHandler.removeCallbacks(progressTickRunnable)
        uiHandler.removeCallbacks(autoHideRunnable)
    }

    override fun onDestroy() {
        uiHandler.removeCallbacksAndMessages(null)
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (!isInPip) {
            applyOrientationLayout(newConfig.orientation)
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        isInPip = isInPictureInPictureMode
        if (isInPictureInPictureMode) {
            controlsContainer.visibility = View.GONE
            thinProgressBar.visibility = View.GONE
            portraitPanel.visibility = View.GONE
            videoWrapper.layoutParams = (videoWrapper.layoutParams as LinearLayout.LayoutParams).apply {
                width = ViewGroup.LayoutParams.MATCH_PARENT
                height = ViewGroup.LayoutParams.MATCH_PARENT
            }
        } else {
            applyOrientationLayout(newConfig.orientation)
        }
    }

    fun onVideoTapped() {
        if (isLocked) {
            Toast.makeText(this, "Press & hold lock to unlock", Toast.LENGTH_SHORT).show()
            return
        }
        setControlsVisible(!controlsVisible)
    }

    private fun attachPlayerFragment(sourceBundle: CachedSourceBundle, index: Int) {
        val orderedLinks = buildList {
            val safeIndex = index.coerceIn(0, sourceBundle.links.lastIndex)
            add(sourceBundle.links[safeIndex])
            sourceBundle.links.forEachIndexed { idx, link ->
                if (idx != safeIndex) add(link)
            }
        }

        val fragment = GeneratorPlayer().apply {
            arguments = GeneratorPlayer.newInstance(
                SceneLinkListGenerator(
                    links = orderedLinks,
                    subtitles = sourceBundle.subtitles,
                    id = mediaId.hashCode(),
                ),
                0,
            )
        }
        playerFragment = fragment

        supportFragmentManager.beginTransaction()
            .replace(videoContainer.id, fragment)
            .commit()

        uiHandler.postDelayed({
            playerFragment?.sceneResize(currentResize, showToast = false)
        }, 350L)
    }

    private fun applyOrientationLayout(orientation: Int) {
        val isLandscape = orientation == Configuration.ORIENTATION_LANDSCAPE
        val insetsController = WindowCompat.getInsetsController(window, window.decorView)

        if (isLandscape) {
            portraitPanel.visibility = View.GONE
            videoWrapper.layoutParams = (videoWrapper.layoutParams as LinearLayout.LayoutParams).apply {
                width = ViewGroup.LayoutParams.MATCH_PARENT
                height = ViewGroup.LayoutParams.MATCH_PARENT
            }
            insetsController.systemBarsBehavior =
                WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            insetsController.hide(WindowInsetsCompat.Type.systemBars())

            landscapeHeader.visibility = View.VISIBLE
            landscapeSourcesBtn.visibility = View.VISIBLE
            landscapeRewindWrap.visibility = View.VISIBLE
            landscapeForwardWrap.visibility = View.VISIBLE
            landscapeControlsGroup.visibility = View.VISIBLE
            leftLockBtn.visibility = View.VISIBLE
            pipBtn.visibility = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) View.VISIBLE else View.GONE
            portraitPrevBtn.visibility = View.GONE
            portraitNextBtn.visibility = View.GONE
            fullscreenBtn.setImageResource(android.R.drawable.ic_menu_close_clear_cancel)
            setPlayCircleSize(72)
        } else {
            val screenWidth = resources.displayMetrics.widthPixels
            val height16x9 = (screenWidth * 9f / 16f).roundToInt()
            videoWrapper.layoutParams = (videoWrapper.layoutParams as LinearLayout.LayoutParams).apply {
                width = ViewGroup.LayoutParams.MATCH_PARENT
                height = height16x9
            }
            portraitPanel.visibility = View.VISIBLE
            window.statusBarColor = COLOR_PAPER
            insetsController.isAppearanceLightStatusBars = true
            insetsController.show(WindowInsetsCompat.Type.systemBars())

            landscapeHeader.visibility = View.GONE
            landscapeSourcesBtn.visibility = View.GONE
            landscapeRewindWrap.visibility = View.GONE
            landscapeForwardWrap.visibility = View.GONE
            landscapeControlsGroup.visibility = View.GONE
            leftLockBtn.visibility = View.GONE
            val hasSeriesEps = episodesList.size > 1
            portraitPrevBtn.visibility = if (hasSeriesEps) View.VISIBLE else View.GONE
            portraitNextBtn.visibility = if (hasSeriesEps) View.VISIBLE else View.GONE
            fullscreenBtn.setImageResource(android.R.drawable.ic_menu_crop)
            setPlayCircleSize(56)
        }
        videoWrapper.requestLayout()
        scheduleAutoHide()
    }

    private fun toggleFullscreen() {
        val isLandscape = resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        if (isLandscape) {
            exitToPortrait()
        } else {
            requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        }
    }

    private fun exitToPortrait() {
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        uiHandler.postDelayed({
            if (!isFinishing && !isDestroyed) {
                requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            }
        }, 1200L)
    }

    private fun enterPipIfSupported() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            runCatching {
                val params = PictureInPictureParams.Builder()
                    .setAspectRatio(Rational(16, 9))
                    .build()
                enterPictureInPictureMode(params)
            }
        }
    }

    private fun setControlsVisible(visible: Boolean) {
        controlsVisible = visible
        controlsContainer.visibility = if (visible && !isLocked) View.VISIBLE else View.GONE
        thinProgressBar.visibility = if (!visible && !isLocked) View.VISIBLE else View.GONE
        if (visible && !isLocked) {
            scheduleAutoHide()
        } else {
            uiHandler.removeCallbacks(autoHideRunnable)
        }
    }

    private fun scheduleAutoHide() {
        uiHandler.removeCallbacks(autoHideRunnable)
        if (playerFragment?.player?.getIsPlaying() == true && !isLocked) {
            uiHandler.postDelayed(autoHideRunnable, 3000L)
        }
    }

    private fun setLocked(locked: Boolean) {
        isLocked = locked
        playerFragment?.sceneSetLocked(locked)
        lockBlocker.visibility = if (locked) View.VISIBLE else View.GONE
        setControlsVisible(!locked)
        if (locked) {
            Toast.makeText(this, "Screen locked", Toast.LENGTH_SHORT).show()
        }
    }

    private fun buildOverlayHud() {
        overlayLayer.removeAllViews()

        // Thin 3dp red progress bar visible even when controls hide
        thinProgressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 1000
            progressTintList = ColorStateList.valueOf(COLOR_RED)
            progressBackgroundTintList = ColorStateList.valueOf(0x44FFFFFF)
            visibility = View.GONE
        }
        overlayLayer.addView(
            thinProgressBar,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(3),
                Gravity.BOTTOM,
            ),
        )

        // Custom Cream/Red buffering spinner
        bufferingSpinner = ProgressBar(this).apply {
            indeterminateTintList = ColorStateList.valueOf(COLOR_RED)
            visibility = View.GONE
        }
        overlayLayer.addView(
            bufferingSpinner,
            FrameLayout.LayoutParams(dp(44), dp(44), Gravity.CENTER),
        )

        controlsContainer = FrameLayout(this)
        overlayLayer.addView(
            controlsContainer,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            ),
        )

        // Top gradient scrim (max 55% black)
        val topScrim = View(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(0x8C000000.toInt(), Color.TRANSPARENT),
            )
        }
        controlsContainer.addView(
            topScrim,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(96), Gravity.TOP),
        )

        // Bottom gradient scrim (max 55% black)
        val bottomScrim = View(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.BOTTOM_TOP,
                intArrayOf(0x8C000000.toInt(), Color.TRANSPARENT),
            )
        }
        controlsContainer.addView(
            bottomScrim,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(96), Gravity.BOTTOM),
        )

        // Top bar
        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(8))
        }
        val backBtn = makeFrostedCircleButton(androidx.appcompat.R.drawable.abc_ic_ab_back_material) {
            onBackPressedDispatcher.onBackPressed()
        }
        topBar.addView(backBtn)

        landscapeHeader = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), 0, dp(12), 0)
            visibility = View.GONE
        }
        landscapeTitle = TextView(this).apply {
            text = bundle?.detail?.name ?: "Now Playing"
            setTextColor(COLOR_CREAM)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.SERIF
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        val subLabel = currentEpisodeLabel() ?: bundle?.detail?.year?.takeIf { it > 1900 }?.toString() ?: ""
        landscapeSubtitle = TextView(this).apply {
            text = subLabel
            setTextColor(0xCCFAF5EB.toInt())
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            visibility = if (subLabel.isNotEmpty()) View.VISIBLE else View.GONE
        }
        val redUnderline = View(this).apply { setBackgroundColor(COLOR_RED) }
        landscapeHeader.addView(landscapeTitle)
        landscapeHeader.addView(landscapeSubtitle)
        landscapeHeader.addView(
            redUnderline,
            LinearLayout.LayoutParams(dp(28), dp(2)).apply { topMargin = dp(4) },
        )
        topBar.addView(
            landscapeHeader,
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )

        val spacer = View(this)
        topBar.addView(spacer, LinearLayout.LayoutParams(0, 1, 0.01f))

        landscapeSourcesBtn = makeFrostedCircleButton(android.R.drawable.ic_menu_sort_by_size) {
            showSourcesSheet()
        }.apply { visibility = View.GONE }
        val ccBtn = makeFrostedTextButton("CC") { showSubtitlesSheet() }
        val settingsBtn = makeFrostedCircleButton(android.R.drawable.ic_menu_preferences) {
            showPlaybackSettingsSheet()
        }
        topBar.addView(landscapeSourcesBtn)
        topBar.addView(
            ccBtn,
            LinearLayout.LayoutParams(dp(38), dp(38)).apply { marginStart = dp(8) },
        )
        topBar.addView(
            settingsBtn,
            LinearLayout.LayoutParams(dp(38), dp(38)).apply { marginStart = dp(8) },
        )
        controlsContainer.addView(
            topBar,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.TOP),
        )

        // Left-center Lock button (landscape)
        leftLockBtn = makeFrostedCircleButton(android.R.drawable.ic_lock_lock) {
            setLocked(true)
        }.apply { visibility = View.GONE }
        controlsContainer.addView(
            leftLockBtn,
            FrameLayout.LayoutParams(dp(40), dp(40), Gravity.CENTER_VERTICAL or Gravity.START).apply {
                marginStart = dp(16)
            },
        )

        // Center controls: Portrait (Prev, Play, Next) / Landscape (-10s, Play, +10s)
        val centerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }

        portraitPrevBtn = makeFrostedCircleButton(android.R.drawable.ic_media_previous) {
            switchToAdjacentEpisode(-1)
        }
        landscapeRewindWrap = makeSeekJumpButton("-10s", "REWIND") {
            playerFragment?.player?.seekTime(-10_000L)
            scheduleAutoHide()
        }

        playPauseBtn = ImageButton(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(COLOR_CREAM)
                setStroke(dp(2), COLOR_RED)
            }
            setColorFilter(COLOR_RED)
            setImageResource(android.R.drawable.ic_media_pause)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            setOnClickListener {
                val p = playerFragment?.player ?: return@setOnClickListener
                if (p.getIsPlaying()) {
                    p.handleEvent(CSPlayerEvent.Pause, PlayerEventSource.UI)
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    p.handleEvent(CSPlayerEvent.Play, PlayerEventSource.UI)
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                updatePlayPauseIcon()
                scheduleAutoHide()
            }
        }

        portraitNextBtn = makeFrostedCircleButton(android.R.drawable.ic_media_next) {
            switchToAdjacentEpisode(1)
        }
        landscapeForwardWrap = makeSeekJumpButton("+10s", "FORWARD") {
            playerFragment?.player?.seekTime(10_000L)
            scheduleAutoHide()
        }

        centerRow.addView(portraitPrevBtn)
        centerRow.addView(landscapeRewindWrap)
        centerRow.addView(
            playPauseBtn,
            LinearLayout.LayoutParams(dp(56), dp(56)).apply {
                marginStart = dp(20)
                marginEnd = dp(20)
            },
        )
        centerRow.addView(portraitNextBtn)
        centerRow.addView(landscapeForwardWrap)

        controlsContainer.addView(
            centerRow,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER),
        )

        // Bottom bar: SeekBar + time + Resize + PiP + Fullscreen
        val bottomCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(6), dp(12), dp(8))
        }
        seekBar = SeekBar(this).apply {
            max = 1000
            progressTintList = ColorStateList.valueOf(COLOR_RED)
            progressBackgroundTintList = ColorStateList.valueOf(0x55FFFFFF)
            thumbTintList = ColorStateList.valueOf(COLOR_CREAM)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, progress: Int, fromUser: Boolean) {
                    if (fromUser) {
                        val dur = playerFragment?.player?.getDuration() ?: 0L
                        val target = (dur * progress / 1000.0).toLong()
                        timeText.text = "${formatMs(target)} / ${formatMs(dur)}"
                    }
                }

                override fun onStartTrackingTouch(sb: SeekBar?) {
                    isSeeking = true
                    uiHandler.removeCallbacks(autoHideRunnable)
                }

                override fun onStopTrackingTouch(sb: SeekBar?) {
                    isSeeking = false
                    val dur = playerFragment?.player?.getDuration() ?: 0L
                    val target = (dur * (sb?.progress ?: 0) / 1000.0).toLong()
                    playerFragment?.player?.seekTo(target, PlayerEventSource.UI)
                    scheduleAutoHide()
                }
            })
        }
        bottomCol.addView(
            seekBar,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
        )

        val bottomRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), 0, dp(4), 0)
        }
        timeText = TextView(this).apply {
            text = "0:00 / 0:00"
            setTextColor(COLOR_CREAM)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
        }
        bottomRow.addView(
            timeText,
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )

        landscapeControlsGroup = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            visibility = View.GONE
        }
        val resizeBtn = makeSmallIconBtn(android.R.drawable.ic_menu_zoom) { cycleResizeMode() }
        pipBtn = makeSmallIconBtn(android.R.drawable.ic_menu_gallery) { enterPipIfSupported() }
        landscapeControlsGroup.addView(resizeBtn)
        landscapeControlsGroup.addView(pipBtn)
        bottomRow.addView(landscapeControlsGroup)

        fullscreenBtn = makeSmallIconBtn(android.R.drawable.ic_menu_crop) {
            toggleFullscreen()
        }
        bottomRow.addView(fullscreenBtn)
        bottomCol.addView(bottomRow)

        controlsContainer.addView(
            bottomCol,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.BOTTOM),
        )

        // Lock overlay blocker (left-center unlock pill, 1s press-and-hold)
        lockBlocker = FrameLayout(this).apply {
            visibility = View.GONE
            isClickable = true
            isFocusable = true
            setOnClickListener {
                Toast.makeText(
                    this@ScenePlayerActivity,
                    "Screen locked — press & hold lock to unlock",
                    Toast.LENGTH_SHORT,
                ).show()
            }
        }
        unlockPill = TextView(this).apply {
            text = "Unlock (hold 1s)"
            setTextColor(COLOR_CREAM)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            setPadding(dp(12), dp(8), dp(12), dp(8))
            alpha = 0.78f
            background = GradientDrawable().apply {
                setColor(COLOR_FROST)
                cornerRadius = dp(999).toFloat()
                setStroke(1, 0x55FFFFFF)
            }
            setOnTouchListener { v, event ->
                when (event.action) {
                    MotionEvent.ACTION_DOWN -> {
                        uiHandler.postDelayed(unlockHoldRunnable, 1000L)
                        v.alpha = 1.0f
                        true
                    }
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                        uiHandler.removeCallbacks(unlockHoldRunnable)
                        v.alpha = 0.78f
                        if (event.action == MotionEvent.ACTION_UP) {
                            Toast.makeText(
                                this@ScenePlayerActivity,
                                "Press & hold 1s to unlock",
                                Toast.LENGTH_SHORT,
                            ).show()
                        }
                        true
                    }
                    else -> false
                }
            }
        }
        lockBlocker.addView(
            unlockPill,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER_VERTICAL or Gravity.START,
            ).apply { marginStart = dp(16) },
        )
        overlayLayer.addView(
            lockBlocker,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            ),
        )
    }

    private fun buildPortraitInfoPanel() {
        portraitContent.removeAllViews()
        val detail = bundle?.detail

        portraitContent.addView(
            TextView(this).apply {
                text = "NOW PLAYING"
                setTextColor(COLOR_RED)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
                letterSpacing = 0.14f
                setTypeface(typeface, Typeface.BOLD)
            },
        )

        portraitContent.addView(
            TextView(this).apply {
                text = detail?.name ?: "Now Playing"
                setTextColor(COLOR_INK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
                typeface = Typeface.SERIF
                setTypeface(typeface, Typeface.BOLD)
                setPadding(0, dp(4), 0, dp(4))
            },
        )

        val metaParts = buildList {
            currentEpisodeLabel()?.let { add(it) }
            detail?.year?.let { if (it > 1900) add("$it") }
            detail?.tags?.take(2)?.forEach { add(it) }
            detail?.duration?.let { if (it > 0) add("${it}m") }
        }
        if (metaParts.isNotEmpty()) {
            portraitContent.addView(
                TextView(this).apply {
                    text = metaParts.joinToString(" • ")
                    setTextColor(COLOR_INK_MUTED)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                    setPadding(0, 0, 0, dp(14))
                },
            )
        }

        // Control chips row: Quality, Subtitles, Speed, Sources
        val chipsScroll = HorizontalScrollView(this).apply { isHorizontalScrollBarEnabled = false }
        val chipsRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val qChip = makeCreamChip("Quality ${currentQualityLabel()}") { showQualitySheet() }
        val sChip = makeCreamChip("Subtitles") { showSubtitlesSheet() }
        val spChip = makeCreamChip("Speed ${formatSpeed(currentSpeed)}") { showSpeedSheet() }
        val srcChip = makeCreamChip("Sources") { showSourcesSheet() }
        portraitQualityChip = qChip
        portraitSubtitlesChip = sChip
        portraitSpeedChip = spChip

        chipsRow.addView(qChip)
        chipsRow.addView(sChip)
        chipsRow.addView(spChip)
        chipsRow.addView(srcChip)
        chipsScroll.addView(chipsRow)
        portraitContent.addView(chipsScroll)

        // Episodes (series) OR More Like This 2:3 Poster Row (movies)
        val currentIdx = episodesList.indexOfFirst { it.data == episodeId }
        val hasNext = episodesList.size > 1 && currentIdx in 0 until episodesList.lastIndex
        if (hasNext) {
            val nextBtn = TextView(this).apply {
                text = "Next Episode  →"
                setTextColor(Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                setTypeface(typeface, Typeface.BOLD)
                setPadding(dp(18), dp(10), dp(18), dp(10))
                background = GradientDrawable().apply {
                    setColor(COLOR_RED)
                    cornerRadius = dp(999).toFloat()
                }
                setOnClickListener { switchToAdjacentEpisode(1) }
            }
            portraitContent.addView(
                nextBtn,
                LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ).apply {
                    topMargin = dp(14)
                    gravity = Gravity.END
                },
            )
        }

        if (episodesList.isNotEmpty()) {
            portraitContent.addView(
                TextView(this).apply {
                    text = "Episodes"
                    setTextColor(COLOR_INK)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
                    typeface = Typeface.SERIF
                    setTypeface(typeface, Typeface.BOLD)
                    setPadding(0, dp(20), 0, dp(10))
                },
            )
            episodesList.forEachIndexed { idx, ep ->
                val isCurrent = ep.data == episodeId || (episodeId == null && idx == 0)
                portraitContent.addView(buildEpisodeRow(idx + 1, ep, isCurrent))
            }
        } else {
            val recs = detail?.recommendations.orEmpty()
            if (recs.isNotEmpty()) {
                portraitContent.addView(
                    TextView(this).apply {
                        text = "More Like This"
                        setTextColor(COLOR_INK)
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
                        typeface = Typeface.SERIF
                        setTypeface(typeface, Typeface.BOLD)
                        setPadding(0, dp(20), 0, dp(10))
                    },
                )
                val recScroll = HorizontalScrollView(this).apply {
                    isHorizontalScrollBarEnabled = false
                }
                val recRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                recs.take(12).forEach { rec ->
                    recRow.addView(buildRecommendationPosterCard(rec))
                }
                recScroll.addView(recRow)
                portraitContent.addView(recScroll)
            }
        }

        // Synopsis (3 lines) + Cast (only if data exists, never N/A)
        val plot = detail?.plot?.trim()
        if (!plot.isNullOrBlank()) {
            portraitContent.addView(
                TextView(this).apply {
                    text = "Story"
                    setTextColor(COLOR_INK)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                    typeface = Typeface.SERIF
                    setTypeface(typeface, Typeface.BOLD)
                    setPadding(0, dp(20), 0, dp(6))
                },
            )
            portraitContent.addView(
                TextView(this).apply {
                    text = plot
                    setTextColor(COLOR_INK_MUTED)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                    maxLines = 3
                    ellipsize = TextUtils.TruncateAt.END
                    setLineSpacing(0f, 1.25f)
                },
            )
        }

        val castNames = detail?.actors
            ?.mapNotNull { it.actor.name.trim().takeIf { n -> n.isNotEmpty() } }
            ?.take(8)
            .orEmpty()
        if (castNames.isNotEmpty()) {
            portraitContent.addView(
                TextView(this).apply {
                    text = "Cast"
                    setTextColor(COLOR_INK)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                    typeface = Typeface.SERIF
                    setTypeface(typeface, Typeface.BOLD)
                    setPadding(0, dp(16), 0, dp(4))
                },
            )
            portraitContent.addView(
                TextView(this).apply {
                    text = castNames.joinToString(" • ")
                    setTextColor(COLOR_INK_MUTED)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                },
            )
        }
    }

    private fun buildRecommendationPosterCard(rec: SearchResponse): View {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(dp(112), ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                marginEnd = dp(12)
            }
            setOnClickListener { openRecommendationDetail(rec) }
        }

        val posterBox = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(112), dp(168))
            background = GradientDrawable().apply {
                setColor(COLOR_PAPER_RAISED)
                cornerRadius = dp(12).toFloat()
                setStroke(1, COLOR_HAIRLINE)
            }
            clipToOutline = true
        }

        // Serif initial placeholder underneath
        val initialText = rec.name.trim().firstOrNull()?.uppercaseChar()?.toString() ?: "S"
        posterBox.addView(
            TextView(this).apply {
                text = initialText
                setTextColor(COLOR_RED)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 28f)
                typeface = Typeface.SERIF
                setTypeface(typeface, Typeface.BOLD)
                gravity = Gravity.CENTER
            },
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT),
        )

        val posterUrl = rec.posterUrl
        if (!posterUrl.isNullOrBlank()) {
            val img = ImageView(this).apply {
                scaleType = ImageView.ScaleType.CENTER_CROP
            }
            img.loadImage(posterUrl, rec.posterHeaders)
            posterBox.addView(
                img,
                FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT),
            )
        }

        card.addView(posterBox)
        card.addView(
            TextView(this).apply {
                text = rec.name
                setTextColor(COLOR_INK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                typeface = Typeface.SERIF
                setTypeface(typeface, Typeface.BOLD)
                maxLines = 2
                ellipsize = TextUtils.TruncateAt.END
                setPadding(0, dp(6), 0, 0)
            },
        )
        return card
    }

    private fun openRecommendationDetail(rec: SearchResponse) {
        val player = playerFragment?.player
        val wasPlaying = player?.getIsPlaying() == true
        if (wasPlaying) {
            player?.handleEvent(CSPlayerEvent.Pause, PlayerEventSource.UI)
        }

        val dialog = BottomSheetDialog(this)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(14), dp(20), dp(26))
            background = GradientDrawable().apply {
                setColor(COLOR_PAPER)
                cornerRadii = floatArrayOf(
                    dp(24).toFloat(), dp(24).toFloat(),
                    dp(24).toFloat(), dp(24).toFloat(),
                    0f, 0f, 0f, 0f,
                )
            }
        }
        root.addView(makeDragHandle(COLOR_HAIRLINE))
        root.addView(
            TextView(this).apply {
                text = rec.name
                setTextColor(COLOR_INK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 24f)
                typeface = Typeface.SERIF
                setTypeface(typeface, Typeface.BOLD)
                setPadding(0, dp(8), 0, dp(6))
            },
        )
        root.addView(
            TextView(this).apply {
                text = "Tap below to watch this title, or press Back to resume your current film."
                setTextColor(COLOR_INK_MUTED)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                setPadding(0, 0, 0, dp(16))
            },
        )
        val playBtn = TextView(this).apply {
            text = "Play ${rec.name}"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(13), dp(16), dp(13))
            background = GradientDrawable().apply {
                setColor(COLOR_RED)
                cornerRadius = dp(999).toFloat()
            }
            setOnClickListener {
                dialog.dismiss()
                loadAndPlayRecommendation(rec)
            }
        }
        root.addView(playBtn)
        dialog.setOnDismissListener {
            if (wasPlaying) {
                playerFragment?.player?.handleEvent(CSPlayerEvent.Play, PlayerEventSource.UI)
            }
        }
        dialog.setContentView(root)
        dialog.show()
    }

    private fun loadAndPlayRecommendation(rec: SearchResponse) {
        val apiName = bundle?.detail?.apiName ?: rec.apiName
        val api = APIHolder.getApiFromNameNull(apiName) ?: return
        Toast.makeText(this, "Loading ${rec.name}…", Toast.LENGTH_SHORT).show()
        activityScope.launch {
            val loaded = withContext(Dispatchers.IO) { runCatching { api.load(rec.url) }.getOrNull() }
            if (loaded == null) {
                Toast.makeText(this@ScenePlayerActivity, "Could not load ${rec.name}", Toast.LENGTH_SHORT).show()
                return@launch
            }
            val dataUrl = when (loaded) {
                is TvSeriesLoadResponse -> loaded.episodes.firstOrNull()?.data
                is AnimeLoadResponse -> loaded.episodes.values.flatten().firstOrNull()?.data
                else -> loaded.url
            } ?: loaded.url

            val links = mutableListOf<ExtractorLink>()
            val subs = mutableListOf<SubtitleData>()
            withContext(Dispatchers.IO) {
                runCatching {
                    api.loadLinks(
                        data = dataUrl,
                        isCasting = false,
                        subtitleCallback = { subs.add(com.lagradost.cloudstream3.ui.player.PlayerSubtitleHelper.getSubtitleData(it)) },
                        callback = { links.add(it) },
                    )
                }
            }
            if (links.isEmpty()) {
                Toast.makeText(this@ScenePlayerActivity, "No streams found", Toast.LENGTH_SHORT).show()
                return@launch
            }
            val newBundle = CachedSourceBundle(
                mediaId = "${api.name}::${rec.url}",
                episodeId = dataUrl,
                links = links,
                subtitles = subs,
                detail = loaded,
            )
            bundle = newBundle
            episodesList = extractEpisodes(loaded)
            episodeId = dataUrl
            selectedIndex = 0
            resumePositionMs = 0L
            resumeApplied = false
            attachPlayerFragment(newBundle, 0)
            buildPortraitInfoPanel()
            landscapeTitle.text = loaded.name
        }
    }

    private fun buildEpisodeRow(num: Int, ep: Episode, isCurrent: Boolean): View {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(12), dp(12), dp(12))
            background = GradientDrawable().apply {
                setColor(COLOR_PAPER_RAISED)
                cornerRadius = dp(14).toFloat()
                setStroke(
                    if (isCurrent) dp(2) else 1,
                    if (isCurrent) COLOR_RED else COLOR_HAIRLINE,
                )
            }
            setOnClickListener {
                if (!isCurrent) switchToEpisode(ep)
            }
        }
        val numView = TextView(this).apply {
            text = "$num"
            setTextColor(COLOR_RED)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.SERIF
            setTypeface(typeface, Typeface.BOLD)
            setPadding(0, 0, dp(12), 0)
        }
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        if (isCurrent) {
            col.addView(
                TextView(this).apply {
                    text = "NOW PLAYING"
                    setTextColor(COLOR_RED)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 9f)
                    setTypeface(typeface, Typeface.BOLD)
                    letterSpacing = 0.08f
                },
            )
        }
        col.addView(
            TextView(this).apply {
                text = ep.name?.takeIf { it.isNotBlank() } ?: "Episode ${ep.episode ?: num}"
                setTextColor(COLOR_INK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                typeface = Typeface.SERIF
                setTypeface(typeface, Typeface.BOLD)
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
            },
        )
        val desc = ep.description
        if (!desc.isNullOrBlank()) {
            col.addView(
                TextView(this).apply {
                    text = desc
                    setTextColor(COLOR_INK_MUTED)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                    maxLines = 2
                    ellipsize = TextUtils.TruncateAt.END
                },
            )
        }
        card.addView(numView)
        card.addView(col, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            addView(
                card,
                LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ).apply { bottomMargin = dp(10) },
            )
        }
    }

    private fun switchToAdjacentEpisode(delta: Int) {
        val idx = episodesList.indexOfFirst { it.data == episodeId }
        val nextIdx = idx + delta
        if (nextIdx in episodesList.indices) {
            switchToEpisode(episodesList[nextIdx])
        }
    }

    private fun switchToEpisode(ep: Episode) {
        val detail = bundle?.detail ?: return
        val api = APIHolder.getApiFromNameNull(detail.apiName) ?: return
        Toast.makeText(this, "Loading ${ep.name ?: "Episode"}…", Toast.LENGTH_SHORT).show()
        activityScope.launch {
            val links = mutableListOf<ExtractorLink>()
            val subs = mutableListOf<SubtitleData>()
            withContext(Dispatchers.IO) {
                runCatching {
                    api.loadLinks(
                        data = ep.data,
                        isCasting = false,
                        subtitleCallback = { subs.add(com.lagradost.cloudstream3.ui.player.PlayerSubtitleHelper.getSubtitleData(it)) },
                        callback = { links.add(it) },
                    )
                }
            }
            if (links.isEmpty()) {
                Toast.makeText(this@ScenePlayerActivity, "No streams for this episode", Toast.LENGTH_SHORT).show()
                return@launch
            }
            val newBundle = CachedSourceBundle(
                mediaId = mediaId,
                episodeId = ep.data,
                links = links,
                subtitles = subs,
                detail = detail,
            )
            bundle = newBundle
            episodeId = ep.data
            selectedIndex = 0
            resumePositionMs = 0L
            resumeApplied = false
            attachPlayerFragment(newBundle, 0)
            buildPortraitInfoPanel()
            landscapeSubtitle.text = currentEpisodeLabel() ?: ""
        }
    }

    // ==================== CUSTOM SCENE SHEETS (NO OLD CLOUDSTREAM DIALOGS) ====================

    private fun showSubtitlesSheet() {
        val player = playerFragment?.player ?: return
        val tracks = runCatching { player.getVideoTracks() }.getOrNull()
        val subs = buildList {
            addAll(bundle?.subtitles.orEmpty())
            tracks?.allTextTracks.orEmpty().forEach { tt ->
                val label = tt.label ?: tt.language ?: "Subtitle"
                if (none { it.originalName.equals(label, ignoreCase = true) }) {
                    add(
                        SubtitleData(
                            originalName = label,
                            nameSuffix = "",
                            url = tt.id.orEmpty(),
                            origin = SubtitleOrigin.EMBEDDED_IN_VIDEO,
                            mimeType = tt.sampleMimeType ?: "text/vtt",
                            headers = emptyMap(),
                            languageCode = tt.language,
                        ),
                    )
                }
            }
        }.sortedBy { sub ->
            val l = "${sub.originalName} ${sub.languageCode.orEmpty()}".lowercase()
            when {
                l.contains("hindi") || l.contains("hin") || l == "hi" -> 0
                l.contains("english") || l.contains("eng") || l == "en" -> 1
                else -> 2
            }
        }

        showSceneSheet("Subtitles") { container, dialog ->
            container.addView(
                makeSheetOptionRow("Off", currentSubtitleLabel == "Off") {
                    currentSubtitleLabel = "Off"
                    player.setPreferredSubtitles(null)
                    portraitSubtitlesChip?.text = "Subtitles Off"
                    dialog.dismiss()
                },
            )
            subs.forEach { sub ->
                val label = sub.originalName.ifBlank { sub.languageCode ?: "Subtitle" }
                container.addView(
                    makeSheetOptionRow(label, currentSubtitleLabel == label) {
                        currentSubtitleLabel = label
                        player.setPreferredSubtitles(sub)
                        portraitSubtitlesChip?.text = "Subtitles $label"
                        dialog.dismiss()
                    },
                )
            }
        }
    }

    private fun showAudioSheet() {
        val player = playerFragment?.player ?: return
        val tracks = runCatching { player.getVideoTracks() }.getOrNull()
        val audioTracks = tracks?.allAudioTracks.orEmpty().sortedBy { t ->
            val l = "${t.label.orEmpty()} ${t.language.orEmpty()}".lowercase()
            when {
                l.contains("hindi") || l.contains("hin") || l == "hi" -> 0
                l.contains("english") || l.contains("eng") || l == "en" -> 1
                else -> 2
            }
        }
        val currentAudio = tracks?.currentAudioTrack
        showSceneSheet("Audio Language") { container, dialog ->
            if (audioTracks.isEmpty()) {
                container.addView(
                    makeSheetOptionRow("Default Audio", true) { dialog.dismiss() },
                )
            } else {
                audioTracks.forEach { track ->
                    val label = track.label?.takeIf { it.isNotBlank() }
                        ?: track.language?.uppercase()
                        ?: "Audio"
                    val isCurrent = currentAudio?.id == track.id &&
                        currentAudio?.formatIndex == track.formatIndex
                    container.addView(
                        makeSheetOptionRow(label, isCurrent) {
                            player.setPreferredAudioTrack(track.language, track.id, track.formatIndex)
                            dialog.dismiss()
                        },
                    )
                }
            }
        }
    }

    private fun showQualitySheet() {
        val player = playerFragment?.player ?: return
        val tracks = runCatching { player.getVideoTracks() }.getOrNull()
        val videoTracks = tracks?.allVideoTracks.orEmpty()
            .sortedByDescending { it.height ?: 0 }
        val currentVideo = tracks?.currentVideoTrack

        showSceneSheet("Quality") { container, dialog ->
            container.addView(
                makeSheetOptionRow("Auto", currentVideo == null) {
                    player.setMaxVideoSize(Int.MAX_VALUE, Int.MAX_VALUE, null)
                    portraitQualityChip?.text = "Quality Auto"
                    dialog.dismiss()
                },
            )
            videoTracks.forEach { vt ->
                val label = vt.label?.takeIf { it.isNotBlank() }
                    ?: if ((vt.height ?: 0) > 0) "${vt.height}p" else "Stream"
                val isCurrent = currentVideo?.id == vt.id
                container.addView(
                    makeSheetOptionRow(label, isCurrent) {
                        val w = vt.width ?: Int.MAX_VALUE
                        val h = vt.height ?: Int.MAX_VALUE
                        player.setMaxVideoSize(w, h, vt.id)
                        portraitQualityChip?.text = "Quality $label"
                        dialog.dismiss()
                    },
                )
            }
        }
    }

    private fun showSpeedSheet() {
        val speeds = listOf(0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 2.0f)
        showSceneSheet("Playback Speed") { container, dialog ->
            speeds.forEach { spd ->
                container.addView(
                    makeSheetOptionRow(formatSpeed(spd), spd == currentSpeed) {
                        currentSpeed = spd
                        playerFragment?.sceneSetSpeed(spd)
                        portraitSpeedChip?.text = "Speed ${formatSpeed(spd)}"
                        dialog.dismiss()
                    },
                )
            }
        }
    }

    private fun showSourcesSheet() {
        val currentBundle = bundle ?: return
        val indexed = currentBundle.links.mapIndexed { idx, link -> idx to link }
            .sortedBy { (_, link) ->
                val text = "${link.name} ${link.source}".lowercase()
                when {
                    text.contains("hindi") || text.contains("hin") || text.contains("dual") -> 0
                    text.contains("english") || text.contains("eng") -> 1
                    else -> 2
                }
            }
        showSceneSheet("Select Stream") { container, dialog ->
            indexed.forEach { (idx, link) ->
                val q = Qualities.getStringByInt(link.quality).ifBlank { "Auto" }
                val label = "${link.name.ifBlank { link.source }} • $q"
                container.addView(
                    makeSheetOptionRow(label, idx == selectedIndex) {
                        val pos = playerFragment?.player?.getPosition() ?: 0L
                        selectedIndex = idx
                        resumePositionMs = pos
                        resumeApplied = false
                        attachPlayerFragment(currentBundle, idx)
                        portraitQualityChip?.text = "Quality $q"
                        dialog.dismiss()
                    },
                )
            }
        }
    }

    private fun showPlaybackSettingsSheet() {
        showSceneSheet("Playback Settings") { container, dialog ->
            container.addView(
                makeSettingsDrillRow("Speed", formatSpeed(currentSpeed)) {
                    dialog.dismiss()
                    showSpeedSheet()
                },
            )
            container.addView(
                makeSettingsDrillRow("Quality", currentQualityLabel()) {
                    dialog.dismiss()
                    showQualitySheet()
                },
            )
            container.addView(
                makeSettingsDrillRow("Audio", "Hindi / Track") {
                    dialog.dismiss()
                    showAudioSheet()
                },
            )
            container.addView(
                makeSettingsDrillRow("Subtitles", currentSubtitleLabel) {
                    dialog.dismiss()
                    showSubtitlesSheet()
                },
            )
            container.addView(
                makeSettingsDrillRow("Sources", "${bundle?.links?.size ?: 1} streams") {
                    dialog.dismiss()
                    showSourcesSheet()
                },
            )
            container.addView(
                makeSettingsDrillRow("Resize", resizeLabel(currentResize)) {
                    cycleResizeMode()
                    dialog.dismiss()
                },
            )
            container.addView(
                makeSettingsDrillRow("Screen Lock", if (isLocked) "Locked" else "Off") {
                    dialog.dismiss()
                    setLocked(!isLocked)
                },
            )
        }
    }

    private fun showSceneSheet(
        title: String,
        populate: (LinearLayout, BottomSheetDialog) -> Unit,
    ) {
        val isDark = resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val sheetBg = if (isDark) COLOR_INK else COLOR_PAPER_RAISED
        val textColor = if (isDark) COLOR_CREAM else COLOR_INK
        val handleColor = if (isDark) COLOR_DARK_HAIRLINE else COLOR_HAIRLINE

        val dialog = BottomSheetDialog(this)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(10), dp(20), dp(26))
            background = GradientDrawable().apply {
                setColor(sheetBg)
                cornerRadii = floatArrayOf(
                    dp(24).toFloat(), dp(24).toFloat(),
                    dp(24).toFloat(), dp(24).toFloat(),
                    0f, 0f, 0f, 0f,
                )
            }
        }
        root.addView(makeDragHandle(handleColor))
        root.addView(
            TextView(this).apply {
                text = title
                setTextColor(textColor)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
                typeface = Typeface.SERIF
                setTypeface(typeface, Typeface.BOLD)
                setPadding(0, dp(6), 0, dp(14))
            },
        )
        val scroll = NestedScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            )
        }
        val listCol = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        populate(listCol, dialog)
        scroll.addView(listCol)
        root.addView(scroll)

        dialog.setOnDismissListener {
            if (resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE) {
                WindowCompat.getInsetsController(window, window.decorView)
                    .hide(WindowInsetsCompat.Type.systemBars())
            }
            if (controlsVisible) scheduleAutoHide()
        }
        dialog.setContentView(root)
        dialog.show()
    }

    private fun makeDragHandle(color: Int): View {
        return View(this).apply {
            background = GradientDrawable().apply {
                setColor(color)
                cornerRadius = dp(999).toFloat()
            }
            layoutParams = LinearLayout.LayoutParams(dp(40), dp(4)).apply {
                gravity = Gravity.CENTER_HORIZONTAL
                bottomMargin = dp(8)
            }
        }
    }

    private fun makeSheetOptionRow(
        label: String,
        selected: Boolean,
        onClick: () -> Unit,
    ): View {
        val isDark = resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val rowBg = if (isDark) COLOR_INK_RAISED else COLOR_PAPER
        val border = if (selected) COLOR_RED else (if (isDark) COLOR_DARK_HAIRLINE else COLOR_HAIRLINE)
        val textColor = if (selected) COLOR_RED else (if (isDark) COLOR_CREAM else COLOR_INK)

        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(13), dp(14), dp(13))
            background = GradientDrawable().apply {
                setColor(rowBg)
                cornerRadius = dp(14).toFloat()
                setStroke(1, border)
            }
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(8) }
            setOnClickListener { onClick() }
        }
        row.addView(
            TextView(this).apply {
                text = label
                setTextColor(textColor)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                setTypeface(typeface, if (selected) Typeface.BOLD else Typeface.NORMAL)
            },
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )
        if (selected) {
            row.addView(
                TextView(this).apply {
                    text = "✓"
                    setTextColor(COLOR_RED)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                    setTypeface(typeface, Typeface.BOLD)
                },
            )
        }
        return row
    }

    private fun makeSettingsDrillRow(
        label: String,
        value: String,
        onClick: () -> Unit,
    ): View {
        val isDark = resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val rowBg = if (isDark) COLOR_INK_RAISED else COLOR_PAPER
        val border = if (isDark) COLOR_DARK_HAIRLINE else COLOR_HAIRLINE
        val textColor = if (isDark) COLOR_CREAM else COLOR_INK

        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(14), dp(14), dp(14))
            background = GradientDrawable().apply {
                setColor(rowBg)
                cornerRadius = dp(14).toFloat()
                setStroke(1, border)
            }
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(8) }
            setOnClickListener { onClick() }
        }
        row.addView(
            TextView(this).apply {
                text = label
                setTextColor(textColor)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                setTypeface(typeface, Typeface.BOLD)
            },
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )
        row.addView(
            TextView(this).apply {
                text = "$value  ›"
                setTextColor(COLOR_RED)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                setTypeface(typeface, Typeface.BOLD)
            },
        )
        return row
    }

    private fun cycleResizeMode() {
        currentResize = when (currentResize) {
            PlayerResize.Fit -> PlayerResize.Zoom
            PlayerResize.Zoom -> PlayerResize.Fill
            PlayerResize.Fill -> PlayerResize.Fit
        }
        saveResize(currentResize)
        playerFragment?.sceneResize(currentResize, showToast = false)
        Toast.makeText(this, resizeLabel(currentResize), Toast.LENGTH_SHORT).show()
    }

    private fun resizeLabel(mode: PlayerResize): String = when (mode) {
        PlayerResize.Fit -> "Fit"
        PlayerResize.Zoom -> "Fill / Crop"
        PlayerResize.Fill -> "Stretch"
    }

    private fun loadSavedResize(): PlayerResize {
        val ordinal = getSharedPreferences(PREFS_PLAYER, Context.MODE_PRIVATE)
            .getInt("$KEY_RESIZE_PREFIX$mediaId", 0)
        return PlayerResize.entries.getOrElse(ordinal) { PlayerResize.Fit }
    }

    private fun saveResize(mode: PlayerResize) {
        getSharedPreferences(PREFS_PLAYER, Context.MODE_PRIVATE)
            .edit()
            .putInt("$KEY_RESIZE_PREFIX$mediaId", mode.ordinal)
            .apply()
    }

    private fun updatePlaybackTick() {
        val player = playerFragment?.player ?: return
        val pos = runCatching { player.getPosition() ?: 0L }.getOrDefault(0L)
        val dur = runCatching { player.getDuration() ?: 0L }.getOrDefault(0L)
        val playing = runCatching { player.getIsPlaying() }.getOrDefault(false)

        if (!resumeApplied && resumePositionMs > 3000L && dur > resumePositionMs) {
            resumeApplied = true
            player.seekTo(resumePositionMs, PlayerEventSource.UI)
            Toast.makeText(
                this,
                "Resumed at ${formatMs(resumePositionMs)}",
                Toast.LENGTH_SHORT,
            ).show()
        }

        // Show custom red spinner if playing but position hasn't advanced yet
        val isBuffering = playing && (dur <= 0L || pos == lastPositionTickMs)
        lastPositionTickMs = pos
        bufferingSpinner.visibility = if (isBuffering) View.VISIBLE else View.GONE

        if (!isSeeking && dur > 0L) {
            val pct = ((pos.toDouble() / dur.toDouble()) * 1000.0).roundToInt().coerceIn(0, 1000)
            seekBar.progress = pct
            thinProgressBar.progress = pct
            timeText.text = "${formatMs(pos)} / ${formatMs(dur)}"
        }
        updatePlayPauseIcon()
    }

    private fun updatePlayPauseIcon() {
        val playing = playerFragment?.player?.getIsPlaying() == true
        playPauseBtn.setImageResource(
            if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
        )
    }

    private fun setPlayCircleSize(dpSize: Int) {
        val px = dp(dpSize)
        val lp = playPauseBtn.layoutParams as LinearLayout.LayoutParams
        lp.width = px
        lp.height = px
        playPauseBtn.layoutParams = lp
    }

    private fun makeFrostedCircleButton(iconRes: Int, onClick: () -> Unit): ImageButton {
        return ImageButton(this).apply {
            setImageResource(iconRes)
            setColorFilter(COLOR_CREAM)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(COLOR_FROST)
                setStroke(1, 0x44FFFFFF)
            }
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            layoutParams = LinearLayout.LayoutParams(dp(38), dp(38))
            setOnClickListener { onClick() }
        }
    }

    private fun makeFrostedTextButton(label: String, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(COLOR_CREAM)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(COLOR_FROST)
                setStroke(1, 0x44FFFFFF)
            }
            layoutParams = LinearLayout.LayoutParams(dp(38), dp(38))
            setOnClickListener { onClick() }
        }
    }

    private fun makeSeekJumpButton(jump: String, caption: String, onClick: () -> Unit): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(12), dp(8), dp(12), dp(8))
            addView(
                TextView(this@ScenePlayerActivity).apply {
                    text = jump
                    setTextColor(COLOR_CREAM)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                    setTypeface(typeface, Typeface.BOLD)
                },
            )
            addView(
                TextView(this@ScenePlayerActivity).apply {
                    text = caption
                    setTextColor(0xBBFAF5EB.toInt())
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 9f)
                    letterSpacing = 0.1f
                },
            )
            setOnClickListener { onClick() }
        }
    }

    private fun makeSmallIconBtn(iconRes: Int, onClick: () -> Unit): ImageButton {
        return ImageButton(this).apply {
            setImageResource(iconRes)
            setColorFilter(COLOR_CREAM)
            setBackgroundColor(Color.TRANSPARENT)
            layoutParams = LinearLayout.LayoutParams(dp(34), dp(34)).apply { marginEnd = dp(4) }
            setOnClickListener { onClick() }
        }
    }

    private fun makeCreamChip(label: String, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(COLOR_INK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            setTypeface(typeface, Typeface.BOLD)
            setPadding(dp(14), dp(8), dp(14), dp(8))
            background = GradientDrawable().apply {
                setColor(COLOR_PAPER_RAISED)
                cornerRadius = dp(12).toFloat()
                setStroke(1, COLOR_HAIRLINE)
            }
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { marginEnd = dp(8) }
            setOnClickListener { onClick() }
        }
    }

    private fun extractEpisodes(detail: LoadResponse?): List<Episode> {
        return when (detail) {
            is TvSeriesLoadResponse -> detail.episodes
            is AnimeLoadResponse -> detail.episodes.values.flatten()
            else -> emptyList()
        }
    }

    private fun currentEpisodeLabel(): String? {
        val ep = episodesList.firstOrNull { it.data == episodeId } ?: return null
        val s = ep.season ?: 1
        val e = ep.episode ?: 1
        val title = ep.name?.takeIf { it.isNotBlank() }?.let { " • \"$it\"" } ?: ""
        return "S$s:E$e$title"
    }

    private fun currentQualityLabel(): String {
        val link = bundle?.links?.getOrNull(selectedIndex) ?: return "Auto"
        return Qualities.getStringByInt(link.quality).ifBlank { "Auto" }
    }

    private fun formatSpeed(speed: Float): String {
        return if (speed % 1f == 0f) "${speed.toInt()}x" else "${speed}x"
    }

    private fun formatMs(ms: Long): String {
        val totalSec = (ms / 1000L).coerceAtLeast(0L)
        val h = totalSec / 3600L
        val m = (totalSec % 3600L) / 60L
        val s = totalSec % 60L
        return if (h > 0) String.format("%d:%02d:%02d", h, m, s)
        else String.format("%d:%02d", m, s)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).roundToInt()

    private fun finishWithPlaybackResult() {
        val player = playerFragment?.player
        val positionMs = runCatching { player?.getPosition() ?: 0L }.getOrDefault(0L)
        val durationMs = runCatching { player?.getDuration() ?: 0L }.getOrDefault(0L)
        val completed = durationMs > 0L && (positionMs.toDouble() / durationMs.toDouble()) >= 0.90

        setResult(
            Activity.RESULT_OK,
            Intent().apply {
                putExtra(EXTRA_MEDIA_ID, mediaId)
                putExtra(EXTRA_EPISODE_ID, episodeId)
                putExtra(EXTRA_POSITION_MS, positionMs)
                putExtra(EXTRA_DURATION_MS, durationMs)
                putExtra(EXTRA_COMPLETED, completed)
            },
        )
        finish()
    }
}
