/* Owned, generated media only. Exercise the linked candidate libraries. */
#include <assert.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/ffversion.h>
#include <libswscale/swscale.h>

static AVFormatContext *open_media(const char *path)
{
    AVFormatContext *input = NULL;
    assert(avformat_open_input(&input, path, NULL, NULL) >= 0);
    assert(avformat_find_stream_info(input, NULL) >= 0);
    return input;
}

static int find_stream(AVFormatContext *input, enum AVMediaType type, enum AVCodecID codec)
{
    int index = av_find_best_stream(input, type, -1, -1, NULL, 0);
    assert(index >= 0);
    assert(input->streams[index]->codecpar->codec_id == codec);
    return index;
}

static void check_video(const char *path, enum AVCodecID codec, int check_artwork)
{
    AVFormatContext *input = open_media(path);
    int index = find_stream(input, AVMEDIA_TYPE_VIDEO, codec);
    const AVCodec *decoder = avcodec_find_decoder(codec);
    assert(decoder);
    AVCodecContext *context = avcodec_alloc_context3(decoder);
    AVPacket *packet = av_packet_alloc();
    AVFrame *frame = av_frame_alloc();
    assert(context && packet && frame);
    assert(avcodec_parameters_to_context(context, input->streams[index]->codecpar) >= 0);
    assert(avcodec_open2(context, decoder, NULL) >= 0);

    int result = AVERROR(EAGAIN);
    int read_status;
    while ((read_status = av_read_frame(input, packet)) >= 0) {
        if (packet->stream_index == index) {
            assert(avcodec_send_packet(context, packet) >= 0);
            result = avcodec_receive_frame(context, frame);
            assert(result >= 0 || result == AVERROR(EAGAIN));
        }
        av_packet_unref(packet);
        if (result >= 0)
            break;
    }
    if (result == AVERROR(EAGAIN)) {
        assert(read_status == AVERROR_EOF);
        assert(avcodec_send_packet(context, NULL) >= 0);
        result = avcodec_receive_frame(context, frame);
    }
    assert(result >= 0);
    assert(frame->width == 64 && frame->height == 48);

    if (check_artwork) {
        AVFrame *rgb = av_frame_alloc();
        assert(rgb);
        rgb->format = AV_PIX_FMT_RGB24;
        rgb->width = 32;
        rgb->height = 24;
        assert(av_frame_get_buffer(rgb, 0) >= 0);
        struct SwsContext *scale = sws_getContext(frame->width, frame->height, frame->format,
                                                 rgb->width, rgb->height, rgb->format,
                                                 SWS_BILINEAR, NULL, NULL, NULL);
        assert(scale);
        assert(sws_scale_frame(scale, rgb, frame) >= 0);
        assert(memcmp(rgb->data[0], rgb->data[0] + 3 * (rgb->width - 1), 3) != 0);
        sws_freeContext(scale);
        av_frame_free(&rgb);
    }

    av_frame_free(&frame);
    av_packet_free(&packet);
    avcodec_free_context(&context);
    avformat_close_input(&input);
}

