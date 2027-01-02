import 'dart:collection';
import 'dart:io';

import 'package:PiliPlus/http/download.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/models/common/video/video_type.dart';
import 'package:PiliPlus/pages/batch_download/batch_task.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:dio/dio.dart';

/// 批量下载（批次 C）的执行层。
///
/// 一条视频拆成两条 dash 流（视频 / 音频）：ffmpeg 可用时 `-c copy` 合成
/// MP4 或 MKV；不可用（或用户选了「仅分轨」）就原样留下两条 .m4s，
/// 分轨文件本身就能用 mpv 之类直接播。
abstract final class BatchDownloadService {
  static const String _referer = DownloadHttp.referer;
  static const String _userAgent = DownloadHttp.userAgent;

  /// 拉取稍后再看作为默认素材来源（UGC 才有 dash 分轨，PGC 跳过）。
  static Future<List<BatchTask>> loadLater({int max = 40}) async {
    final tasks = <BatchTask>[];
    for (var page = 1; page <= 3; page++) {
      final res = await UserHttp.seeYouLater(page: page, ps: 20);
      if (res is! Success) break;
      final list = (res as Success).response.list;
      if (list == null || list.isEmpty) break;
      for (final item in list) {
        if (tasks.length >= max) break;
        final bvid = item.bvid;
        final cid = item.cid;
        if (bvid == null || bvid.isEmpty || cid == null || cid == 0) continue;
        if (item.isPgc == true) continue;
        tasks.add(
          BatchTask(
            bvid: bvid,
            cid: cid,
            aid: item.aid ?? 0,
            title: item.title ?? bvid,
          ),
        );
      }
      if (tasks.length >= max) break;
    }
    return tasks;
  }

  /// 取这条视频的视频流与音频流地址。
  static Future<(String videoUrl, String? audioUrl)?> resolveUrls(
    BatchTask task,
  ) async {
    final isLogin = Accounts.get(AccountType.video).isLogin;
    final res = await VideoHttp.videoUrl(
      bvid: task.bvid,
      avid: task.aid == 0 ? null : task.aid,
      cid: task.cid,
      qn: Pref.defaultVideoQa,
      tryLook: !isLogin,
      videoType: VideoType.ugc,
      voiceBalance: true,
    );
    if (res is! Success) return null;
    final data = (res as Success).response;
    final videos = data.dash?.video;
    if (videos == null || videos.isEmpty) return null;
    final (_, _, _, targetVideo) = VideoUtils.findTargetVideo(
      videos,
      Pref.defaultVideoQa,
      data.acceptQuality,
      data.supportFormats ?? const [],
      Pref.preferCodecs,
    );
    final videoUrl = VideoUtils.getCdnUrl(targetVideo.playUrls);
    String? audioUrl;
    final audios = data.dash?.audio;
    if (audios != null && audios.isNotEmpty) {
      final audio = VideoUtils.findTargetAudio(audios, Pref.defaultAudioQa);
      audioUrl = VideoUtils.getCdnUrl(audio.playUrls, isAudio: true);
    }
    return (videoUrl, audioUrl);
  }

  /// 并发队列：多个 worker 从队列里取任务，同一时刻最多 [concurrency] 条在跑。
  ///
  /// 失败会自动重试（[maxAttempts] 次，间隔逐次加长），重试仍失败就标红，
  /// 交给页面上的「重试失败」按钮再统一补跑一次。
  /// 重试是接着断点继续的，已下的分片不会白费。
  static Future<void> runQueue(
    List<BatchTask> tasks, {
    required BatchOutput output,
    required String? ffmpeg,
    int concurrency = 3,
    int maxAttempts = 2,
    void Function(BatchTask task)? onTaskChanged,
  }) async {
    if (tasks.isEmpty) return;
    final queue = Queue<BatchTask>.of(tasks);

    Future<void> work() async {
      while (queue.isNotEmpty) {
        final task = queue.removeFirst();
        for (var attempt = 1; attempt <= maxAttempts; attempt++) {
          await run(
            task,
            output: output,
            ffmpeg: ffmpeg,
            onProgress: (value) {
              onTaskChanged?.call(task);
            },
          );
          if (task.state == BatchState.done) break;
          if (attempt < maxAttempts) {
            task
              ..state = BatchState.waiting
              ..progress = 0
              ..message = '第 $attempt 次失败，重试中…';
            onTaskChanged?.call(task);
            await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
          }
        }
        onTaskChanged?.call(task);
      }
    }

    await Future.wait([
      for (var i = 0; i < concurrency.clamp(1, 6); i++) work(),
    ]);
  }

  /// 失败任务再补跑一次（页面按钮用）。
  static List<BatchTask> failedOf(List<BatchTask> tasks) => [
    for (final task in tasks)
      if (task.selected && task.state == BatchState.failed) task,
  ];

