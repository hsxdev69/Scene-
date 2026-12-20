package com.lagradost.cloudstream3.scene

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.util.Log
import androidx.activity.result.contract.ActivityResultContracts
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.plugins.PluginManager
import com.lagradost.cloudstream3.scene.bridge.FlutterError
import com.lagradost.cloudstream3.scene.bridge.PlaybackResult
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeApi
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeImpl
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/**
 * Host activity for the SCENE Flutter UI module.
 * Uses [FlutterFragmentActivity] so it is a [androidx.fragment.app.FragmentActivity] /
 * [androidx.activity.ComponentActivity] compatible with [CommonActivity.init].
 */
class SceneFlutterActivity : FlutterFragmentActivity() {

    companion object {
        private const val TAG = "SceneFlutterActivity"
    }

    private val exceptionHandler = CoroutineExceptionHandler { _, throwable ->
        Log.e(TAG, "Background plugin init error", throwable)
    }
    private val initScope = CoroutineScope(Dispatchers.IO + SupervisorJob() + exceptionHandler)

    private var pendingPlaybackCallback: ((Result<PlaybackResult>) -> Unit)? = null
    private var pendingMediaId: String = ""
    private var pendingEpisodeId: String? = null

    private val playerLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult(),
    ) { result ->
        val cb = pendingPlaybackCallback ?: return@registerForActivityResult
        pendingPlaybackCallback = null

        val data = result.data
        if (result.resultCode != Activity.RESULT_OK || data == null) {
            cb(Result.failure(FlutterError("cancelled", "Playback was cancelled.", null)))
            return@registerForActivityResult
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

    override fun onCreate(savedInstanceState: Bundle?) {
        CommonActivity.init(this)
        super.onCreate(savedInstanceState)

        initScope.launch {
            runCatching {
                PluginManager.___DO_NOT_CALL_FROM_A_PLUGIN_loadAllOnlinePlugins(applicationContext)
                APIHolder.initAll()
            }.onFailure { err ->
                Log.e(TAG, "Failed to load CloudStream plugins on startup", err)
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
                playerLauncher.launch(intent)
            },
        )
        SceneBridgeApi.setUp(flutterEngine.dartExecutor.binaryMessenger, bridge)
    }
}
