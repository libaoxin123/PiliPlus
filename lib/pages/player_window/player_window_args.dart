import 'dart:convert';

/// 独立播放窗口的启动参数：主窗口序列化成 JSON，随窗口创建传给子窗口。
///
/// 只带"够播"的最小信息：视频/音频地址、进度、标题。
class PlayerWindowArgs {
  const PlayerWindowArgs({
    required this.videoSource,
    this.audioSource,
    this.positionMs = 0,
    this.title = '',
    this.aid,
    this.cid,
  });

  /// 用来识别"这个窗口是播放子窗口"的标记，别改。
  static const String kind = 'shiyuePlayerWindow';

  final String videoSource;
  final String? audioSource;
  final int positionMs;
  final String title;
  final int? aid;
  final int? cid;

  bool get hasAudio => audioSource != null && audioSource!.isNotEmpty;

  Duration get start => Duration(milliseconds: positionMs);

  /// 与上游 PlPlayerController 一致：音视频两路用 edl 合成一个播放器。
  String get mediaSource {
    final audio = audioSource;
    if (audio == null || audio.isEmpty) {
      return videoSource;
    }
    return 'edl://'
        '!no_chapters;'
        '%${videoSource.length}%$videoSource;'
        '!new_stream;!no_chapters;'
        '%${audio.length}%$audio';
  }

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'videoSource': videoSource,
    'audioSource': audioSource,
    'positionMs': positionMs,
    'title': title,
    'aid': aid,
    'cid': cid,
  };

  String encode() => jsonEncode(toJson());

  static PlayerWindowArgs? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      if (json['kind'] != kind) return null;
      final video = json['videoSource'];
      if (video is! String || video.isEmpty) return null;
      return PlayerWindowArgs(
        videoSource: video,
        audioSource: json['audioSource'] as String?,
        positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
        title: json['title'] as String? ?? '',
        aid: (json['aid'] as num?)?.toInt(),
        cid: (json['cid'] as num?)?.toInt(),
      );
    } catch (_) {
      return null;
    }
  }
}
