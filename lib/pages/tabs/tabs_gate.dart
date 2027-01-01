import 'package:PiliPlus/pages/main/view.dart';
import 'package:PiliPlus/pages/tabs/view.dart';
import 'package:PiliPlus/utils/tabs_storage.dart';
import 'package:material_ui/material_ui.dart';

/// 入口闸门：开启标签工作区时进入 TabsView，否则保持原 MainApp 不变。
class TabsGate extends StatelessWidget {
  const TabsGate({super.key});

  @override
  Widget build(BuildContext context) {
    return TabsStorage.enabled ? const TabsView() : const MainApp();
  }
}
