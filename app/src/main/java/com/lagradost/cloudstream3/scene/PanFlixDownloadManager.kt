package com.lagradost.cloudstream3.scene

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Base64
import androidx.core.app.NotificationCompat
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.AnimeLoadResponse
import com.lagradost.cloudstream3.Episode
import com.lagradost.cloudstream3.MovieLoadResponse
import com.lagradost.cloudstream3.R
import com.lagradost.cloudstream3.TvSeriesLoadResponse
import com.lagradost.cloudstream3.ui.player.ExtractorUri
import com.lagradost.cloudstream3.utils.ExtractorLink
import com.lagradost.cloudstream3.utils.ExtractorLinkType
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

object PanFlixDownloadManager {
    private const val PREFS = "panflix_downloads_meta"
    private const val KEY_ITEMS = "items_json"
    private const val CHANNEL_ID = "panflix_downloads"
    private const val FOLDER = "panflix_downloads"
    private const val MAX_CONCURRENT_DOWNLOADS = 2

    private val metaLock = Any()
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private val downloadSemaphore = Semaphore(MAX_CONCURRENT_DOWNLOADS)
    private val jobs = ConcurrentHashMap<String, Job>()
    private val pausedFlags = ConcurrentHashMap<String, Boolean>()
    private val cancelledFlags = ConcurrentHashMap<String, Boolean>()

