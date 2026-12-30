package com.games.ulartangga

import android.content.Context
import android.media.*
import android.os.Build
import io.flutter.FlutterInjector

@Suppress("DEPRECATION")
class GameAudio(private val context: Context) {
    private val menuVolume = 0.8f
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
    private val pool = SoundPool.Builder().setMaxStreams(6).setAudioAttributes(attributes).build()
    private val samples = mutableMapOf<String, Int>()
    private val ready = mutableSetOf<Int>()
    private val player = MediaPlayer()
    private var prepared = false
    private var music = false
    private var playing = false
    private var effects = false
    private var voice = false
    private var focused = false
    private var requested = false
    private val listener = AudioManager.OnAudioFocusChangeListener { change ->
        focused = change == AudioManager.AUDIOFOCUS_GAIN && requested
        if (change == AudioManager.AUDIOFOCUS_LOSS) requested = false
        update()
    }
    private val focus = if (Build.VERSION.SDK_INT >= 26)
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(attributes).setOnAudioFocusChangeListener(listener).build() else null
    private fun asset(name: String) = context.assets.openFd(
        FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/audio/$name"))
    init {
        pool.setOnLoadCompleteListener { _, id, status -> if (status==0) ready.add(id) }
        for (name in listOf("dice","efekpion","confetti-pop-sound","click","spin-tick")) {
            val ext = if (name == "click" || name == "spin-tick") "wav" else "mp3"
            runCatching { asset("sfx/$name.$ext").use { samples[name] = pool.load(it,1) } }
        }
        runCatching {
            player.setAudioAttributes(attributes)
            player.setOnErrorListener { _,_,_ -> prepared = false; true }
            player.setOnPreparedListener { prepared = true; update() }
            asset("bgm/bgmbaru.mp3").use { player.setDataSource(it.fileDescriptor,it.startOffset,it.length) }
            player.isLooping = true
            player.setVolume(menuVolume,menuVolume)
            player.prepareAsync()
        }
    }
    private fun update() {
        if (!effects || !focused) pool.autoPause()
        if (!prepared) return
        val volume = if (voice) 0.065f else if (playing) 0.24f else menuVolume
        player.setVolume(volume,volume)
        if (focused && music) {
            if (!player.isPlaying) player.start()
        } else if (player.isPlaying) player.pause()
    }
    fun sync(bgm: Boolean, sfx: Boolean, game: Boolean = false, voiceChat: Boolean = false) {
        voice = voiceChat
        playing = game
        music = bgm
        effects = sfx
        if (!music && !effects && !voice) {
            if (requested) {
                if (Build.VERSION.SDK_INT>=26) audio.abandonAudioFocusRequest(focus!!)
                else audio.abandonAudioFocus(listener)
            }
            requested = false
            focused = false
        } else if (!requested) {
            val result = if (Build.VERSION.SDK_INT>=26) audio.requestAudioFocus(focus!!)
                else audio.requestAudioFocus(listener,AudioManager.STREAM_MUSIC,AudioManager.AUDIOFOCUS_GAIN)
            focused = result==AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            requested = focused
        }
        update()
    }
    fun play(name: String) {
        if (!focused || !effects) return
        val gain = if (voice) 0.22f else if (playing) 1f else menuVolume
        samples[name]?.takeIf { it in ready }?.let { pool.play(it,gain,gain,1,0,1f) }
    }
    fun release() {
        sync(false,false)
        prepared = false
        pool.release()
        player.release()
    }
}
