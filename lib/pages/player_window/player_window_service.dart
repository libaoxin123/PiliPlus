import 'dart:io';

import 'package:PiliPlus/pages/player_window/player_window_args.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

/// 桌面独立播放窗口（批次 B）的主窗口侧。
///
/// 流程：主窗口从 PlPlayerController 抓一份快照 → createWindow 建新引擎 →
/// 子窗口在 TabsGate 里识别出自己的参数，改渲染 PlayerWindowView。
abstract final class PlayerWindowService {
  /// 主窗口与子窗口之间的方法通道名。
  static const String channelName = 'shiyue/player_window';

  static WindowController? _controller;

  static bool get isSupported =>
      PlatformUtils.isDesktop &&
      (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  static bool get isOpen => _controller != null;

  /// 当前正在播放的视频快照，没有可播内容返回 null。
  static PlayerWindowArgs? snapshot() {
    final controller = PlPlayerController.instance;
    if (controller == null) return null;
    final source = controller.dataSource;
    final video = source.videoSource;
    if (video.isEmpty) return null;
    return PlayerWindowArgs(
      videoSource: video,
      audioSource: source.audioSource,
      positionMs: controller.positionInMilliseconds,
    );
  }

  /// 打开独立播放窗口，已存在则先关掉重建。
  static Future<bool> open() async {
    if (!isSupported) return false;
    final args = snapshot();
    if (args == null) {
      SmartDialog.showToast('当前没有正在播放的视频');
      return false;
    }
    await close();
    try {
      _controller = await WindowController.create(
        WindowConfiguration(arguments: args.encode()),
      );
      return true;
    } catch (e) {
      _controller = null;
      SmartDialog.showToast('独立播放窗口打开失败');
      return false;
    }
  }

  static Future<void> close() async {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    try {
      await controller.invokeMethod('window_close');
    } catch (_) {
      // 子窗口已关掉或未注册通道，忽略。
    }
  }

  /// 当前引擎是不是播放子窗口；是则返回它的参数。
  static Future<PlayerWindowArgs?> currentWindowArgs() async {
    if (!isSupported) return null;
    try {
      final controller = await WindowController.fromCurrentEngine();
      return PlayerWindowArgs.decode(controller.arguments);
    } catch (_) {
      return null;
    }
  }
}
