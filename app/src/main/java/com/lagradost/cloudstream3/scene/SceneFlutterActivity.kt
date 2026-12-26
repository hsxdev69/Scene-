package com.lagradost.cloudstream3.scene

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import androidx.activity.result.contract.ActivityResultContracts
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.MainAPI
import com.lagradost.cloudstream3.SettingsJson
import com.lagradost.cloudstream3.UnsafeSSL
import com.lagradost.cloudstream3.app
import com.lagradost.cloudstream3.insecureApp
import com.lagradost.cloudstream3.network.initClient
import com.lagradost.cloudstream3.plugins.PluginManager
import com.lagradost.cloudstream3.plugins.RepositoryManager
import com.lagradost.cloudstream3.scene.bridge.FlutterError
import com.lagradost.cloudstream3.scene.bridge.PlaybackResult
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeApi
import com.lagradost.cloudstream3.scene.bridge.SceneBridgeImpl
import com.lagradost.cloudstream3.ui.settings.extensions.RepositoryData
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

object SceneStartupState {
    @Volatile
    var readyDeferred: CompletableDeferred<Unit> = CompletableDeferred()

    @Volatile
    var retryPreinstall: (suspend () -> Unit)? = null

    @Volatile
    var lastStartupError: String? = null
}

/**
 * Host activity for the SCENE Flutter UI module.
 * Initializes CloudStream HTTP clients, silently preinstalls AniVortex,
 * and signals [SceneStartupState.readyDeferred] when providers are ready.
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
        private val DEFAULT_PLUGINS = listOf("AniVortex", "HDhub4u")
    }

    private val exceptionHandler = CoroutineExceptionHandler { _, throwable ->
        Log.e(TAG, "Background plugin init error", throwable)
        SceneStartupState.readyDeferred.complete(Unit)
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
        app.initClient(this, ignoreSSL = false)
        @OptIn(UnsafeSSL::class)
        insecureApp.initClient(this, ignoreSSL = true)
        MainAPI.settingsForProvider = SettingsJson()
        CommonActivity.init(this)

        super.onCreate(savedInstanceState)

        SceneStartupState.retryPreinstall = {
            ensureDefaultReposAndPlugin()
            PluginManager.___DO_NOT_CALL_FROM_A_PLUGIN_loadAllOnlinePlugins(applicationContext)
            APIHolder.initAll()
        }

        initScope.launch {
            try {
                SceneStartupState.retryPreinstall?.invoke()
            } catch (err: Throwable) {
                Log.e(TAG, "Failed to initialize CloudStream plugins on startup", err)
            } finally {
                SceneStartupState.readyDeferred.complete(Unit)
            }
        }
    }

    override fun onDestroy() {
        initScope.coroutineContext[kotlinx.coroutines.Job]?.cancel()
        super.onDestroy()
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
        val installedNames = PluginManager.getPluginsOnline()
            .map { it.internalName.lowercase() }
            .toSet()
        val missing = DEFAULT_PLUGINS.filter { !installedNames.contains(it.lowercase()) }

        if (missing.isEmpty()) {
            prefs.edit().putBoolean(KEY_PREINSTALLED_V1, true).apply()
            return
        }

        // Try fetching and installing missing default plugins (AniVortex + HDhub4u)
        SceneStartupState.lastStartupError = null
        repeat(2) { attempt ->
            val currentInstalled = PluginManager.getPluginsOnline()
                .map { it.internalName.lowercase() }
                .toSet()
            val stillMissing = DEFAULT_PLUGINS.filter { !currentInstalled.contains(it.lowercase()) }
            if (stillMissing.isEmpty()) {
                prefs.edit().putBoolean(KEY_PREINSTALLED_V1, true).apply()
                SceneStartupState.lastStartupError = null
                return
            }

            val repoPlugins = try {
                RepositoryManager.getRepoPlugins(phisherRepo).orEmpty()
            } catch (err: Throwable) {
                Log.e(TAG, "getRepoPlugins failed on attempt ${attempt + 1}", err)
                SceneStartupState.lastStartupError =
                    "Repository unreachable: ${err::class.java.simpleName}: ${err.message}"
                emptyList()
            }

            Log.i(TAG, "Repo plugins fetched: ${repoPlugins.size}")
            for (pluginName in stillMissing) {
                val target = repoPlugins.firstOrNull {
                    it.plugin.internalName.equals(pluginName, ignoreCase = true)
                }?.plugin ?: continue
                val installed = try {
                    PluginManager.downloadPlugin(
                        activity = this,
                        pluginUrl = target.url,
                        pluginHash = target.fileHash,
                        internalName = target.internalName,
                        repositoryUrl = PHISHER_REPO_URL,
                        loadPlugin = true,
                    )
                } catch (err: Throwable) {
                    Log.e(TAG, "downloadPlugin failed for ${target.internalName}", err)
                    if (PluginManager.getPluginsOnline().isEmpty()) {
                        SceneStartupState.lastStartupError =
                            "Extension install failed: ${err::class.java.simpleName}: ${err.message}"
                    }
                    false
                }
                if (installed) {
                    Log.i(TAG, "Installed plugin: ${target.internalName}")
                }
            }

            if (PluginManager.getPluginsOnline().isNotEmpty()) {
                prefs.edit().putBoolean(KEY_PREINSTALLED_V1, true).apply()
                SceneStartupState.lastStartupError = null
                if (DEFAULT_PLUGINS.all { name ->
                        PluginManager.getPluginsOnline().any { it.internalName.equals(name, ignoreCase = true) }
                    }
                ) {
                    return
                }
            } else if (repoPlugins.isNotEmpty() && SceneStartupState.lastStartupError == null) {
                SceneStartupState.lastStartupError = "Extension not found in repository (${repoPlugins.size} plugins)"
            }
            Log.w(TAG, "Default plugins auto-install attempt ${attempt + 1} incomplete: ${SceneStartupState.lastStartupError}")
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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.harshal.panflix/downloads",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getTmdbKey" -> result.success(com.lagradost.cloudstream3.BuildConfig.TMDB_API_KEY)
                "listDownloads" -> result.success(PanFlixDownloadManager.listDownloads(this))
                "startDownload" -> {
                    val mediaId = call.argument<String>("mediaId").orEmpty()
                    val episodeId = call.argument<String>("episodeId")
                    val title = call.argument<String>("title").orEmpty()
                    val subtitle = call.argument<String>("subtitle").orEmpty()
                    val posterUrl = call.argument<String>("posterUrl")
                    val id = PanFlixDownloadManager.startDownload(
                        this, mediaId, episodeId, title, subtitle, posterUrl,
                    )
                    result.success(id)
                }
                "pauseDownload" -> {
                    val id = call.argument<String>("id").orEmpty()
                    PanFlixDownloadManager.pauseDownload(this, id)
                    result.success(true)
                }
                "resumeDownload" -> {
                    val id = call.argument<String>("id").orEmpty()
                    PanFlixDownloadManager.resumeDownload(this, id)
                    result.success(true)
                }
                "cancelDownload" -> {
                    val id = call.argument<String>("id").orEmpty()
                    PanFlixDownloadManager.cancelDownload(this, id)
                    result.success(true)
                }
                "deleteDownload" -> {
                    val id = call.argument<String>("id").orEmpty()
                    result.success(PanFlixDownloadManager.deleteDownload(this, id))
                }
                "playOffline" -> {
                    val id = call.argument<String>("id").orEmpty()
                    PanFlixDownloadManager.launchOfflinePlayer(
                        activity = this,
                        id = id,
                        launchPlayer = { intent, callback ->
                            pendingPlaybackCallback = callback
                            pendingMediaId = intent.getStringExtra(ScenePlayerActivity.EXTRA_MEDIA_ID).orEmpty()
                            pendingEpisodeId = intent.getStringExtra(ScenePlayerActivity.EXTRA_EPISODE_ID)
                            playerLauncher.launch(intent)
                        },
                        onResult = { res ->
                            res.fold(
                                onSuccess = { result.success(true) },
                                onFailure = { err -> result.error("offline_play", err.message, null) },
                            )
                        },
                    )
                }
                else -> result.notImplemented()
            }
        }
    }
}
