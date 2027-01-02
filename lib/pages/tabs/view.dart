import 'package:PiliPlus/common/widgets/route_aware_mixin.dart';
import 'package:PiliPlus/pages/tabs/controller.dart';
import 'package:PiliPlus/pages/tabs/tab_history_observer.dart';
import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:PiliPlus/pages/tabs/tab_route_resolver.dart';
import 'package:PiliPlus/pages/tabs/tabs_routes.dart';
import 'package:PiliPlus/pages/tabs/widgets/player_dock.dart';
import 'package:PiliPlus/pages/tabs/widgets/tab_strip.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 桌面标签工作区：顶部标签条 + 每个标签一棵独立 Navigator。
///
/// 快捷键：Ctrl+T 新开一个未打开的页面、Ctrl+W 关闭当前标签、
/// Ctrl+Tab / Ctrl+Shift+Tab 前后切换、Ctrl+1~9 直跳、
/// Alt+← / Alt+→ 后退与前进。
///
/// 二级跳转（`Get.toNamed`）通过把 `Get.key` 指向活动标签的 Navigator
/// 收进标签栈：每个标签有自己的前进/返回历史，切走再切回还在原处。
class TabsView extends StatefulWidget {
  const TabsView({super.key});

  @override
  State<TabsView> createState() => _TabsViewState();
}

class _TabsViewState extends State<TabsView> {
  late final TabsController _controller = Get.put(TabsController());

  @override
  void initState() {
    super.initState();
    _controller.startNavigatorGuard();
  }

  static const List<LogicalKeyboardKey> _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
  ];

  void _openNextFree() {
    for (final destination in workspaceDestinations) {
      if (_controller.tabs.every((tab) => tab.route != destination.route)) {
        _controller.open(destination.route);
        return;
      }
    }
  }

  void _closeCurrent() {
    _controller.closeAt(_controller.activeIndex.value);
  }

  void _stepTab(int step) {
    final length = _controller.tabs.length;
    if (length < 2) return;
    final next = (_controller.activeIndex.value + step) % length;
    _controller.select(next < 0 ? next + length : next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyT, control: true):
                _openNextFree,
            const SingleActivator(LogicalKeyboardKey.keyW, control: true):
                _closeCurrent,
            // 浏览器习惯：Alt+← 后退、Alt+→ 前进
            const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
                _controller.goBack,
            const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
                _controller.goForward,
            const SingleActivator(LogicalKeyboardKey.tab, control: true): () =>
                _stepTab(1),
            const SingleActivator(
              LogicalKeyboardKey.tab,
              control: true,
              shift: true,
            ): () => _stepTab(-1),
            for (var index = 0; index < _digits.length; index++)
              SingleActivator(_digits[index], control: true): () =>
                  _controller.select(index),
          },
          child: Focus(
            autofocus: true,
            child: Obx(() {
              final tabs = _controller.tabs;
              if (tabs.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final index = _controller.activeIndex.value.clamp(
                0,
                tabs.length - 1,
              );
              final mode = _controller.mode.value;
              // 读 navTick：栈顶路由变了（比如进了视频页）要重算沉浸状态
              _controller.navTick.value;
              final immersive = _controller.isImmersive;
              // 播放坞只在宽窗口且当前不是视频页时出现；
              // 窄窗口里 380px 的侧栏会把画面挤成一条
              final wide = MediaQuery.sizeOf(context).width >= 1100;
              final dock = mode.showPlayerDock && wide && !immersive;
              return Column(
                children: [
                  if (mode.showStrip) TabStrip(controller: _controller),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          // 标签内容区比窗口窄（标签条、播放坞都会吃掉宽度），
                          // MediaQuery 得按真实可用尺寸重新下发，
                          // 否则视频页仍按整窗宽度排版，画面被裁切或被挤压
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final media = MediaQuery.of(context);
                              final size = constraints.biggest;
                              return MediaQuery(
                                data: size.isEmpty
                                    ? media
                                    : media.copyWith(size: size),
                                child: IndexedStack(
                                  index: index,
                                  children: [
                                    for (final tab in tabs)
                                      _TabContent(
                                        tab: tab,
                                        onNavChanged:
                                            _controller.notifyNavChanged,
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        if (dock)
                          const SizedBox(width: 380, child: PlayerDock()),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _TabContent extends StatelessWidget {
  const _TabContent({required this.tab, required this.onNavChanged});

  final WorkspaceTab tab;
  final VoidCallback onNavChanged;

  Route<dynamic> _route(RouteSettings settings) {
    return TabRouteResolver.build(settings) ??
        MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => _MissingRoute(route: settings.name ?? ''),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: tab.navigatorKey,
      onGenerateRoute: _route,
      onGenerateInitialRoutes: (_, initialRoute) => [
        _route(RouteSettings(name: initialRoute)),
      ],
      // GetObserver 让 Get.arguments / Get.routing 跟着标签栈走；
      // routeObserver 让 RouteAware 页面在标签内也能收到前后台事件
      observers: [
        routeObserver,
        GetObserver(null, Get.routing),
        TabHistoryObserver(tab: tab, onChanged: onNavChanged),
      ],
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
