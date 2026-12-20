package com.lagradost.cloudstream3.scene

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.FrameLayout
import androidx.activity.addCallback
import androidx.appcompat.app.AppCompatActivity
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.ui.player.ExtractorUri
import com.lagradost.cloudstream3.ui.player.GeneratorPlayer
import com.lagradost.cloudstream3.ui.player.NoVideoGenerator
import com.lagradost.cloudstream3.ui.player.SubtitleData
import com.lagradost.cloudstream3.utils.ExtractorLink
import com.lagradost.cloudstream3.utils.ExtractorLinkType
import java.util.concurrent.ConcurrentHashMap

data class CachedSourceBundle(
    val mediaId: String,
    val episodeId: String?,
    val links: List<ExtractorLink>,
    val subtitles: List<SubtitleData>,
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
 * Hosts CloudStream's existing Media3 [GeneratorPlayer] full-screen and returns
 * playback result metadata to [SceneFlutterActivity].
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
    }

    private var playerFragment: GeneratorPlayer? = null
    private var mediaId: String = ""
    private var episodeId: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        CommonActivity.loadThemes(this)
        super.onCreate(savedInstanceState)

        val container = FrameLayout(this).apply {
            id = View.generateViewId()
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
        }
        setContentView(container)

        mediaId = intent.getStringExtra(EXTRA_MEDIA_ID).orEmpty()
        episodeId = intent.getStringExtra(EXTRA_EPISODE_ID)
        val cacheKey = intent.getStringExtra(EXTRA_CACHE_KEY).orEmpty()
        val selectedIndex = intent.getIntExtra(EXTRA_SELECTED_INDEX, 0)

        val bundle = SceneSourceCache.bundles[cacheKey]
        if (bundle == null || bundle.links.isEmpty()) {
            setResult(Activity.RESULT_CANCELED)
            finish()
            return
        }

        val orderedLinks = buildList {
            val safeIndex = selectedIndex.coerceIn(0, bundle.links.lastIndex)
            add(bundle.links[safeIndex])
            bundle.links.forEachIndexed { idx, link ->
                if (idx != safeIndex) add(link)
            }
        }

        val fragment = GeneratorPlayer().apply {
            arguments = GeneratorPlayer.newInstance(
                SceneLinkListGenerator(
                    links = orderedLinks,
                    subtitles = bundle.subtitles,
                    id = mediaId.hashCode(),
                ),
                0,
            )
        }
        playerFragment = fragment

        supportFragmentManager.beginTransaction()
            .replace(container.id, fragment)
            .commit()

        onBackPressedDispatcher.addCallback(this) {
            finishWithPlaybackResult()
        }
    }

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
