import 'dart:io';

/// 探测系统里有没有可用的 ffmpeg。
///
/// 刻意不做内置打包（那会让安装包多出几十 MB）：有就用系统的 ffmpeg 直接
/// `-c copy` 合并，没有就把分轨文件原样留着。
abstract final class FfmpegProbe {
  static String? _path;
  static bool _checked = false;

  /// 已探到的可执行文件路径，没探到为 null。
  static String? get path => _path;

  static bool get available => _path != null;

  /// 只在首次调用时真的探测（每次启动最多扫一遍）。
  static Future<String?> locate() async {
    if (_checked) return _path;
    _checked = true;
    for (final candidate in _candidates()) {
      if (await _works(candidate)) {
        _path = candidate;
        return candidate;
      }
    }
    return null;
  }

  static Iterable<String> _candidates() sync* {
    if (Platform.isWindows) {
      yield 'ffmpeg.exe';
      yield r'C:\ffmpeg\bin\ffmpeg.exe';
      yield r'C:\Program Files\ffmpeg\bin\ffmpeg.exe';
      yield r'C:\Program Files (x86)\ffmpeg\bin\ffmpeg.exe';
    } else {
      yield 'ffmpeg';
      yield '/usr/bin/ffmpeg';
      yield '/usr/local/bin/ffmpeg';
      yield '/opt/homebrew/bin/ffmpeg';
      yield '/snap/bin/ffmpeg';
    }
  }

  static Future<bool> _works(String candidate) async {
    try {
      final result = await Process.run(candidate, const ['-version']);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
