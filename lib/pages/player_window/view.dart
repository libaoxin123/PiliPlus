import 'dart:async';
import 'dart:math' as math;

import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/pages/player_window/danmaku_overlay.dart';
import 'package:PiliPlus/pages/player_window/player_window_args.dart';
import 'package:PiliPlus/pages/player_window/player_window_service.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:window_manager/window_manager.dart';

/// 入口分流：当前引擎如果是播放子窗口，就整屏换成播放器，否则保持原界面。
///
/// 放在这里而不是 main()，是为了不动上游入口文件——子窗口照常跑完
/// App 初始化，再在这一步被拦下来。
class PlayerWindowGate extends StatefulWidget {
  const PlayerWindowGate({super.key, required this.fallback});

  final Widget fallback;

  @override
  State<PlayerWindowGate> createState() => _PlayerWindowGateState();
}

class _PlayerWindowGateState extends State<PlayerWindowGate> {
  PlayerWindowArgs? _args;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    PlayerWindowService.currentWindowArgs().then((args) {
      if (!mounted) return;
      setState(() {
        _args = args;
        _checked = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final args = _args;
    if (args != null) {
      return PlayerWindowView(args: args);
    }
    if (!_checked) {
      return const ColoredBox(color: Color(0xFF000000));
    }
    return widget.fallback;
  }
}

/// 独立窗口里的极简播放器：画面 + 进度条 + 播放/暂停 + 关闭。
class PlayerWindowView extends StatefulWidget {
  const PlayerWindowView({super.key, required this.args});

  final PlayerWindowArgs args;

  @override
  State<PlayerWindowView> createState() => _PlayerWindowViewState();
}

class _PlayerWindowViewState extends State<PlayerWindowView> {
  Player? _player;
  VideoController? _videoController;
  Window? _window;

  final List<StreamSubscription<dynamic>> _subs = [];

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  bool _dragging = false;
  double _dragValue = 0;
  bool _danmakuOn = true;
  int _lastReportMs = 0;

  /// 子窗口 → 主窗口的进度通道（单向模式，主窗口侧注册 handler）。
  static const WindowMethodChannel _channel = WindowMethodChannel(
    PlayerWindowService.channelName,
    mode: ChannelMode.unidirectional,
  );

  void _reportProgress(int positionMs, {String method = 'progress'}) {
    _channel.invokeMethod(method, {'position': positionMs}).catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    MediaKit.ensureInitialized();
    final player = await Player.create(
      configuration: const PlayerConfiguration(),
    );
    player.setMediaHeader(userAgent: BrowserUa.pc, referer: HttpString.baseUrl);
    final videoController = await VideoController.create(player);
    if (!mounted) {
      await player.dispose();
      return;
    }
    setState(() {
      _player = player;
      _videoController = videoController;
    });
    _subs.add(
      player.stream.position.listen((value) {
        if (!mounted) return;
        final ms = value.inMilliseconds;
        // 每秒回传一次给主窗口，用于关窗后续播
        if ((ms - _lastReportMs).abs() >= 1000) {
          _lastReportMs = ms;
          _reportProgress(ms);
        }
        if (_dragging) return;
        setState(() => _position = value);
      }),
    );
    _subs.add(
      player.stream.duration.listen((value) {
        if (!mounted) return;
        setState(() => _duration = value);
      }),
    );
    _subs.add(
      player.stream.playing.listen((value) {
        if (!mounted) return;
        setState(() => _playing = value);
      }),
    );
    _subs.add(
      player.stream.completed.listen((value) {
        if (!mounted || !value) return;
        setState(() => _position = _duration);
      }),
    );
    await player.open(
      Media(widget.args.mediaSource, start: widget.args.start),
      play: true,
    );
    _bindWindow();
  }

  Future<void> _bindWindow() async {
    try {
      final window = WindowManager.instance.getCurrent();
      if (window == null) return;
      _window = window;
      window
        ..title = widget.args.title.isEmpty ? '拾阅 · 独立播放' : widget.args.title
        ..minimumSize = const Size(480, 270).toNative()
        ..setSize(const Size(900, 540).toNative(), false)
        ..center()
        ..show()
        ..focus();
      final controller = await WindowController.fromCurrentEngine();
      await controller.setWindowMethodHandler((call) async {
        if (call.method == 'window_close') {
          window.close();
        }
        return null;
      });
    } catch (_) {
      // 非桌面或插件缺失时退化成普通页面，不影响播放。
    }
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  static String _fmt(Duration value) {
    final total = value.inSeconds;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  void _toggle() {
    final player = _player;
    if (player == null) return;
    if (_playing) {
      player.pause();
    } else {
      player.play();
    }
  }

  Future<void> _close() async {
    await _player?.pause();
    // 先把最后位置甩给主窗口再关，主窗口据此续播
    _reportProgress(_position.inMilliseconds, method: 'closed');
    _window?.close();
    await PlayerWindowService.close();
  }

  @override
  Widget build(BuildContext context) {
    final videoController = _videoController;
    final maxMs = math.max(1, _duration.inMilliseconds).toDouble();
    final currentMs = (_dragging
        ? _dragValue
        : _position.inMilliseconds.toDouble()).clamp(0.0, maxMs);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => _window?.startDragging(),
            child: SizedBox(
              height: 34,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Icon(Icons.movie_outlined, size: 15),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.args.title.isEmpty
                            ? '独立播放窗口'
                            : widget.args.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      iconSize: 16,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close),
                      onPressed: _close,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: videoController == null
                ? const Center(child: CircularProgressIndicator())
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Video(
                        controller: videoController,
                        controls: NoVideoControls,
                        fill: Colors.black,
                      ),
                      if (_player case final player?)
                        PlayerWindowDanmaku(
                          cid: widget.args.cid,
                          player: player,
                          visible: _danmakuOn,
                        ),
                    ],
                  ),
          ),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                const SizedBox(width: 4),
                IconButton(
                  iconSize: 22,
                  icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                  onPressed: _toggle,
                ),
                Expanded(
                  child: Slider(
                    value: currentMs,
                    max: maxMs,
                    onChanged: (value) {
                      setState(() {
                        _dragging = true;
                        _dragValue = value;
                      });
                    },
                    onChangeEnd: (value) {
                      final target = Duration(milliseconds: value.round());
                      _player?.seek(target);
                      setState(() {
                        _dragging = false;
                        _position = target;
                      });
                    },
                  ),
                ),
                Text(
                  '${_fmt(_position)} / ${_fmt(_duration)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: _danmakuOn ? '关闭弹幕' : '打开弹幕',
                  iconSize: 20,
                  icon: Icon(
                    _danmakuOn
                        ? Icons.subtitles
                        : Icons.subtitles_off_outlined,
                  ),
                  onPressed: () => setState(() => _danmakuOn = !_danmakuOn),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
