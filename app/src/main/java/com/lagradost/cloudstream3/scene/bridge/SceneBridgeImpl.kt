package com.lagradost.cloudstream3.scene.bridge

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.util.Base64
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.AnimeLoadResponse
import com.lagradost.cloudstream3.BuildConfig
import com.lagradost.cloudstream3.HomePageList
import com.lagradost.cloudstream3.LoadResponse
import com.lagradost.cloudstream3.MainAPI
import com.lagradost.cloudstream3.MainPageRequest
import com.lagradost.cloudstream3.MovieLoadResponse
import com.lagradost.cloudstream3.SearchResponse
import com.lagradost.cloudstream3.TvSeriesLoadResponse
import com.lagradost.cloudstream3.TvType
import com.lagradost.cloudstream3.plugins.PluginManager
import com.lagradost.cloudstream3.plugins.RepositoryManager
import com.lagradost.cloudstream3.scene.CachedSourceBundle
import com.lagradost.cloudstream3.scene.ScenePlayerActivity
import com.lagradost.cloudstream3.scene.SceneSourceCache
import com.lagradost.cloudstream3.scene.SceneStartupState
import com.lagradost.cloudstream3.ui.player.PlayerSubtitleHelper
import com.lagradost.cloudstream3.ui.player.SubtitleData
import com.lagradost.cloudstream3.ui.settings.extensions.RepositoryData
import com.lagradost.cloudstream3.utils.ExtractorLink
import com.lagradost.cloudstream3.utils.Qualities
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import java.io.File
import java.nio.charset.StandardCharsets
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Kotlin adapter implementing the Pigeon [SceneBridgeApi] over CloudStream core.
 */
