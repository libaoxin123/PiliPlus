import 'package:PiliPlus/pages/main/view.dart';
import 'package:PiliPlus/pages/player_window/view.dart';
import 'package:PiliPlus/pages/tabs/view.dart';
import 'package:PiliPlus/utils/tabs_storage.dart';
import 'package:material_ui/material_ui.dart';

/// 入口闸门：独立播放子窗口走播放器，其余保持原逻辑
/// （开启标签工作区进 TabsView，否则原 MainApp）。
class TabsGate extends StatelessWidget {
  const TabsGate({super.key});

  @override
  Widget build(BuildContext context) {
    return PlayerWindowGate(
      fallback: TabsStorage.enabled ? const TabsView() : const MainApp(),
    );
  }
}
