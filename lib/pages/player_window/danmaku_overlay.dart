import 'dart:async';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/grpc/dm.dart';
import 'package:PiliPlus/http/danmaku_block.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/utils/danmaku_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

/// 独立播放窗口里的弹幕层。
///
/// 不复用 PlDanmaku：它强依赖主窗口的 PlPlayerController（单例、GetX 状态、
/// 发送框等）。这里按 cid 分段自己拉取，样式与屏蔽沿用同一套设置：
/// 字号 / 显示区域 / 滚动时长 / 描边 / 屏蔽类型来自 DanmakuOptions（读 Pref），
/// 不透明度来自 Pref.danmakuOpacity，屏蔽词来自 B 站账号的云端屏蔽规则。
class PlayerWindowDanmaku extends StatefulWidget {
  const PlayerWindowDanmaku({
    super.key,
    required this.cid,
    required this.player,
    this.visible = true,
  });

  final int? cid;
  final Player player;
  final bool visible;

  @override
  State<PlayerWindowDanmaku> createState() => _PlayerWindowDanmakuState();
}

class _PlayerWindowDanmakuState extends State<PlayerWindowDanmaku> {
  DanmakuController<Object>? _controller;
  StreamSubscription<Duration>? _posSub;

  /// 按 100ms 对齐的播放位置 -> 该刻要上屏的弹幕（已过滤屏蔽词）。
  final Map<int, List<DanmakuElem>> _timeline = {};
  final Set<int> _requested = {};

  int _lastAdded = -1;

  @override
  void initState() {
    super.initState();
    _posSub = widget.player.stream.position.listen(_onPosition);
    PlayerWindowDanmakuRules.ensure();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _timeline.clear();
    _requested.clear();
    _controller = null;
    super.dispose();
  }

  void _onPosition(Duration position) {
    if (!mounted || !widget.visible) return;
    final controller = _controller;
    if (controller == null) return;

    final ms = position.inMilliseconds;
    final aligned = ms - ms % 100;
    if (aligned == _lastAdded) return;
    _lastAdded = aligned;

    _ensureSegment(ms);

    final items = _timeline[aligned];
    if (items == null) return;
    for (final elem in items) {
      controller.addDanmaku(
        DanmakuContentItem<Object>(
          elem.content,
          color: DmUtils.decimalToColor(elem.color),
          type: DmUtils.getPosition(elem.mode),
        ),
      );
    }
  }

  void _ensureSegment(int positionMs) {
    final cid = widget.cid;
    if (cid == null || cid == 0) return;
    final segment = DmUtils.calcSegment(positionMs);
    if (!_requested.add(segment)) return;

    DmGrpc.dmSegMobile(cid: cid, segmentIndex: segment + 1).then((res) {
      if (!mounted) return;
      if (res case Success(:final response)) {
        for (final elem in response.elems) {
          if (PlayerWindowDanmakuRules.blocked(elem.content)) continue;
          final pos = elem.progress ~/ 100 * 100;
          (_timeline[pos] ??= <DanmakuElem>[]).add(elem);
        }
      } else {
        _requested.remove(segment);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cid = widget.cid;
    return IgnorePointer(
      child: AnimatedOpacity(
        // 与主窗口同一份不透明度设置；关弹幕时归零，不销毁画布
        opacity: widget.visible && cid != null && cid != 0
            ? Pref.danmakuOpacity.clamp(0.1, 1.0).toDouble()
            : 0,
        duration: const Duration(milliseconds: 120),
        child: LayoutBuilder(
          builder: (context, constraints) => DanmakuScreen<Object>(
            createdController: (controller) => _controller = controller,
            // 倍速播放时弹幕跟着加速，和主窗口一致
            option: DanmakuOptions.get(
              notFullscreen: true,
              speed: widget.player.state.rate <= 0
                  ? 1.0
                  : widget.player.state.rate,
            ),
            size: Size(constraints.maxWidth, constraints.maxHeight),
          ),
        ),
      ),
    );
  }
}

/// 子窗口的弹幕屏蔽规则：B 站账号云端屏蔽规则里的关键词与正则。
///
/// 云端规则一次拉取、进程内缓存；未登录或请求失败时退化为「只按屏蔽类型」。
/// 用户维度的规则用不上——gRPC 返回的弹幕只有 midHash，没有可比的 UID。
abstract final class PlayerWindowDanmakuRules {
  static List<String> _keywords = const [];
  static List<RegExp> _regexes = const [];
  static bool _loaded = false;
  static Future<void>? _loading;

  static Future<void> ensure() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  static Future<void> _load() async {
    try {
      final res = await DanmakuFilterHttp.danmakuFilter();
      if (res case Success(:final response)) {
        final keywords = <String>[];
        for (final rule in response.rule) {
          final word = rule.filter.trim();
          if (word.isNotEmpty) keywords.add(word);
        }
        _keywords = keywords;
        final regexes = <RegExp>[];
        for (final rule in response.rule1) {
          try {
            regexes.add(RegExp(rule.filter));
          } catch (_) {
            // 单条规则写坏不影响其它规则
          }
        }
        _regexes = regexes;
      }
    } catch (_) {
      // 未登录 / 网络异常：不屏蔽关键词
    }
    _loaded = true;
  }

  static bool blocked(String content) {
    if (content.isEmpty) return false;
    if (_keywords.isNotEmpty) {
      final lower = content.toLowerCase();
      for (final word in _keywords) {
        if (lower.contains(word.toLowerCase())) return true;
      }
    }
    for (final regex in _regexes) {
      if (regex.hasMatch(content)) return true;
    }
    return false;
  }
}
