import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 标签内 Navigator 的路由解析。
///
/// 直接复用 GetX 自己的 `PageRedirect`，所以参数注入（`Get.parameters`）、
/// Binding、中间件、`settings.arguments` 与根 Navigator 上的行为完全一致，
/// 标签只是换了一个 Navigator 承载而已。
abstract final class TabRouteResolver {
  /// 解析失败返回 null，由调用方兜底（例如显示"未注册的页面"）。
  static Route<dynamic>? build(RouteSettings settings) {
    final name = settings.name;
    if (name == null || name.isEmpty) return null;
    // 入口路由不放进标签，否则会在标签里再套一层工作区
    if (name == '/') return null;
    if (Get.routeTree.matchRoute(name).route == null) return null;
    return PageRedirect(settings: settings).page<dynamic>();
  }
}
