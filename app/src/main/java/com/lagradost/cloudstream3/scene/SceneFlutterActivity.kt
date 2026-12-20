package com.lagradost.cloudstream3.scene

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import androidx.activity.result.contract.ActivityResultContracts
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.plugins.PluginManager
import com.lagradost.cloudstream3.plugins.RepositoryManager
import com.lagradost.cloudstream3.scene.bridge.FlutterError
import com.lagradost.cloudstream3.scene.bridge.PlaybackResult
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeApi
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeImpl
import com.lagradost.cloudstream3.ui.settings.extensions.RepositoryData
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/**
 * Host activity for the SCENE Flutter UI module.
 * Ensures default repositories and AniVortex are preinstalled on first launch
 * without ever exposing legacy CloudStream UI.
 */
class SceneFlutterActivity : FlutterFragmentActivity() {

    companion object {
        private const val TAG = "SceneFlutterActivity"
        private const val PREFS_NAME = "scene_preinstall_prefs"
        private const val KEY_PREINSTALLED_V1 = "preinstalled_anivortex_v1"

        private const val OFFICIAL_REPO_URL =
            "https://raw.githubusercontent.com/recloudstream/extensions/master/repo.json"
        private const val PHISHER_REPO_URL =
            "https://raw.githubusercontent.com/phisher98/cloudstream-extensions-phisher/refs/heads/builds/repo.json"
        private const val DEFAULT_PLUGIN_INTERNAL_NAME = "AniVortex"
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
                ensureDefaultReposAndPlugin()
                PluginManager.___DO_NOT_CALL_FROM_A_PLUGIN_loadAllOnlinePlugins(applicationContext)
                APIHolder.initAll()
            }.onFailure { err ->
                Log.e(TAG, "Failed to initialize CloudStream plugins on startup", err)
            }
        }
    }

    private suspend fun ensureDefaultReposAndPlugin() {
        val existingUrls = RepositoryManager.getRepositories().map { it.url }.toSet()
        val phisherRepo = RepositoryData(
            iconUrl = null,
            name = "Phisher Repo",
            url = PHISHER_REPO_URL,
            description = "Phisher98 CloudStream Extensions",
        )
        if (!existingUrls.contains(PHISHER_REPO_URL)) {
            RepositoryManager.addRepository(phisherRepo)
        }
        if (!existingUrls.contains(OFFICIAL_REPO_URL)) {
            RepositoryManager.addRepository(
                RepositoryData(
                    iconUrl = null,
                    name = "Official CloudStream",
                    url = OFFICIAL_REPO_URL,
                    description = "Official CloudStream Extensions",
                ),
            )
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_PREINSTALLED_V1, false)) return

        val alreadyInstalled = PluginManager.getPluginsOnline()
            .any { it.internalName.equals(DEFAULT_PLUGIN_INTERNAL_NAME, ignoreCase = true) }
        if (alreadyInstalled) {
            prefs.edit().putBoolean(KEY_PREINSTALLED_V1, true).apply()
            return
        }

        val repoPlugins = RepositoryManager.getRepoPlugins(phisherRepo).orEmpty()
        val target = repoPlugins.firstOrNull {
            it.plugin.internalName.equals(DEFAULT_PLUGIN_INTERNAL_NAME, ignoreCase = true)
        }?.plugin ?: return

        val installed = PluginManager.downloadPlugin(
            activity = this,
            pluginUrl = target.url,
            pluginHash = target.fileHash,
            internalName = target.internalName,
            repositoryUrl = PHISHER_REPO_URL,
            loadPlugin = true,
        )
        if (installed) {
            prefs.edit().putBoolean(KEY_PREINSTALLED_V1, true).apply()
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
