import 'package:material_ui/material_ui.dart';

/// 标签工作区里的一个标签，各自持有一棵独立的 Navigator。
class WorkspaceTab {
  WorkspaceTab({required this.id, required this.route, required this.title});

  final String id;
  final String route;
  String title;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// 被 pop 掉的页面，按顺序压在这里，供"前进"重开。
  final List<RouteSettings> forwardStack = <RouteSettings>[];

  /// 正在执行"前进"（这次 push 不该清空 forwardStack）。
  bool restoringHistory = false;

  /// 当前栈顶路由名，用来判断这个标签是不是在放视频/直播这类沉浸页面。
  String? topRoute;
}
