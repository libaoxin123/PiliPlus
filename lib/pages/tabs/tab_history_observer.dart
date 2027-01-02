import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:material_ui/material_ui.dart';

/// 记录一个标签的前进历史。
///
/// 标签内的 Navigator 只保留回退栈，被 pop 掉的页面本来就直接销毁；
/// 这里把它们压进 [WorkspaceTab.forwardStack]，点"前进"时按原路由名重开，
/// 于是每个标签都有完整的 后退/前进 链，跟浏览器一致。
class TabHistoryObserver extends NavigatorObserver {
  TabHistoryObserver({required this.tab, required this.onChanged});

  final WorkspaceTab tab;
  final VoidCallback onChanged;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    final settings = route.settings;
    final name = settings.name;
    // 根路由不进前进链
    if (name != null && name != tab.route) {
      tab.forwardStack.add(settings);
    }
    tab.topRoute = previousRoute?.settings.name ?? tab.route;
    onChanged();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    // 正常情况下有新页面进来，原来的前进链就作废；
    // 但「点前进」本身也是一次 push，那种情况要保留剩下的链
    if (!tab.restoringHistory) {
      tab.forwardStack.clear();
    }
    tab.topRoute = route.settings.name ?? tab.topRoute;
    onChanged();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    if (route.settings.name == tab.topRoute) {
      tab.topRoute = previousRoute?.settings.name ?? tab.route;
    }
    onChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute?.settings.name == tab.topRoute) {
      tab.topRoute = newRoute?.settings.name ?? tab.route;
    }
    onChanged();
  }
}
