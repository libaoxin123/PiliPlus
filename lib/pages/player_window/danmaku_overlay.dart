import 'dart:async';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/grpc/dm.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/utils/danmaku_utils.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

/// 独立播放窗口里的弹幕层。
///
/// 不复用 PlDanmaku：它强依赖主窗口的 PlPlayerController（单例、GetX 状态、
/// 过滤器、发送等）。这里按 cid 分段自己拉取，只保留最核心的渲染与时间轴。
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

  /// 按 100ms 对齐的播放位置 -> 该刻要上屏的弹幕。
  final Map<int, List<DanmakuElem>> _timeline = {};
  final Set<int> _requested = {};

  int _lastAdded = -1;

  @override
  void initState() {
    super.initState();
    _posSub = widget.player.stream.position.listen(_onPosition);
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
        opacity: widget.visible && cid != null && cid != 0 ? 1 : 0,
        duration: const Duration(milliseconds: 120),
        child: LayoutBuilder(
          builder: (context, constraints) => DanmakuScreen<Object>(
            createdController: (controller) => _controller = controller,
            option: DanmakuOptions.get(notFullscreen: true),
            size: Size(constraints.maxWidth, constraints.maxHeight),
          ),
        ),
      ),
    );
  }
}
