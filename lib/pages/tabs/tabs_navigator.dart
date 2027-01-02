import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 标签工作区与 GetX 之间那根「当前导航目标」的指针。
///
/// GetX 的无 context 导航（`Get.toNamed` / `Get.back` / `Get.until` …）都打到
/// `Get.key` 指向的 Navigator 上。这里把 `Get.key` 指向**当前活动标签自己的**
/// Navigator，于是二级页面直接压进标签栈，返回也只影响该标签，标签之间互不干扰；
/// 标签关闭或工作区不启用时，再把指针拨回全应用的根 Navigator。
///
/// `GetMaterialApp` 每次重建都会把 `Get.key` 拨回根 Navigator，
/// 所以活动标签侧还要配合 `TabsController.startNavigatorGuard()` 每帧校正。
abstract final class TabsNavigator {
  /// 全应用根 Navigator 的 key，显式传给 `GetMaterialApp.navigatorKey`。
  ///
  /// 必须显式指定：不指定时 GetMaterialApp 每次重建都会拿"当前 Get.key"
  /// 当根 key，一旦指针正指向某个标签，就会和标签内的 Navigator 抢同一个
  /// GlobalKey。
  static final GlobalKey<NavigatorState> root = GlobalKey<NavigatorState>(
    debugLabel: 'shiyue root navigator',
  );

  /// 把无 context 导航指向这个标签。
  static void pointTo(WorkspaceTab tab) {
    final key = tab.navigatorKey;
    // 标签还没挂载（或已销毁）时不动指针，避免 contextless 导航抛异常
    if (key.currentState == null) return;
    if (identical(Get.key, key)) return;
    Get.addKey(key);
  }

  /// 把无 context 导航拨回根 Navigator。
  static void pointToRoot() {
    if (identical(Get.key, root)) return;
    Get.addKey(root);
  }
}
