import 'package:material_ui/material_ui.dart';

/// 标签工作区里的一个标签，各自持有一棵独立的 Navigator。
class WorkspaceTab {
  WorkspaceTab({required this.id, required this.route, required this.title});

  final String id;
  final String route;
  String title;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
}
