import 'dart:async';

import 'package:PiliPlus/pages/player_window/player_window_service.dart';
import 'package:material_ui/material_ui.dart';

/// 双标签模式右侧的播放坞：把当前视频丢进独立窗口播放。
class PlayerDock extends StatefulWidget {
  const PlayerDock({super.key});

  @override
  State<PlayerDock> createState() => _PlayerDockState();
}

class _PlayerDockState extends State<PlayerDock> {
  Timer? _timer;
  bool _canOpen = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    // 播放状态没有统一暴露，用低频轮询判断"有没有可播的视频"。
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted || _busy) return;
    final canOpen = PlayerWindowService.snapshot() != null;
    if (canOpen != _canOpen) {
      setState(() => _canOpen = canOpen);
    }
  }

  Future<void> _open() async {
    setState(() => _busy = true);
    await PlayerWindowService.open();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supported = PlayerWindowService.isSupported;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.open_in_new,
              size: 34,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('独立播放窗口', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              supported
                  ? '把当前视频放进独立窗口播放，主窗口可以继续浏览和搜索。'
                  : '独立播放窗口只在桌面端提供。',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: supported && _canOpen && !_busy ? _open : null,
              icon: const Icon(Icons.launch, size: 18),
              label: Text(_canOpen ? '在独立窗口中打开' : '暂无正在播放的视频'),
            ),
          ],
        ),
      ),
    );
  }
}
