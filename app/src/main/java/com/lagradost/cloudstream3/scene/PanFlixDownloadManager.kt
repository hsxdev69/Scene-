package com.lagradost.cloudstream3.scene

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.AnimeLoadResponse
import com.lagradost.cloudstream3.MovieLoadResponse
import com.lagradost.cloudstream3.R
import com.lagradost.cloudstream3.TvSeriesLoadResponse
import com.lagradost.cloudstream3.ui.player.ExtractorUri
import com.lagradost.cloudstream3.utils.ExtractorLink
import com.lagradost.cloudstream3.utils.ExtractorLinkType
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

object PanFlixDownloadManager {
    private const val PREFS = "panflix_downloads_meta"
    private const val KEY_ITEMS = "items_json"
    private const val CHANNEL_ID = "panflix_downloads"
    private const val FOLDER = "panflix_downloads"

    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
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

    private fun loadItems(context: Context): MutableList<JSONObject> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_ITEMS, "[]") ?: "[]"
        val arr = runCatching { JSONArray(raw) }.getOrNull() ?: JSONArray()
        val list = mutableListOf<JSONObject>()
        for (i in 0 until arr.length()) {
            arr.optJSONObject(i)?.let { list.add(it) }
        }
        return list
    }

    @Synchronized
    private fun saveItems(context: Context, items: List<JSONObject>) {
        val arr = JSONArray()
        items.forEach { arr.put(it) }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ITEMS, arr.toString())
            .apply()
    }

    @Synchronized
    private fun upsertItem(context: Context, obj: JSONObject) {
        val id = obj.optString("id")
        val items = loadItems(context)
        val idx = items.indexOfFirst { it.optString("id") == id }
        if (idx >= 0) items[idx] = obj else items.add(0, obj)
        saveItems(context, items)
    }

    fun listDownloads(context: Context): List<Map<String, Any?>> {
        val items = loadItems(context)
        return items.map { obj ->
            val filePath = obj.optString("filePath")
            val file = if (filePath.isNotBlank()) File(filePath) else null
            val actualBytes = if (file != null && file.exists()) file.length() else obj.optLong("downloadedBytes", 0L)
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
        val id = "${mediaId}::${episodeId.orEmpty()}".hashCode().toString()
        val file = File(downloadsDir(appCtx), "pf_$id.mp4")
        pausedFlags[id] = false
        cancelledFlags[id] = false

        val initial = JSONObject().apply {
            put("id", id)
            put("mediaId", mediaId)
            put("episodeId", episodeId ?: "")
            put("title", title)
            put("subtitle", subtitle)
            put("posterUrl", posterUrl ?: "")
            put("status", "downloading")
            put("downloadedBytes", if (file.exists()) file.length() else 0L)
            put("totalBytes", 0L)
            put("progress", 0.0)
            put("filePath", file.absolutePath)
            put("error", "")
            put("resumePositionMs", 0L)
        }
        upsertItem(appCtx, initial)
        launchDownloadJob(appCtx, id, mediaId, episodeId, title, file)
        return id
    }

    fun pauseDownload(context: Context, id: String) {
        pausedFlags[id] = true
        jobs.remove(id)?.cancel()
        val items = loadItems(context)
        val item = items.firstOrNull { it.optString("id") == id } ?: return
        item.put("status", "paused")
        upsertItem(context, item)
        cancelNotification(context, id)
    }

    fun resumeDownload(context: Context, id: String) {
        val items = loadItems(context)
        val item = items.firstOrNull { it.optString("id") == id } ?: return
        val mediaId = item.optString("mediaId")
        val episodeId = item.optString("episodeId").takeIf { it.isNotBlank() }
        val title = item.optString("title")
        val file = File(item.optString("filePath"))
        pausedFlags[id] = false
        cancelledFlags[id] = false
        item.put("status", "downloading")
        item.put("error", "")
        upsertItem(context, item)
        launchDownloadJob(context.applicationContext, id, mediaId, episodeId, title, file)
    }

    fun cancelDownload(context: Context, id: String) {
        cancelledFlags[id] = true
        jobs.remove(id)?.cancel()
        deleteDownload(context, id)
        cancelNotification(context, id)
    }

    fun deleteDownload(context: Context, id: String): Boolean {
        jobs.remove(id)?.cancel()
        val items = loadItems(context)
        val item = items.firstOrNull { it.optString("id") == id }
        if (item != null) {
            val path = item.optString("filePath")
            if (path.isNotBlank()) {
                runCatching { File(path).delete() }
            }
            items.removeAll { it.optString("id") == id }
            saveItems(context, items)
        }
        cancelNotification(context, id)
        return true
    }

    fun updateResumePosition(context: Context, mediaId: String, episodeId: String?, posMs: Long) {
        val id = "${mediaId}::${episodeId.orEmpty()}".hashCode().toString()
        val items = loadItems(context)
        val item = items.firstOrNull { it.optString("id") == id } ?: return
        item.put("resumePositionMs", posMs)
        upsertItem(context, item)
    }

    fun launchOfflinePlayer(
        activity: SceneFlutterActivity,
        id: String,
        launchPlayer: (Intent, (Result<com.lagradost.cloudstream3.scene.bridge.PlaybackResult>) -> Unit) -> Unit,
        onResult: (Result<com.lagradost.cloudstream3.scene.bridge.PlaybackResult>) -> Unit,
    ) {
        val items = loadItems(activity)
        val item = items.firstOrNull { it.optString("id") == id }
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
                    res.onSuccess { playback ->
                        updateResumePosition(activity, mediaId, episodeId, playback.positionMs)
                    }
                    onResult(res)
                }
            }
        }
    }

    private fun launchDownloadJob(
        context: Context,
        id: String,
        mediaId: String,
        episodeId: String?,
        title: String,
        file: File,
    ) {
        jobs.remove(id)?.cancel()
        val job = scope.launch {
            try {
                notifyProgress(context, id, title, 0, indeterminate = true)
                val link = resolveBestDownloadLink(mediaId, episodeId, title)
                    ?: throw IllegalStateException("No direct MP4/MKV download link found")

                val existingBytes = if (file.exists()) file.length() else 0L
                val reqBuilder = Request.Builder().url(link.url)
                if (link.referer.isNotBlank()) reqBuilder.header("Referer", link.referer)
                link.headers.forEach { (k, v) -> reqBuilder.header(k, v) }
                if (existingBytes > 0L) {
                    reqBuilder.header("Range", "bytes=$existingBytes-")
                }

                httpClient.newCall(reqBuilder.build()).execute().use { resp ->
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
                                return@launch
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

                    val finalSize = file.length()
                    updateProgress(context, id, "completed", finalSize, finalSize, 1.0)
                    notifyCompleted(context, id, title)
                }
            } catch (t: Throwable) {
                if (pausedFlags[id] == true || cancelledFlags[id] == true) return@launch
                val items = loadItems(context)
                val item = items.firstOrNull { it.optString("id") == id }
                if (item != null) {
                    item.put("status", "failed")
                    item.put("error", t.message ?: "Download failed")
                    upsertItem(context, item)
                }
                cancelNotification(context, id)
            } finally {
                jobs.remove(id)
            }
        }
        jobs[id] = job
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

    private suspend fun resolveBestDownloadLink(
        mediaId: String,
        episodeId: String?,
        title: String,
    ): ExtractorLink? {
        val primaryLinks = mutableListOf<ExtractorLink>()
        val parts = mediaId.split("::", limit = 2)
        val primaryApiName = parts.getOrNull(0)
        if (parts.size == 2) {
            val api = APIHolder.getApiFromNameNull(parts[0])
            if (api != null) {
                val loaded = runCatching { api.load(parts[1]) }.getOrNull()
                if (loaded != null) {
                    val dataUrl = episodeId?.takeIf { it.isNotBlank() } ?: when (loaded) {
                        is MovieLoadResponse -> loaded.dataUrl.takeIf { it.isNotBlank() } ?: loaded.url
                        is TvSeriesLoadResponse -> loaded.episodes.firstOrNull()?.data
                        is AnimeLoadResponse -> loaded.episodes.values.flatten().firstOrNull()?.data
                        else -> loaded.url
                    } ?: loaded.url
                    runCatching {
                        api.loadLinks(
                            data = dataUrl,
                            isCasting = false,
                            subtitleCallback = {},
                            callback = { primaryLinks.add(it) },
                        )
                    }
                }
            }
        }
        pickBestLink(primaryLinks, allowHlsFallback = false)?.let { return it }

        // Cross-provider fallback: prefer HDhub4u first for direct MP4/MKV download links.
        val cleanTitle = title.substringBefore("•").trim()
        if (cleanTitle.isNotEmpty()) {
            val fallbackApis = APIHolder.apis
                .filter { !it.name.equals(primaryApiName, ignoreCase = true) }
                .sortedBy {
                    when {
                        it.name.contains("hdhub", ignoreCase = true) -> 0
                        it.name.contains("4khdhub", ignoreCase = true) -> 1
                        else -> 2
                    }
                }
            for (api in fallbackApis) {
                val results = runCatching { api.search(cleanTitle) }.getOrNull().orEmpty()
                val match = results.firstOrNull {
                    it.name.equals(cleanTitle, ignoreCase = true)
                } ?: results.firstOrNull() ?: continue
                val loaded = runCatching { api.load(match.url) }.getOrNull() ?: continue
                val dataUrl = when (loaded) {
                    is MovieLoadResponse -> loaded.dataUrl.takeIf { it.isNotBlank() } ?: loaded.url
                    is TvSeriesLoadResponse -> loaded.episodes.firstOrNull()?.data
                    is AnimeLoadResponse -> loaded.episodes.values.flatten().firstOrNull()?.data
                    else -> loaded.url
                } ?: loaded.url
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
        val items = loadItems(context)
        val item = items.firstOrNull { it.optString("id") == id } ?: return
        item.put("status", status)
        item.put("downloadedBytes", downloaded)
        item.put("totalBytes", total)
        item.put("progress", progress)
        upsertItem(context, item)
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
