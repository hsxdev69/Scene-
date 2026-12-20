package com.lagradost.cloudstream3.scene

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.plugins.PluginManager
import com.lagradost.cloudstream3.scene.bridge.FlutterError
import com.lagradost.cloudstream3.scene.bridge.PlaybackResult
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeApi
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeImpl
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/**
 * Host activity for the SCENE Flutter UI module.
 * Loads installed CloudStream plugins on startup and exposes the Pigeon bridge.
 */
class SceneFlutterActivity : FlutterActivity() {

    companion object {
        private const val REQ_SCENE_PLAYER = 9042
    }

    private val initScope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private var pendingPlaybackCallback: ((Result<PlaybackResult>) -> Unit)? = null
    private var pendingMediaId: String = ""
    private var pendingEpisodeId: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        CommonActivity.init(this)
        super.onCreate(savedInstanceState)

        initScope.launch {
            runCatching {
                PluginManager.___DO_NOT_CALL_FROM_A_PLUGIN_loadAllOnlinePlugins(applicationContext)
                APIHolder.initAll()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = SceneBridgeImpl(
            activity = this,
            launchPlayer = { intent, callback ->
                pendingPlaybackCallback = callback
                pendingMediaId = intent.getStringExtra(ScenePlayerActivity.EXTRA_MEDIA_ID).orEmpty()
                pendingEpisodeId = intent.getStringExtra(ScenePlayerActivity.EXTRA_EPISODE_ID)
                @Suppress("DEPRECATION")
                startActivityForResult(intent, REQ_SCENE_PLAYER)
            },
        )
        SceneBridgeApi.setUp(flutterEngine.dartExecutor.binaryMessenger, bridge)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_SCENE_PLAYER) return

        val cb = pendingPlaybackCallback ?: return
        pendingPlaybackCallback = null

        if (resultCode != Activity.RESULT_OK || data == null) {
            cb(Result.failure(FlutterError("cancelled", "Playback was cancelled.", null)))
            return
        }

        cb(
            Result.success(
                PlaybackResult(
                    mediaId = data.getStringExtra(ScenePlayerActivity.EXTRA_MEDIA_ID) ?: pendingMediaId,
                    episodeId = data.getStringExtra(ScenePlayerActivity.EXTRA_EPISODE_ID) ?: pendingEpisodeId,
                    positionMs = data.getLongExtra(ScenePlayerActivity.EXTRA_POSITION_MS, 0L),
                    durationMs = data.getLongExtra(ScenePlayerActivity.EXTRA_DURATION_MS, 0L),
                    completed = data.getBooleanExtra(ScenePlayerActivity.EXTRA_COMPLETED, false),
                ),
            ),
        )
    }
}
