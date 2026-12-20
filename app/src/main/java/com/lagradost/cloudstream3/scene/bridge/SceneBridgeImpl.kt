package com.lagradost.cloudstream3.scene.bridge

import android.app.Activity
import android.content.Intent
import android.util.Base64
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.BuildConfig
import com.lagradost.cloudstream3.HomePageList
import com.lagradost.cloudstream3.LoadResponse
import com.lagradost.cloudstream3.MainActivity
import com.lagradost.cloudstream3.MainAPI
import com.lagradost.cloudstream3.MovieLoadResponse
import com.lagradost.cloudstream3.SearchResponse
import com.lagradost.cloudstream3.TvSeriesLoadResponse
import com.lagradost.cloudstream3.TvType
import com.lagradost.cloudstream3.AnimeLoadResponse
import com.lagradost.cloudstream3.plugins.PluginManager
import com.lagradost.cloudstream3.scene.CachedSourceBundle
import com.lagradost.cloudstream3.scene.ScenePlayerActivity
import com.lagradost.cloudstream3.scene.SceneSourceCache
import com.lagradost.cloudstream3.ui.player.PlayerSubtitleHelper
import com.lagradost.cloudstream3.ui.player.SubtitleData
import com.lagradost.cloudstream3.utils.ExtractorLink
import com.lagradost.cloudstream3.utils.Qualities
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeout
import java.nio.charset.StandardCharsets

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

    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private val loadedDetails = mutableMapOf<String, LoadResponse>()

    override fun getCoreInfo(callback: (Result<CoreInfo>) -> Unit) {
        scope.launch {
            runBridge(callback) {
                val pluginCount = runCatching {
                    PluginManager.getPluginsOnline().size + PluginManager.getPluginsLocal().size
                }.getOrElse { APIHolder.allProviders.size }
                CoreInfo(
                    coreVersion = BuildConfig.VERSION_NAME,
                    pluginCount = pluginCount.toLong(),
                    bridgeVersion = BRIDGE_VERSION,
                )
            }
        }
    }

    override fun listProviders(callback: (Result<List<ProviderInfo>>) -> Unit) {
        scope.launch {
            runBridge(callback) {
                val providers = APIHolder.allProviders.toList()
                if (providers.isEmpty()) {
                    throw BridgeException(
                        code = "noExtensions",
                        message = "No CloudStream extensions installed. Install an extension to browse and stream.",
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
        }
    }

    override fun getHomeSections(
        providerId: String,
        page: Long,
        callback: (Result<HomePageResult>) -> Unit,
    ) {
        scope.launch {
            runBridge(callback) {
                val api = requireProvider(providerId)
                if (!api.hasMainPage || api.mainPage.isEmpty()) {
                    throw BridgeException("notFound", "$providerId does not expose a home feed.")
                }
                val response = withTimeout(HOME_TIMEOUT_MS) {
                    api.getMainPage(page.toInt().coerceAtLeast(1), api.mainPage.first())
                } ?: throw BridgeException("providerDown", "$providerId returned no home sections.")

                HomePageResult(
                    sections = response.items.map { section -> mapHomeSection(api.name, section) },
                    hasNext = response.hasNext,
                )
            }
        }
    }

    override fun search(
        query: String,
        providerId: String?,
        callback: (Result<List<MediaItem>>) -> Unit,
    ) {
        scope.launch {
            runBridge(callback) {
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
                val results = withTimeout(SEARCH_TIMEOUT_MS) {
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
                results
            }
        }
    }

    override fun loadDetail(
        mediaId: String,
        callback: (Result<MediaDetail>) -> Unit,
    ) {
        scope.launch {
            runBridge(callback) {
                val (providerId, url) = decodeId(mediaId)
                val api = requireProvider(providerId)
                val loaded = withTimeout(DETAIL_TIMEOUT_MS) {
                    api.load(url)
                } ?: throw BridgeException("notFound", "Title could not be loaded from $providerId.")

                loadedDetails[mediaId] = loaded
                mapLoadResponse(mediaId, api.name, loaded)
            }
        }
    }

    override fun loadSources(
        mediaId: String,
        episodeId: String?,
        callback: (Result<List<StreamSource>>) -> Unit,
    ) {
        scope.launch {
            runBridge(callback) {
                val (providerId, _) = decodeId(mediaId)
                val api = requireProvider(providerId)
                val detail = loadedDetails[mediaId]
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
                )

                collectedLinks.mapIndexed { idx, link ->
                    StreamSource(
                        id = "$bundleKey#$idx",
                        name = link.name.ifBlank { link.source },
                        quality = Qualities.getStringByInt(link.quality).takeIf { it.isNotBlank() },
                        language = null,
                        sizeLabel = null,
                        isDownloadable = !link.isM3u8 && !link.isDash,
                    )
                }
            }
        }
    }

    override fun play(
        mediaId: String,
        episodeId: String?,
        sourceId: String?,
        resumePositionMs: Long?,
        callback: (Result<PlaybackResult>) -> Unit,
    ) {
        val bundleKey = cacheKey(mediaId, episodeId)
        val bundle = SceneSourceCache.bundles[bundleKey]
        if (bundle == null || bundle.links.isEmpty()) {
            callback(
                Result.failure(
                    FlutterError("noSources", "Load sources before starting playback.", null),
                ),
            )
            return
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
        }
        launchPlayer(intent, callback)
    }

    override fun openLegacyExtensions(callback: (Result<Unit>) -> Unit) {
        activity.runOnUiThread {
            runCatching {
                activity.startActivity(Intent(activity, MainActivity::class.java))
            }.onSuccess {
                callback(Result.success(Unit))
            }.onFailure { err ->
                callback(Result.failure(FlutterError("unknown", err.message ?: "Unable to open CloudStream", null)))
            }
        }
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

    private suspend fun <T> runBridge(
        callback: (Result<T>) -> Unit,
        block: suspend () -> T,
    ) {
        try {
            val result = block()
            callback(Result.success(result))
        } catch (e: BridgeException) {
            callback(Result.failure(FlutterError(e.code, e.message, null)))
        } catch (e: TimeoutCancellationException) {
            callback(Result.failure(FlutterError("timeout", "Provider timed out.", e.message)))
        } catch (e: CancellationException) {
            callback(Result.failure(FlutterError("cancelled", "Request was cancelled.", null)))
        } catch (e: Throwable) {
            callback(Result.failure(FlutterError("unknown", e.message ?: "Unexpected core error", null)))
        }
    }

    private class BridgeException(val code: String, override val message: String) : Exception(message)
}
