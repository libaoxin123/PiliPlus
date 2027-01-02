import 'package:PiliPlus/models/common/tabs/tab_mode.dart';
import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:PiliPlus/pages/tabs/tabs_navigator.dart';
import 'package:PiliPlus/pages/tabs/tabs_routes.dart';
import 'package:PiliPlus/utils/tabs_storage.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';

/// 标签工作区的状态与持久化。
class TabsController extends GetxController {
  final RxList<WorkspaceTab> tabs = <WorkspaceTab>[].obs;
  final RxInt activeIndex = 0.obs;
  final Rx<TabMode> mode = TabsStorage.mode.obs;
  final RxInt maxTabs = TabsStorage.maxCount.obs;

  /// 每帧导航变化（push / pop / 前进）时自增，标签条据此刷新前进后退按钮。
  final RxInt navTick = 0.obs;

  int _seq = 0;
  bool _disposed = false;
  bool _guarding = false;

  @override
  void onInit() {
    super.onInit();
    _restore();
    startNavigatorGuard();
  }

  @override
  void onClose() {
    _disposed = true;
    TabsNavigator.pointToRoot();
    super.onClose();
  }

  /// 把 GetX 的无 context 导航指向当前活动标签。
  ///
  /// 之后所有 `Get.toNamed` / `Get.back` 都作用在标签自己的 Navigator 上，
  /// 二级页面自然收进标签栈。
  void syncActiveNavigator() {
    final list = tabs;
    if (list.isEmpty) {
      TabsNavigator.pointToRoot();
      return;
    }
    final index = activeIndex.value.clamp(0, list.length - 1);
    TabsNavigator.pointTo(list[index]);
  }

  /// 每帧校正一次指针：GetMaterialApp 重建（切主题、换语言）会把
  /// `Get.key` 拨回根 Navigator，不校正的话二级页又会整屏盖住标签条。
  void startNavigatorGuard() {
    if (_guarding || _disposed) return;
    _guarding = true;
    _guard();
  }

  void _guard() {
    if (_disposed) return;
    syncActiveNavigator();
    SchedulerBinding.instance.addPostFrameCallback((_) => _guard());
  }

  void _restore() {
    for (final item in TabsStorage.session) {
      final route = item['route'];
      if (route == null) continue;
      final destination = destinationOf(route);
      if (destination == null) continue;
      tabs.add(
        WorkspaceTab(
          id: 'tab${_seq++}',
          route: destination.route,
          title: item['title'] ?? destination.title,
        ),
      );
    }

    if (tabs.isEmpty) {
      open(workspaceDestinations.first.route);
    } else {
      activeIndex.value = 0;
      syncActiveNavigator();
    }
  }

  WorkspaceTab? get activeTab {
    final list = tabs;
    if (list.isEmpty) return null;
    return list[activeIndex.value.clamp(0, list.length - 1)];
  }

  bool get canGoBack => activeTab?.navigatorKey.currentState?.canPop() ?? false;

  bool get canGoForward => activeTab?.forwardStack.isNotEmpty ?? false;

  /// 活动标签是否正停在沉浸式页面（视频 / 直播 / 内嵌页）。
  bool get isImmersive => immersiveRoutes.contains(activeTab?.topRoute);

  void notifyNavChanged() => navTick.value++;

  void goBack() {
    final navigator = activeTab?.navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  void goForward() {
    final tab = activeTab;
    if (tab == null || tab.forwardStack.isEmpty) return;
    final settings = tab.forwardStack.removeLast();
    final name = settings.name;
    if (name == null) return;
    tab.restoringHistory = true;
    try {
      tab.navigatorKey.currentState?.pushNamed(
        name,
        arguments: settings.arguments,
      );
    } finally {
      tab.restoringHistory = false;
    }
    notifyNavChanged();
  }

  /// 打开（或切到）某个页面的标签。
  WorkspaceTab? open(String route) {
    final destination = destinationOf(route);
    if (destination == null) return null;

    final existIndex = tabs.indexWhere((tab) => tab.route == route);
    if (existIndex >= 0) {
      activeIndex.value = existIndex;
      syncActiveNavigator();
      return tabs[existIndex];
    }

    if (tabs.length >= maxTabs.value) {
      if (mode.value == TabMode.multi) return null;
      // 单/双标签：超出上限时替换最旧的标签
      tabs.removeAt(0);
    }

    final tab = WorkspaceTab(
      id: 'tab${_seq++}',
      route: destination.route,
      title: destination.title,
    );
    tabs.add(tab);
    activeIndex.value = tabs.length - 1;
    _save();
    // 新标签的 Navigator 还没挂载，指针留到下帧校正
    return tab;
  }

  void select(int index) {
    if (index >= 0 && index < tabs.length) {
      activeIndex.value = index;
      syncActiveNavigator();
    }
  }

  void closeAt(int index) {
    if (tabs.length <= 1 || index < 0 || index >= tabs.length) return;
    tabs.removeAt(index);
    if (activeIndex.value >= tabs.length) {
      activeIndex.value = tabs.length - 1;
    }
    _save();
    // 关掉的正好是指针所在标签时立刻改指，别让导航落到已销毁的 Navigator 上
    syncActiveNavigator();
  }

  void move(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= tabs.length) return;
    if (newIndex < 0 || newIndex >= tabs.length) return;
    final tab = tabs.removeAt(oldIndex);
    tabs.insert(newIndex, tab);
    _save();
  }

  void setMode(TabMode value) {
    mode.value = value;
    TabsStorage.setMode(value);
    syncActiveNavigator();
    if (value == TabMode.single) {
      while (tabs.length > 1) {
        tabs.removeLast();
      }
      activeIndex.value = 0;
    }
    _save();
  }

  void setMaxTabs(int value) {
    maxTabs.value = value.clamp(2, 10).toInt();
    TabsStorage.setMaxCount(maxTabs.value);
  }

  void _save() {
    TabsStorage.setSession([
      for (final tab in tabs) {'route': tab.route, 'title': tab.title},
    ]);
  }
}
