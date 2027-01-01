import 'package:PiliPlus/models/common/tabs/tab_mode.dart';
import 'package:PiliPlus/pages/tabs/controller.dart';
import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:PiliPlus/pages/tabs/tabs_routes.dart';
import 'package:PiliPlus/pages/tabs/widgets/player_dock.dart';
import 'package:PiliPlus/pages/tabs/widgets/tab_strip.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 桌面标签工作区：顶部标签条 + 每个标签一棵独立 Navigator。
///
/// 说明：二级跳转（Get.toNamed）目前仍落在根 Navigator，标签内的会话栈只到一级页面。
class TabsView extends StatefulWidget {
  const TabsView({super.key});

  @override
  State<TabsView> createState() => _TabsViewState();
}

class _TabsViewState extends State<TabsView> {
  late final TabsController _controller = Get.put(TabsController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Obx(() {
          final tabs = _controller.tabs;
          if (tabs.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          final index = _controller.activeIndex.value.clamp(0, tabs.length - 1);
          final mode = _controller.mode.value;
          return Column(
            children: [
              if (mode.showStrip) TabStrip(controller: _controller),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: IndexedStack(
                        index: index,
                        children: [
                          for (final tab in tabs) _TabContent(tab: tab),
                        ],
                      ),
                    ),
                    if (mode.showPlayerDock)
                      const SizedBox(width: 380, child: PlayerDock()),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _TabContent extends StatelessWidget {
  const _TabContent({required this.tab});

  final WorkspaceTab tab;

  @override
  Widget build(BuildContext context) {
    final destination = destinationOf(tab.route);
    return Navigator(
      key: tab.navigatorKey,
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => destination?.builder() ?? _MissingRoute(route: tab.route),
      ),
    );
  }
}

class _MissingRoute extends StatelessWidget {
  const _MissingRoute({required this.route});

  final String route;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('未注册的标签页面：$route'),
    );
  }
}
