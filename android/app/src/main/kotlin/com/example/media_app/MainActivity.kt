package com.example.media_app

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import okhttp3.OkHttpClient
import okhttp3.RequestBody.Companion.toRequestBody
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Request
import org.schabi.newpipe.extractor.downloader.Response
import org.schabi.newpipe.extractor.exceptions.ReCaptchaException
import org.schabi.newpipe.extractor.stream.StreamInfo
import java.util.concurrent.TimeUnit

class MainActivity : AudioServiceActivity() {
    private val CHANNEL = "com.example.media_app/newpipe"

    companion object {
        @Volatile
        private var isNewPipeInitialized = false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        if (!isNewPipeInitialized) {
            NewPipe.init(SimpleDownloader())
            isNewPipeInitialized = true
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getAudioUrl") {
                val videoId = call.argument<String>("videoId")
                if (videoId.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "videoId vacío", null)
                    return@setMethodCallHandler
                }

                Thread {
                    try {
                        val url = "https://www.youtube.com/watch?v=$videoId"
                        val streamInfo = StreamInfo.getInfo(ServiceList.YouTube, url)
                        val bestAudio = streamInfo.audioStreams
                            .filter { it.content.isNotBlank() }
                            .maxByOrNull { it.averageBitrate }
                        val fallbackVideo = streamInfo.videoStreams
                            .firstOrNull { it.content.isNotBlank() }

                        val audioUrl = bestAudio?.content
                            ?: fallbackVideo?.content
                            ?: streamInfo.hlsUrl.takeIf { !it.isNullOrBlank() }

                        runOnUiThread {
                            if (!audioUrl.isNullOrBlank()) {
                                result.success(audioUrl)
                            } else {
                                val errs = streamInfo.errors.joinToString(" | ") { it.message ?: it.toString() }
                                result.error(
                                    "NO_AUDIO",
                                    "audio=${streamInfo.audioStreams.size}, video=${streamInfo.videoStreams.size}, errs=$errs",
                                    null
                                )
                            }
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            result.error("EXTRACT_ERROR", e.message ?: e.toString(), null)
                        }
                    }
                }.start()
            } else {
                result.notImplemented()
            }
        }
    }
}

private class SimpleDownloader : Downloader() {
    private val client = OkHttpClient.Builder()
        .readTimeout(20, TimeUnit.SECONDS)
        .connectTimeout(15, TimeUnit.SECONDS)
        .build()

    override fun execute(request: Request): Response {
        val builder = okhttp3.Request.Builder()
            .url(request.url())
            .header(
                "User-Agent",
                "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0"
            )

        for ((key, values) in request.headers()) {
            builder.removeHeader(key)
            for (value in values) {
                builder.addHeader(key, value)
            }
        }

        val body = request.dataToSend()?.toRequestBody(null)
        builder.method(request.httpMethod(), body)

        val response = client.newCall(builder.build()).execute()
        if (response.code == 429) {
            response.close()
            throw ReCaptchaException("reCaptcha Challenge requested", request.url())
        }

        val responseBody = response.body?.string() ?: ""
        val latestUrl = response.request.url.toString()
        return Response(
            response.code,
            response.message,
            response.headers.toMultimap(),
            responseBody,
            latestUrl
        )
    }
}