    private val httpClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(25, TimeUnit.SECONDS)
            .readTimeout(60, TimeUnit.SECONDS)
            .followRedirects(true)
            .build()
    }

    private fun downloadsDir(context: Context): File =
        File(context.filesDir, FOLDER).apply { if (!exists()) mkdirs() }

    private fun stableId(mediaId: String, episodeId: String?): String {
        val raw = "$mediaId::${episodeId.orEmpty()}".toByteArray(StandardCharsets.UTF_8)
        val digest = MessageDigest.getInstance("SHA-256").digest(raw)
        return buildString(16) {
            for (i in 0 until 8) {
                append(String.format("%02x", digest[i]))
            }
        }
    }

    private fun decodeBridgeId(id: String): Pair<String, String>? {
        if (id.isBlank()) return null
        // Support legacy "provider::url" format too.
        if (id.contains("::")) {
            val parts = id.split("::", limit = 2)
            if (parts.size == 2 && parts[0].isNotBlank() && parts[1].isNotBlank()) {
                return parts[0] to parts[1]
            }
        }
        return runCatching {
            val decoded = String(
                Base64.decode(id, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING),
                StandardCharsets.UTF_8,
            )
            val sep = decoded.indexOf('\n')
            if (sep <= 0) null else decoded.substring(0, sep) to decoded.substring(sep + 1)
        }.getOrNull()
    }

    private fun loadItemsLocked(context: Context): MutableList<JSONObject> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_ITEMS, "[]") ?: "[]"
        val arr = runCatching { JSONArray(raw) }.getOrNull() ?: JSONArray()
        val list = mutableListOf<JSONObject>()
        for (i in 0 until arr.length()) {
            arr.optJSONObject(i)?.let { list.add(it) }
        }
        return list
    }

    private fun saveItemsLocked(context: Context, items: List<JSONObject>) {
        val arr = JSONArray()
        items.forEach { arr.put(it) }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ITEMS, arr.toString())
            .apply()
    }

    private fun mutateItems(context: Context, block: (MutableList<JSONObject>) -> Unit) {
        synchronized(metaLock) {
            val items = loadItemsLocked(context)
            block(items)
            saveItemsLocked(context, items)
        }
    }

    private fun findItem(context: Context, id: String): JSONObject? =
        synchronized(metaLock) {
            loadItemsLocked(context).firstOrNull { it.optString("id") == id }?.let {
                JSONObject(it.toString())
            }
        }

    private fun upsertItem(context: Context, obj: JSONObject) {
        val id = obj.optString("id")
        mutateItems(context) { items ->
            val idx = items.indexOfFirst { it.optString("id") == id }
            if (idx >= 0) items[idx] = obj else items.add(0, obj)
        }
    }

    fun listDownloads(context: Context): List<Map<String, Any?>> {
        val items = synchronized(metaLock) { loadItemsLocked(context) }
        return items.map { obj ->
            val filePath = obj.optString("filePath")
            val file = if (filePath.isNotBlank()) File(filePath) else null
            val actualBytes = if (file != null && file.exists()) {
                file.length()
            } else {
                obj.optLong("downloadedBytes", 0L)
            }
            mapOf(
                "id" to obj.optString("id"),
                "mediaId" to obj.optString("mediaId"),
                "episodeId" to obj.optString("episodeId").takeIf { it.isNotBlank() },
                "title" to obj.optString("title"),
                "subtitle" to obj.optString("subtitle"),
                "posterUrl" to obj.optString("posterUrl").takeIf { it.isNotBlank() },
                "status" to obj.optString("status", "queued"),
                "downloadedBytes" to actualBytes,
                "totalBytes" to obj.optLong("totalBytes", 0L),
                "progress" to obj.optDouble("progress", 0.0),
                "filePath" to filePath,
                "error" to obj.optString("error").takeIf { it.isNotBlank() },
                "resumePositionMs" to obj.optLong("resumePositionMs", 0L),
            )
        }
    }

    fun startDownload(
        context: Context,
        mediaId: String,
        episodeId: String?,
        title: String,
        subtitle: String,
        posterUrl: String?,
    ): String {
        val appCtx = context.applicationContext
        val id = stableId(mediaId, episodeId)
        val file = File(downloadsDir(appCtx), "pf_$id.mp4")
        pausedFlags[id] = false
        cancelledFlags[id] = false

        val existing = findItem(appCtx, id)
        val initial = (existing ?: JSONObject()).apply {
            put("id", id)
            put("mediaId", mediaId)
            put("episodeId", episodeId ?: "")
            put("title", title)
            put("subtitle", subtitle)
            put("posterUrl", posterUrl ?: "")
            put("status", "downloading")
            put("downloadedBytes", if (file.exists()) file.length() else 0L)
            put("filePath", file.absolutePath)
            put("error", "")
            if (!has("totalBytes")) put("totalBytes", 0L)
            if (!has("progress")) put("progress", 0.0)
            if (!has("resumePositionMs")) put("resumePositionMs", 0L)
        }
        upsertItem(appCtx, initial)
        launchDownloadJob(appCtx, id, mediaId, episodeId, title, subtitle, file)
        return id
    }

    fun pauseDownload(context: Context, id: String) {
        pausedFlags[id] = true
        jobs.remove(id)?.cancel()
        mutateItems(context) { items ->
            val item = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
            item.put("status", "paused")
        }
        cancelNotification(context, id)
    }

    fun resumeDownload(context: Context, id: String) {
        val item = findItem(context, id) ?: return
        val mediaId = item.optString("mediaId")
        val episodeId = item.optString("episodeId").takeIf { it.isNotBlank() }
        val title = item.optString("title")
        val subtitle = item.optString("subtitle")
        val file = File(item.optString("filePath"))
        pausedFlags[id] = false
        cancelledFlags[id] = false
        mutateItems(context) { items ->
            val target = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
            target.put("status", "downloading")
            target.put("error", "")
        }
        launchDownloadJob(context.applicationContext, id, mediaId, episodeId, title, subtitle, file)
    }

    fun cancelDownload(context: Context, id: String) {
        cancelledFlags[id] = true
        jobs.remove(id)?.cancel()
        deleteDownload(context, id)
        cancelNotification(context, id)
    }

    fun deleteDownload(context: Context, id: String): Boolean {
        jobs.remove(id)?.cancel()
        var pathToDelete = ""
        mutateItems(context) { items ->
            val item = items.firstOrNull { it.optString("id") == id }
            if (item != null) {
                pathToDelete = item.optString("filePath")
                items.removeAll { it.optString("id") == id }
            }
        }
        if (pathToDelete.isNotBlank()) {
            runCatching { File(pathToDelete).delete() }
        }
        cancelNotification(context, id)
        return true
    }

    fun updateResumePosition(context: Context, mediaId: String, episodeId: String?, posMs: Long) {
        val id = stableId(mediaId, episodeId)
        mutateItems(context) { items ->
            val item = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
            item.put("resumePositionMs", posMs)
        }
    }

    fun launchOfflinePlayer(
        activity: SceneFlutterActivity,
        id: String,
        launchPlayer: (Intent, (Result<com.lagradost.cloudstream3.scene.bridge.PlaybackResult>) -> Unit) -> Unit,
        onResult: (Result<com.lagradost.cloudstream3.scene.bridge.PlaybackResult>) -> Unit,
    ) {
        val item = findItem(activity, id)
        val filePath = item?.optString("filePath").orEmpty()
        val file = File(filePath)
        if (item == null || !file.exists() || file.length() < 1024L) {
            onResult(Result.failure(IllegalStateException("Downloaded file is missing or invalid")))
            return
        }
        val title = item.optString("title", "Offline Video")
        val mediaId = item.optString("mediaId", id)
        val episodeId = item.optString("episodeId").takeIf { it.isNotBlank() }
        val resumeMs = item.optLong("resumePositionMs", 0L)

        scope.launch {
            val localUri = ExtractorUri(
                uri = Uri.fromFile(file),
                name = title,
            )
            val cacheKey = "offline_${id}_${System.currentTimeMillis()}"
            SceneSourceCache.bundles[cacheKey] = CachedSourceBundle(
                mediaId = mediaId,
                episodeId = episodeId,
                links = emptyList(),
                subtitles = emptyList(),
                detail = null,
                uris = listOf(localUri),
            )
            val intent = Intent(activity, ScenePlayerActivity::class.java).apply {
                putExtra(ScenePlayerActivity.EXTRA_CACHE_KEY, cacheKey)
                putExtra(ScenePlayerActivity.EXTRA_SELECTED_INDEX, 0)
                putExtra(ScenePlayerActivity.EXTRA_MEDIA_ID, mediaId)
                if (episodeId != null) putExtra(ScenePlayerActivity.EXTRA_EPISODE_ID, episodeId)
                if (resumeMs > 0L) putExtra(ScenePlayerActivity.EXTRA_RESUME_POSITION_MS, resumeMs)
            }
            activity.runOnUiThread {
                launchPlayer(intent) { res ->
                    SceneSourceCache.bundles.remove(cacheKey)
                    res.onSuccess { playback ->
                        updateResumePosition(activity, mediaId, episodeId, playback.positionMs)
                    }
                    onResult(res)
                }
            }
        }
    }

    private data class SavedSource(
        val url: String,
        val referer: String,
        val headers: Map<String, String>,
    )

    private fun readSavedSource(context: Context, id: String): SavedSource? {
        val item = findItem(context, id) ?: return null
        val url = item.optString("sourceUrl")
        if (url.isBlank()) return null
        val referer = item.optString("sourceReferer")
        val headersJson = item.optJSONObject("sourceHeaders")
        val headers = mutableMapOf<String, String>()
        if (headersJson != null) {
            headersJson.keys().forEach { k ->
                headers[k] = headersJson.optString(k)
            }
        }
        return SavedSource(url = url, referer = referer, headers = headers)
    }

    private fun writeSavedSource(context: Context, id: String, source: SavedSource) {
        mutateItems(context) { items ->
            val item = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
            item.put("sourceUrl", source.url)
            item.put("sourceReferer", source.referer)
            val headersObj = JSONObject()
            source.headers.forEach { (k, v) -> headersObj.put(k, v) }
            item.put("sourceHeaders", headersObj)
        }
    }

    private fun clearSavedSource(context: Context, id: String) {
        mutateItems(context) { items ->
            val item = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
            item.remove("sourceUrl")
            item.remove("sourceReferer")
            item.remove("sourceHeaders")
        }
    }

    private fun launchDownloadJob(
        context: Context,
        id: String,
        mediaId: String,
        episodeId: String?,
        title: String,
        subtitle: String,
        file: File,
    ) {
        jobs.remove(id)?.cancel()
        val job = scope.launch {
            try {
                downloadSemaphore.withPermit {
                    if (pausedFlags[id] == true || cancelledFlags[id] == true) return@withPermit
                    currentCoroutineContext().ensureActive()
                    notifyProgress(context, id, title, 0, indeterminate = true)

                    // Reuse the exact source URL on resume to avoid appending bytes from a different mirror.
                    val existingBytesBeforeResolve = if (file.exists()) file.length() else 0L
                    var source = if (existingBytesBeforeResolve > 0L) {
                        readSavedSource(context, id)
                    } else {
                        null
                    }
                    if (source == null) {
                        if (existingBytesBeforeResolve > 0L) {
                            // No saved source metadata -> start fresh instead of corrupting the partial file.
                            runCatching { file.delete() }
                        }
                        val link = resolveBestDownloadLink(mediaId, episodeId, title, subtitle)
                            ?: throw IllegalStateException("No direct MP4/MKV download link found")
                        source = SavedSource(
                            url = link.url,
                            referer = link.referer,
                            headers = link.headers,
                        )
                        writeSavedSource(context, id, source)
                    }

                    currentCoroutineContext().ensureActive()
                    executeDownloadRequest(context, id, title, file, source, allowRestart = true)
                }
            } catch (ce: CancellationException) {
                throw ce
            } catch (t: Throwable) {
                if (pausedFlags[id] == true || cancelledFlags[id] == true) return@launch
                mutateItems(context) { items ->
                    val item = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
                    item.put("status", "failed")
                    item.put("error", t.message ?: "Download failed")
                }
                cancelNotification(context, id)
            } finally {
                jobs.remove(id)
            }
        }
        jobs[id] = job
    }

    private fun executeDownloadRequest(
        context: Context,
        id: String,
        title: String,
        file: File,
        source: SavedSource,
        allowRestart: Boolean,
    ) {
        val existingBytes = if (file.exists()) file.length() else 0L
        val reqBuilder = Request.Builder().url(source.url)
        if (source.referer.isNotBlank()) reqBuilder.header("Referer", source.referer)
        source.headers.forEach { (k, v) -> reqBuilder.header(k, v) }
        if (existingBytes > 0L) {
            reqBuilder.header("Range", "bytes=$existingBytes-")
        }

        httpClient.newCall(reqBuilder.build()).execute().use { resp ->
            if (resp.code == 416 && allowRestart) {
                // Range mismatch — delete partial file and retry cleanly from byte 0.
                runCatching { file.delete() }
                clearSavedSource(context, id)
                executeDownloadRequest(context, id, title, file, source, allowRestart = false)
                return
            }
            if (!resp.isSuccessful && resp.code != 206) {
                throw IllegalStateException("HTTP ${resp.code}")
            }
            val append = resp.code == 206 && existingBytes > 0L
            val body = resp.body ?: throw IllegalStateException("Empty response")
            val contentType = body.contentType()?.toString()?.lowercase().orEmpty()
            if (contentType.contains("mpegurl") || contentType.contains("text/html")) {
                throw IllegalStateException("Stream is not a direct video file ($contentType)")
            }
            val contentLen = body.contentLength()
            val totalBytes = if (contentLen > 0L) {
                if (append) existingBytes + contentLen else contentLen
            } else 0L

            var downloaded = if (append) existingBytes else 0L
            FileOutputStream(file, append).use { out ->
                val buf = ByteArray(16 * 1024)
                val stream = body.byteStream()
                var lastUpdateMs = 0L
                while (true) {
                    if (pausedFlags[id] == true || cancelledFlags[id] == true) {
                        return
                    }
                    val read = stream.read(buf)
                    if (read == -1) break
                    out.write(buf, 0, read)
                    downloaded += read
                    val now = System.currentTimeMillis()
                    if (now - lastUpdateMs > 600L) {
                        lastUpdateMs = now
                        val pct = if (totalBytes > 0L) {
                            ((downloaded * 100L) / totalBytes).toInt().coerceIn(0, 100)
                        } else 0
                        val progress = if (totalBytes > 0L) {
                            (downloaded.toDouble() / totalBytes.toDouble()).coerceIn(0.0, 1.0)
                        } else 0.0
                        updateProgress(context, id, "downloading", downloaded, totalBytes, progress)
                        notifyProgress(context, id, title, pct, indeterminate = totalBytes <= 0L)
                    }
                }
            }

            if (pausedFlags[id] == true || cancelledFlags[id] == true) return
            val finalSize = file.length()
            if (finalSize < 1024L) {
                throw IllegalStateException("Downloaded file is too small or empty")
            }
            updateProgress(context, id, "completed", finalSize, finalSize, 1.0)
            clearSavedSource(context, id)
            notifyCompleted(context, id, title)
        }
    }

    private fun isDirectDownloadable(link: ExtractorLink): Boolean {
        val lower = link.url.lowercase()
        if (lower.contains(".m3u8") || link.type == ExtractorLinkType.M3U8) return false
        return link.type == ExtractorLinkType.VIDEO ||
            lower.contains(".mp4") ||
            lower.contains(".mkv")
    }

    private fun pickBestLink(links: List<ExtractorLink>, allowHlsFallback: Boolean): ExtractorLink? {
        val direct = links.filter(::isDirectDownloadable)
        val pool = if (direct.isNotEmpty()) direct else if (allowHlsFallback) links else emptyList()
        return pool.sortedWith(
            compareBy<ExtractorLink> {
                val text = "${it.name} ${it.source}".lowercase()
                if (Regex("\\b(hindi|hin)\\b|dual[\\s_-]*audio").containsMatchIn(text)) 0 else 1
            }.thenByDescending { it.quality },
        ).firstOrNull()
    }

    private fun normalizeTitle(raw: String): String =
        raw.lowercase().replace(Regex("[^a-z0-9]+"), " ").trim()

    private fun parseSeasonAndEpisode(title: String, subtitle: String): Pair<Int?, Int?> {
        val combined = "$title $subtitle"
        val seasonMatch = Regex("\\bseason\\s*(\\d+)\\b|\\bs(\\d+)\\b", RegexOption.IGNORE_CASE)
            .find(combined)
        val epMatch = Regex("\\bepisode\\s*(\\d+)\\b|\\bep\\s*(\\d+)\\b|\\be(\\d+)\\b", RegexOption.IGNORE_CASE)
            .find(combined)
        val season = seasonMatch?.groupValues?.drop(1)?.firstOrNull { it.isNotBlank() }?.toIntOrNull()
        val ep = epMatch?.groupValues?.drop(1)?.firstOrNull { it.isNotBlank() }?.toIntOrNull()
        return season to ep
    }

    private fun matchEpisodeData(episodes: List<Episode>, targetSeason: Int?, targetEpisode: Int?): String? {
        if (targetEpisode == null) return episodes.firstOrNull()?.data
        if (targetSeason != null) {
            episodes.firstOrNull { it.season == targetSeason && it.episode == targetEpisode }
                ?.data?.let { return it }
        }
        return episodes.firstOrNull { it.episode == targetEpisode }?.data
    }

    private suspend fun resolveBestDownloadLink(
        mediaId: String,
        episodeId: String?,
        title: String,
        subtitle: String,
    ): ExtractorLink? {
        val primaryLinks = mutableListOf<ExtractorLink>()
        val decodedMedia = decodeBridgeId(mediaId)
        val decodedEpisode = episodeId?.takeIf { it.isNotBlank() }?.let { decodeBridgeId(it) }
        val primaryApiName = decodedMedia?.first

        var targetSeason: Int? = null
        var targetEpisode: Int? = null

        if (decodedMedia != null) {
            val api = APIHolder.getApiFromNameNull(decodedMedia.first)
            if (api != null) {
                val loaded = runCatching { api.load(decodedMedia.second) }.getOrNull()
                if (loaded != null) {
                    val primaryDataUrl = when {
                        decodedEpisode != null -> {
                            // Capture exact season/episode number for fallback matching too.
                            val allEps = when (loaded) {
                                is TvSeriesLoadResponse -> loaded.episodes
                                is AnimeLoadResponse -> loaded.episodes.values.flatten()
                                else -> emptyList()
                            }
                            allEps.firstOrNull { it.data == decodedEpisode.second }?.let { ep ->
                                targetSeason = ep.season
                                targetEpisode = ep.episode
                            }
                            decodedEpisode.second
                        }
                        loaded is MovieLoadResponse -> loaded.dataUrl.takeIf { it.isNotBlank() } ?: loaded.url
                        loaded is TvSeriesLoadResponse -> loaded.episodes.firstOrNull()?.data ?: loaded.url
                        loaded is AnimeLoadResponse -> loaded.episodes.values.flatten().firstOrNull()?.data ?: loaded.url
                        else -> loaded.url
                    }
                    runCatching {
                        api.loadLinks(
                            data = primaryDataUrl,
                            isCasting = false,
                            subtitleCallback = {},
                            callback = { primaryLinks.add(it) },
                        )
                    }
                }
            }
        }
        pickBestLink(primaryLinks, allowHlsFallback = false)?.let { return it }

        // If episode number wasn't resolved from primary load, parse from title/subtitle.
        if (episodeId != null && targetEpisode == null) {
            val (s, e) = parseSeasonAndEpisode(title, subtitle)
            targetSeason = targetSeason ?: s
            targetEpisode = targetEpisode ?: e
        }

        // Cross-provider fallback: prefer HDhub4u first, require strict normalized title match.
        val cleanTitle = title.substringBefore("•").trim()
        val normTarget = normalizeTitle(cleanTitle)
        if (normTarget.isNotEmpty()) {
            val fallbackApis = APIHolder.apis.toList()
                .filter { !it.name.equals(primaryApiName, ignoreCase = true) }
                .sortedBy {
                    when {
                        it.name.contains("hdhub", ignoreCase = true) -> 0
                        it.name.contains("4khdhub", ignoreCase = true) -> 1
                        else -> 2
                    }
                }
            for (api in fallbackApis) {
                currentCoroutineContext().ensureActive()
                val results = runCatching { api.search(cleanTitle) }.getOrNull().orEmpty()
                val match = results.firstOrNull { normalizeTitle(it.name) == normTarget } ?: continue
                val loaded = runCatching { api.load(match.url) }.getOrNull() ?: continue
                val dataUrl = when (loaded) {
                    is MovieLoadResponse -> {
                        if (episodeId != null) continue
                        loaded.dataUrl.takeIf { it.isNotBlank() } ?: loaded.url
                    }
                    is TvSeriesLoadResponse -> {
                        if (episodeId != null && targetEpisode == null) continue
                        matchEpisodeData(loaded.episodes, targetSeason, targetEpisode) ?: continue
                    }
                    is AnimeLoadResponse -> {
                        if (episodeId != null && targetEpisode == null) continue
                        matchEpisodeData(loaded.episodes.values.flatten(), targetSeason, targetEpisode) ?: continue
                    }
                    else -> {
                        if (episodeId != null) continue
                        loaded.url
                    }
                }
                val links = mutableListOf<ExtractorLink>()
                runCatching {
                    api.loadLinks(
                        data = dataUrl,
                        isCasting = false,
                        subtitleCallback = {},
                        callback = { links.add(it) },
                    )
                }
                pickBestLink(links, allowHlsFallback = false)?.let { return it }
            }
        }

        return null
    }

    private fun updateProgress(
        context: Context,
        id: String,
        status: String,
        downloaded: Long,
        total: Long,
        progress: Double,
    ) {
        mutateItems(context) { items ->
            val item = items.firstOrNull { it.optString("id") == id } ?: return@mutateItems
            item.put("status", status)
            item.put("downloadedBytes", downloaded)
            item.put("totalBytes", total)
            item.put("progress", progress)
        }
    }

    private fun ensureChannel(context: Context): NotificationManager {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "PanFlix Downloads",
                        NotificationManager.IMPORTANCE_LOW,
                    ),
                )
            }
        }
        return nm
    }

    private fun notifyProgress(
        context: Context,
        id: String,
        title: String,
        pct: Int,
        indeterminate: Boolean,
    ) {
        runCatching {
            val nm = ensureChannel(context)
            val n = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(if (indeterminate) "Preparing download…" else "Downloading $pct%")
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setProgress(100, pct, indeterminate)
                .build()
            nm.notify(id.hashCode(), n)
        }
    }

    private fun notifyCompleted(context: Context, id: String, title: String) {
        runCatching {
            val nm = ensureChannel(context)
            val n = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText("Downloaded for offline viewing")
                .setAutoCancel(true)
                .build()
            nm.notify(id.hashCode(), n)
        }
    }

    private fun cancelNotification(context: Context, id: String) {
        runCatching {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(id.hashCode())
        }
    }
}