class SceneBridgeImpl(
    private val activity: Activity,
    private val launchPlayer: (Intent, (Result<PlaybackResult>) -> Unit) -> Unit,
) : SceneBridgeApi {

    companion object {
        const val BRIDGE_VERSION = 1L
        private const val HOME_TIMEOUT_MS = 30_000L
        private const val SEARCH_TIMEOUT_MS = 30_000L
        private const val DETAIL_TIMEOUT_MS = 20_000L
        private const val SOURCES_TIMEOUT_MS = 45_000L
    }

    private val loadedDetails = mutableMapOf<String, LoadResponse>()

    override suspend fun getCoreInfo(): CoreInfo = runBridge {
        SceneStartupState.readyDeferred.await()
        val pluginCount = runCatching {
            PluginManager.getPluginsOnline().size + PluginManager.getPluginsLocal().size
        }.getOrElse { APIHolder.allProviders.size }
        CoreInfo(
            coreVersion = BuildConfig.VERSION_NAME,
            pluginCount = pluginCount.toLong(),
            bridgeVersion = BRIDGE_VERSION,
        )
    }

    override suspend fun listProviders(): List<ProviderInfo> = runBridge {
        SceneStartupState.readyDeferred.await()
        var providers = APIHolder.allProviders.toList()
        if (providers.isEmpty()) {
            // Retry auto-install + plugin loading if startup hit a transient network issue
            runCatching { SceneStartupState.retryPreinstall?.invoke() }
            providers = APIHolder.allProviders.toList()
        }
        if (providers.isEmpty()) {
            val onlinePlugins = runCatching { PluginManager.getPluginsOnline().map { it.internalName } }
                .getOrDefault(emptyList())
            val detail = com.lagradost.cloudstream3.scene.SceneStartupState.lastStartupError
                ?: if (onlinePlugins.isEmpty()) {
                    "No extension installed (0 plugins in PluginManager)"
                } else {
                    "Extensions installed ($onlinePlugins) but 0 providers registered"
                }
            throw BridgeException(
                code = "noExtensions",
                message = detail,
            )
        }
        providers.map { api ->
            ProviderInfo(
                id = api.name,
                name = api.name,
                lang = api.lang,
                supportedTypes = api.supportedTypes.map(::mapTvType),
                hasMainPage = api.hasMainPage,
                hasQuickSearch = api.hasQuickSearch,
            )
        }
    }

    override suspend fun getHomeSections(providerId: String, page: Long): HomePageResult =
        runBridge {
            val api = requireProvider(providerId)
            if (!api.hasMainPage || api.mainPage.isEmpty()) {
                throw BridgeException("notFound", "No home feed available.")
            }
            val pageNum = page.toInt().coerceAtLeast(1)
            var firstError: Throwable? = null
            val responses = if (api.sequentialMainPage) {
                api.mainPage.map { pageData ->
                    val req = MainPageRequest(pageData.name, pageData.data, pageData.horizontalImages)
                    try {
                        withTimeout(HOME_TIMEOUT_MS) { api.getMainPage(pageNum, req) }
                    } catch (err: Throwable) {
                        android.util.Log.e("SceneBridge", "getMainPage failed for ${api.name} (${pageData.name})", err)
                        if (firstError == null) firstError = err
                        null
                    }
                }
            } else {
                coroutineScope {
                    api.mainPage.map { pageData ->
                        async {
                            val req = MainPageRequest(
                                pageData.name,
                                pageData.data,
                                pageData.horizontalImages,
                            )
                            try {
                                withTimeout(HOME_TIMEOUT_MS) { api.getMainPage(pageNum, req) }
                            } catch (err: Throwable) {
                                android.util.Log.e("SceneBridge", "getMainPage failed for ${api.name} (${pageData.name})", err)
                                if (firstError == null) firstError = err
                                null
                            }
                        }
                    }.awaitAll()
                }
            }

            val collectedSections = mutableListOf<HomeSection>()
            var anyHasNext = false
            for (response in responses) {
                if (response != null) {
                    collectedSections.addAll(response.items.map { mapHomeSection(api.name, it) })
                    if (response.hasNext) anyHasNext = true
                }
            }
            if (collectedSections.isEmpty()) {
                val reason = firstError?.let { "${it::class.java.simpleName}: ${it.message}" }
                    ?: "Empty response from ${api.mainPage.size} feeds"
                throw BridgeException("providerDown", "getMainPage failed ($reason)")
            }

            HomePageResult(
                sections = collectedSections,
                hasNext = anyHasNext,
            )
        }

    override suspend fun search(query: String, providerId: String?): List<MediaItem> =
        runBridge {
            val providers = if (providerId != null) {
                listOf(requireProvider(providerId))
            } else {
                APIHolder.allProviders.toList()
            }
            if (providers.isEmpty()) {
                throw BridgeException(
                    code = "noExtensions",
                    message = "No CloudStream extensions installed.",
                )
            }

            // Isolate per-provider failures so one dead provider does not break search.
            withTimeout(SEARCH_TIMEOUT_MS) {
                coroutineScope {
                    providers.map { api ->
                        async {
                            runCatching {
                                api.search(query).orEmpty().map { mapSearchResponse(api.name, it) }
                            }.getOrDefault(emptyList())
                        }
                    }.awaitAll().flatten()
                }
            }
        }

    override suspend fun loadDetail(mediaId: String): MediaDetail = runBridge {
        val (providerId, url) = decodeId(mediaId)
        val api = requireProvider(providerId)
        val loaded = withTimeout(DETAIL_TIMEOUT_MS) {
            api.load(url)
        } ?: throw BridgeException("notFound", "Title could not be loaded from $providerId.")

        synchronized(loadedDetails) {
            loadedDetails[mediaId] = loaded
        }
        mapLoadResponse(mediaId, api.name, loaded)
    }

    override suspend fun loadSources(
        mediaId: String,
        episodeId: String?,
    ): List<StreamSource> = runBridge {
        val (providerId, _) = decodeId(mediaId)
        val api = requireProvider(providerId)
        val detail = synchronized(loadedDetails) { loadedDetails[mediaId] }
            ?: throw BridgeException("notFound", "Load title details before requesting sources.")

        val dataUrl = resolveDataUrl(detail, episodeId)
            ?: throw BridgeException("noSources", "No playable episode or stream data found.")

        val collectedLinks = mutableListOf<ExtractorLink>()
        val collectedSubs = mutableListOf<SubtitleData>()

        val ok = withTimeout(SOURCES_TIMEOUT_MS) {
            api.loadLinks(
                data = dataUrl,
                isCasting = false,
                subtitleCallback = { sub ->
                    synchronized(collectedSubs) {
                        collectedSubs.add(PlayerSubtitleHelper.getSubtitleData(sub))
                    }
                },
                callback = { link ->
                    synchronized(collectedLinks) {
                        collectedLinks.add(link)
                    }
                },
            )
        }

        if (!ok || collectedLinks.isEmpty()) {
            throw BridgeException("noSources", "No stream sources returned by $providerId.")
        }

        val bundleKey = cacheKey(mediaId, episodeId)
        SceneSourceCache.bundles[bundleKey] = CachedSourceBundle(
            mediaId = mediaId,
            episodeId = episodeId,
            links = collectedLinks.toList(),
            subtitles = collectedSubs.toList(),
            detail = detail,
        )

        collectedLinks.mapIndexed { idx, link ->
            StreamSource(
                id = "$bundleKey#$idx",
                name = link.name.ifBlank { link.source },
                quality = Qualities.getStringByInt(link.quality).takeIf { it.isNotBlank() },
                language = detectSourceLanguage(link.name, link.source),
                sizeLabel = null,
                isDownloadable = !link.isM3u8 && !link.isDash,
            )
        }
    }

    private fun detectSourceLanguage(name: String, source: String): String {
        val text = "$name $source".lowercase()
        val hindiRegex = Regex("""\b(hindi|hin)\b|dual[\s_-]*audio|\bdual\b""")
        if (hindiRegex.containsMatchIn(text)) return "Hindi"
        val engRegex = Regex("""\b(english|eng)\b""")
        if (engRegex.containsMatchIn(text)) return "English"
        return "Other"
    }

    override suspend fun play(
        mediaId: String,
        episodeId: String?,
        sourceId: String?,
        resumePositionMs: Long?,
    ): PlaybackResult {
        val bundleKey = cacheKey(mediaId, episodeId)
        val bundle = SceneSourceCache.bundles[bundleKey]
        if (bundle == null || bundle.links.isEmpty()) {
            throw FlutterError("noSources", "Load sources before starting playback.", null)
        }

        val selectedIndex = sourceId
            ?.substringAfterLast('#', "0")
            ?.toIntOrNull()
            ?.coerceIn(0, bundle.links.lastIndex)
            ?: 0

        val intent = Intent(activity, ScenePlayerActivity::class.java).apply {
            putExtra(ScenePlayerActivity.EXTRA_CACHE_KEY, bundleKey)
            putExtra(ScenePlayerActivity.EXTRA_SELECTED_INDEX, selectedIndex)
            putExtra(ScenePlayerActivity.EXTRA_MEDIA_ID, mediaId)
            putExtra(ScenePlayerActivity.EXTRA_EPISODE_ID, episodeId)
            putExtra(ScenePlayerActivity.EXTRA_RESUME_POSITION_MS, resumePositionMs ?: 0L)
        }

        return suspendCancellableCoroutine { cont ->
            activity.runOnUiThread {
                launchPlayer(intent) { res ->
                    if (!cont.isActive) return@launchPlayer
                    res.onSuccess { cont.resume(it) }
                        .onFailure { cont.resumeWithException(it) }
                }
            }
        }
    }

    override suspend fun listRepositories(): List<RepoInfo> = runBridge {
        RepositoryManager.getRepositories().map { repo ->
            RepoInfo(
                name = repo.name,
                url = repo.url,
                iconUrl = repo.iconUrl,
            )
        }
    }

    override suspend fun addRepository(url: String, name: String?): List<RepoInfo> = runBridge {
        val trimmedUrl = url.trim()
        val parsed = RepositoryManager.parseRepository(trimmedUrl)
            ?: throw BridgeException("notFound", "Could not load repository from $trimmedUrl.")
        val repoName = name?.takeIf { it.isNotBlank() } ?: parsed.name
        RepositoryManager.addRepository(
            RepositoryData(
                iconUrl = parsed.iconUrl,
                name = repoName,
                url = trimmedUrl,
                description = parsed.description,
            ),
        )
        RepositoryManager.getRepositories().map { repo ->
            RepoInfo(name = repo.name, url = repo.url, iconUrl = repo.iconUrl)
        }
    }

    override suspend fun removeRepository(url: String) = runBridge {
        val repo = RepositoryManager.getRepositories().firstOrNull { it.url == url }
            ?: return@runBridge
        RepositoryManager.removeRepository(activity.applicationContext, repo)
    }

    override suspend fun listRepoPlugins(repoUrl: String): List<ExtensionPluginInfo> = runBridge {
        val repo = RepositoryManager.getRepositories().firstOrNull { it.url == repoUrl }
            ?: RepositoryData("Repository", repoUrl)
        val installedNames = PluginManager.getPluginsOnline()
            .map { it.internalName }
            .toSet()

        val plugins = RepositoryManager.getRepoPlugins(repo).orEmpty()
        plugins.map { wrapper ->
            val p = wrapper.plugin
            ExtensionPluginInfo(
                name = p.name,
                internalName = p.internalName,
                repoUrl = wrapper.repositoryData.url.ifBlank { repoUrl },
                pluginUrl = p.url,
                description = p.description,
                iconUrl = p.iconUrl,
                language = p.language,
                fileHash = p.fileHash,
                version = p.version.toLong(),
                isInstalled = installedNames.contains(p.internalName),
            )
        }
    }

    override suspend fun installPlugin(
        repoUrl: String,
        internalName: String,
        pluginUrl: String,
        fileHash: String?,
    ): Boolean = runBridge {
        val ok = PluginManager.downloadPlugin(
            activity = activity,
            pluginUrl = pluginUrl,
            pluginHash = fileHash,
            internalName = internalName,
            repositoryUrl = repoUrl,
            loadPlugin = true,
        )
        if (ok) {
            APIHolder.initAll()
        }
        ok
    }

    override suspend fun uninstallPlugin(internalName: String): Boolean = runBridge {
        val plugin = PluginManager.getPluginsOnline()
            .firstOrNull { it.internalName == internalName }
            ?: return@runBridge false
        val deleted = PluginManager.deletePlugin(File(plugin.filePath))
        if (deleted) {
            APIHolder.initAll()
        }
        deleted
    }

    override suspend fun readCache(key: String): String? = runBridge {
        activity.getSharedPreferences("scene_catalogue_cache", Context.MODE_PRIVATE)
            .getString(key, null)
    }

    override suspend fun writeCache(key: String, value: String) = runBridge {
        activity.getSharedPreferences("scene_catalogue_cache", Context.MODE_PRIVATE)
            .edit()
            .putString(key, value)
            .apply()
    }

    private fun requireProvider(providerId: String): MainAPI {
        if (APIHolder.allProviders.isEmpty()) {
            throw BridgeException("noExtensions", "No CloudStream extensions installed.")
        }
        return APIHolder.getApiFromNameNull(providerId)
            ?: throw BridgeException("notFound", "Provider '$providerId' is not installed or disabled.")
    }

    private fun mapHomeSection(providerId: String, list: HomePageList): HomeSection =
        HomeSection(
            providerId = providerId,
            name = list.name,
            items = list.list.map { mapSearchResponse(providerId, it) },
            horizontalImages = list.isHorizontalImages,
        )

    private fun mapSearchResponse(providerId: String, item: SearchResponse): MediaItem =
        MediaItem(
            id = encodeId(providerId, item.url),
            providerId = providerId,
            title = item.name.trim().replace(Regex("\\s+"), " "),
            posterUrl = item.posterUrl,
            posterHeaders = item.posterHeaders,
            year = null,
            type = mapTvType(item.type),
            quality = item.quality?.name,
            score = item.score?.toDouble(10),
        )

    private fun mapLoadResponse(
        mediaId: String,
        providerId: String,
        load: LoadResponse,
    ): MediaDetail {
        val baseItem = MediaItem(
            id = mediaId,
            providerId = providerId,
            title = load.name.trim().replace(Regex("\\s+"), " "),
            posterUrl = load.posterUrl,
            posterHeaders = load.posterHeaders,
            year = load.year?.toLong(),
            type = mapTvType(load.type),
            quality = null,
            score = load.score?.toDouble(10),
        )

        val seasons = when (load) {
            is TvSeriesLoadResponse -> {
                load.episodes.groupBy { it.season ?: 1 }
                    .toSortedMap()
                    .map { (seasonNum, eps) ->
                        Season(
                            number = seasonNum.toLong(),
                            episodes = eps.mapIndexed { idx, ep ->
                                Episode(
                                    id = encodeId(providerId, ep.data),
                                    season = (ep.season ?: seasonNum).toLong(),
                                    number = (ep.episode ?: (idx + 1)).toLong(),
                                    title = ep.name,
                                    posterUrl = ep.posterUrl,
                                    plot = ep.description,
                                    runtimeMin = ep.runTime?.toLong(),
                                )
                            },
                        )
                    }
            }
            is AnimeLoadResponse -> {
                val eps = load.episodes.values.flatten()
                if (eps.isEmpty()) emptyList()
                else listOf(
                    Season(
                        number = 1L,
                        episodes = eps.mapIndexed { idx, ep ->
                            Episode(
                                id = encodeId(providerId, ep.data),
                                season = (ep.season ?: 1).toLong(),
                                number = (ep.episode ?: (idx + 1)).toLong(),
                                title = ep.name,
                                posterUrl = ep.posterUrl,
                                plot = ep.description,
                                runtimeMin = ep.runTime?.toLong(),
                            )
                        },
                    ),
                )
            }
            else -> emptyList()
        }

        return MediaDetail(
            item = baseItem,
            backdropUrl = load.backgroundPosterUrl,
            logoUrl = load.logoUrl,
            plot = load.plot,
            durationMin = load.duration?.toLong(),
            tags = load.tags.orEmpty(),
            contentRating = load.contentRating,
            comingSoon = load.comingSoon,
            actors = load.actors.orEmpty().map { actorData ->
                Actor(
                    name = actorData.actor.name,
                    imageUrl = actorData.actor.image,
                    role = actorData.roleString ?: actorData.role?.name,
                )
            },
            trailerUrls = load.trailers.map { it.extractorUrl },
            recommendations = load.recommendations.orEmpty().map { mapSearchResponse(providerId, it) },
            seasons = seasons,
        )
    }

    private fun resolveDataUrl(detail: LoadResponse, episodeId: String?): String? {
        if (episodeId != null) {
            return decodeId(episodeId).second
        }
        return when (detail) {
            is MovieLoadResponse -> detail.dataUrl
            is TvSeriesLoadResponse -> detail.episodes.firstOrNull()?.data
            is AnimeLoadResponse -> detail.episodes.values.flatten().firstOrNull()?.data
            else -> detail.url
        }
    }

    private fun mapTvType(type: TvType?): MediaType =
        when (type) {
            TvType.Movie, TvType.AnimeMovie -> MediaType.MOVIE
            TvType.TvSeries, TvType.AsianDrama, TvType.Documentary -> MediaType.TV
            TvType.Anime, TvType.OVA -> MediaType.ANIME
            TvType.Live -> MediaType.LIVE
            else -> MediaType.OTHER
        }

    private fun encodeId(providerId: String, url: String): String {
        val raw = "$providerId\n$url".toByteArray(StandardCharsets.UTF_8)
        return Base64.encodeToString(raw, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
    }

    private fun decodeId(id: String): Pair<String, String> {
        val decoded = String(
            Base64.decode(id, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING),
            StandardCharsets.UTF_8,
        )
        val sep = decoded.indexOf('\n')
        if (sep <= 0) throw BridgeException("notFound", "Malformed media identifier.")
        return decoded.substring(0, sep) to decoded.substring(sep + 1)
    }

    private fun cacheKey(mediaId: String, episodeId: String?): String =
        if (episodeId == null) mediaId else "$mediaId::$episodeId"

    private suspend fun <T> runBridge(block: suspend () -> T): T =
        withContext(Dispatchers.IO) {
            try {
                block()
            } catch (e: BridgeException) {
                throw FlutterError(e.code, e.message, null)
            } catch (e: TimeoutCancellationException) {
                throw FlutterError("timeout", "Provider timed out.", e.message)
            } catch (e: CancellationException) {
                throw FlutterError("cancelled", "Request was cancelled.", null)
            } catch (e: Throwable) {
                throw FlutterError("unknown", e.message ?: "Unexpected core error", null)
            }
        }

    private class BridgeException(val code: String, override val message: String) : Exception(message)
}