  /// 下载 +（可选）合并一条，进度 0~1 通过 onProgress 回调。
  static Future<void> run(
    BatchTask task, {
    required BatchOutput output,
    required String? ffmpeg,
    void Function(double progress)? onProgress,
  }) async {
    task
      ..state = BatchState.running
      ..progress = 0
      ..message = null;
    onProgress?.call(0);

    final urls = await resolveUrls(task);
    if (urls == null) {
      task
        ..state = BatchState.failed
        ..message = '拿不到播放地址（可能未登录或视频不可用）';
      return;
    }
    final (videoUrl, audioUrl) = urls;

    final base = _sanitize(task.title);
    final dir = Directory(downloadPath);
    if (!dir.existsSync()) await dir.create(recursive: true);
    final videoTmp = File('${dir.path}/.$base.video.m4s');
    final audioTmp = audioUrl == null
        ? null
        : File('${dir.path}/.$base.audio.m4s');

    final dio = Dio(
      BaseOptions(
        headers: {'referer': _referer, 'user-agent': _userAgent},
        receiveTimeout: const Duration(minutes: 30),
      ),
    );
    // 上次中断留下的残包就是续传起点
    final resumeBytes =
        (videoTmp.existsSync() ? videoTmp.lengthSync() : 0) +
        (audioTmp != null && audioTmp.existsSync()
            ? audioTmp.lengthSync()
            : 0);
    if (resumeBytes > 0) {
      task.message = '断点续传：已存 ${formatSize(resumeBytes)}';
    }
    final hasAudio = audioTmp != null;
    try {
      await _download(
        dio,
        videoUrl,
        videoTmp,
        (value) => onProgress?.call(hasAudio ? value * 0.5 : value),
      );
      if (audioTmp != null) {
        await _download(
          dio,
          audioUrl!,
          audioTmp,
          (value) => onProgress?.call(0.5 + value * 0.5),
        );
      }
    } catch (e) {
      task
        ..state = BatchState.failed
        ..message = '下载失败：$e';
      return;
    }
    task.message = null;

    // 没有 ffmpeg 时，不管选了什么形态都只能保留分轨
    if (!output.needsMerge || ffmpeg == null) {
      task
        ..state = BatchState.done
        ..progress = 1
        ..outputPath = audioTmp == null
            ? videoTmp.path
            : '${videoTmp.path} + ${audioTmp.path}'
        ..message = output.needsMerge ? '未找到 ffmpeg，已保留分轨文件' : null;
      return;
    }

    final outPath =
        '${dir.path}/$base${output == BatchOutput.mp4 ? '.mp4' : '.mkv'}';
    final args = <String>[
      '-y',
      '-i',
      videoTmp.path,
      if (audioTmp != null) ...['-i', audioTmp.path],
      '-c',
      'copy',
      if (output == BatchOutput.mp4) ...['-movflags', '+faststart'],
      outPath,
    ];
    try {
      final result = await Process.run(ffmpeg, args);
      if (result.exitCode == 0) {
        await _deleteQuietly(videoTmp);
        if (audioTmp != null) await _deleteQuietly(audioTmp);
        task
          ..state = BatchState.done
          ..progress = 1
          ..outputPath = outPath;
      } else {
        task
          ..state = BatchState.failed
          ..message = 'ffmpeg 合并失败：${result.stderr}';
      }
    } catch (e) {
      task
        ..state = BatchState.failed
        ..message = 'ffmpeg 调用失败：$e';
    }
  }

  /// 断点续传下载：目标文件已有内容就带 `Range: bytes=N-` 接着下。
  ///
  /// 服务器返回 206 时追加写；返回 200 说明不支持 Range（或链接换了内容），
  /// 退化为从头覆盖，避免拼出坏文件。
  static Future<void> _download(
    Dio dio,
    String url,
    File file,
    void Function(double value) onProgress,
  ) async {
    final resumeFrom = file.existsSync() ? file.lengthSync() : 0;
    final response = await dio.get<ResponseBody>(
      url,
      options: Options(
        responseType: ResponseType.stream,
        headers: {if (resumeFrom > 0) 'range': 'bytes=$resumeFrom-'},
        validateStatus: (code) => code == 200 || code == 206,
        receiveTimeout: const Duration(minutes: 30),
      ),
    );
    final body = response.data;
    if (body == null) throw const HttpException('响应没有内容');
    final partial = response.statusCode == 206;
    // 不支持续传就从 0 覆盖，否则会拼出前半段是旧内容的坏文件
    if (!partial && file.existsSync()) await file.delete();
    final start = partial ? resumeFrom : 0;
    final total = _totalBytes(response, start);
    final sink = file.openWrite(
      mode: start > 0 ? FileMode.append : FileMode.write,
    );
    var received = 0;
    try {
      await for (final chunk in body.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress(((start + received) / total).clamp(0.0, 1.0));
        }
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
    // 没下完就抛错，让外层重试接着续，而不是把残包交给 ffmpeg
    if (total > 0 && start + received != total) {
      throw HttpException('只下到 ${start + received}/$total 字节');
    }
  }

  /// 从 Content-Range 或 Content-Length 推断这条流的总字节数。
  static int _totalBytes(Response<ResponseBody> response, int start) {
    final range = response.headers.value('content-range');
    if (range != null) {
      final slash = range.lastIndexOf('/');
      if (slash >= 0) {
        final total = int.tryParse(range.substring(slash + 1));
        if (total != null && total > 0) return total;
      }
    }
    final length =
        int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
    return length > 0 ? start + length : 0;
  }

  static String formatSize(int bytes) {
    if (bytes >= 1 << 20) {
      return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1 << 10) return '${(bytes / (1 << 10)).toStringAsFixed(0)} KB';
    return '$bytes B';
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } catch (_) {
      // 删不掉就留着，不影响成品
    }
  }

  static String _sanitize(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final short = cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
    return short.isEmpty ? 'video' : short;
  }
}