static void check_remux(void)
{
    AVFormatContext *input = open_media("input.mp4");
    int video = find_stream(input, AVMEDIA_TYPE_VIDEO, AV_CODEC_ID_H264);
    int audio = find_stream(input, AVMEDIA_TYPE_AUDIO, AV_CODEC_ID_AAC);
    assert(input->nb_streams == 2);

    AVFormatContext *output = NULL;
    assert(avformat_alloc_output_context2(&output, NULL, "mp4", "output.mp4") >= 0);
    for (unsigned i = 0; i < input->nb_streams; i++) {
        AVStream *stream = avformat_new_stream(output, NULL);
        assert(stream);
        assert(avcodec_parameters_copy(stream->codecpar, input->streams[i]->codecpar) >= 0);
        stream->codecpar->codec_tag = 0;
        stream->time_base = input->streams[i]->time_base;
    }

    assert(avio_open(&output->pb, "output.mp4", AVIO_FLAG_WRITE) >= 0);
    assert(avformat_write_header(output, NULL) >= 0);
    AVPacket *packet = av_packet_alloc();
    assert(packet);
    unsigned counts[2] = {0};
    int result;
    while ((result = av_read_frame(input, packet)) >= 0) {
        int index = packet->stream_index;
        assert(index == audio || index == video);
        counts[index]++;
        av_packet_rescale_ts(packet, input->streams[index]->time_base, output->streams[index]->time_base);
        packet->pos = -1;
        assert(av_interleaved_write_frame(output, packet) >= 0);
    }
    assert(result == AVERROR_EOF && counts[video] == 5 && counts[audio] > 0);
    assert(av_write_trailer(output) >= 0);
    assert(avio_closep(&output->pb) >= 0);
    avformat_free_context(output);
    avformat_close_input(&input);

    input = open_media("output.mp4");
    video = find_stream(input, AVMEDIA_TYPE_VIDEO, AV_CODEC_ID_H264);
    audio = find_stream(input, AVMEDIA_TYPE_AUDIO, AV_CODEC_ID_AAC);
    while ((result = av_read_frame(input, packet)) >= 0) {
        int index = packet->stream_index;
        assert(index == audio || index == video);
        assert(counts[index] > 0 && packet->pts != AV_NOPTS_VALUE);
        counts[index]--;
        av_packet_unref(packet);
    }
    assert(result == AVERROR_EOF && !counts[video] && !counts[audio]);
    av_packet_free(&packet);
    avformat_close_input(&input);
    check_video("output.mp4", AV_CODEC_ID_H264, 0);
}

static void check_subtitles(void)
{
    const char caption[] = "YTNext owned fixture";
    AVFormatContext *input = open_media("input.mkv");
    find_stream(input, AVMEDIA_TYPE_VIDEO, AV_CODEC_ID_H264);
    find_stream(input, AVMEDIA_TYPE_AUDIO, AV_CODEC_ID_AAC);
    int index = -1;
    for (unsigned i = 0; i < input->nb_streams; i++) {
        if (input->streams[i]->codecpar->codec_id == AV_CODEC_ID_SUBRIP)
            index = i;
    }
    assert(index >= 0);
    AVPacket *packet = av_packet_alloc();
    assert(packet);
    int count = 0;
    int result;
    while ((result = av_read_frame(input, packet)) >= 0) {
        if (packet->stream_index == index) {
            AVRational time_base = input->streams[index]->time_base;
            AVRational milliseconds = {1, 1000};
            assert(packet->pts != AV_NOPTS_VALUE);
            int64_t start_ms = av_rescale_q(packet->pts, time_base, milliseconds);
            int64_t duration_ms = av_rescale_q(packet->duration, time_base, milliseconds);
            /* Matroska may shift the timeline by the AAC encoder delay. */
            assert(start_ms >= 0 && start_ms < 50 && duration_ms == 800);
            assert(packet->size == (int)sizeof(caption) - 1);
            assert(memcmp(packet->data, caption, sizeof(caption) - 1) == 0);
            count++;
        }
        av_packet_unref(packet);
    }
    assert(result == AVERROR_EOF && count == 1);
    av_packet_free(&packet);
    avformat_close_input(&input);
}

static void check_avif(void)
{
    AVFormatContext *input = NULL;
    /* The build's AV1 decode path relies on Apple hardware. Test demuxing here. */
    assert(avformat_open_input(&input, "still.avif", NULL, NULL) >= 0);
    assert(input->nb_streams == 1);
    AVCodecParameters *image = input->streams[0]->codecpar;
    assert(image->codec_id == AV_CODEC_ID_AV1);
    assert(image->width == 64 && image->height == 48);
    AVPacket *packet = av_packet_alloc();
    assert(packet);
    assert(av_read_frame(input, packet) >= 0 && packet->size > 0);
    av_packet_free(&packet);
    avformat_close_input(&input);
}

int main(void)
{
    assert(strcmp(FFMPEG_VERSION, "8.1.4") == 0);
    assert(strstr(av_version_info(), FFMPEG_VERSION) != NULL);
    check_remux();
    puts("Generated MP4 import, H.264 decode and H.264/AAC remux passed");
    check_video("artwork.jpg", AV_CODEC_ID_MJPEG, 1);
    puts("Generated JPEG decode and RGB artwork scaling passed");
    check_subtitles();
    puts("Generated Matroska subtitle packet and timing checks passed");
    check_avif();
    puts("Generated AVIF (HEIF-family) item dimensions and packet checks passed");
    return 0;
}
