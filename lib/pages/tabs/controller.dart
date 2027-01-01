import 'package:PiliPlus/models/common/tabs/tab_mode.dart';
import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:PiliPlus/pages/tabs/tabs_routes.dart';
import 'package:PiliPlus/utils/tabs_storage.dart';
import 'package:get/get.dart';

/// 标签工作区的状态与持久化。
class TabsController extends GetxController {
  final RxList<WorkspaceTab> tabs = <WorkspaceTab>[].obs;
  final RxInt activeIndex = 0.obs;
  final Rx<TabMode> mode = TabsStorage.mode.obs;
  final RxInt maxTabs = TabsStorage.maxCount.obs;

  int _seq = 0;

  @override
  void onInit() {
    super.onInit();
    _restore();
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
    }
  }

  /// 打开（或切到）某个页面的标签。
  WorkspaceTab? open(String route) {
    final destination = destinationOf(route);
    if (destination == null) return null;

    final existIndex = tabs.indexWhere((tab) => tab.route == route);
    if (existIndex >= 0) {
      activeIndex.value = existIndex;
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
    return tab;
  }

  void select(int index) {
    if (index >= 0 && index < tabs.length) {
      activeIndex.value = index;
    }
  }

  void closeAt(int index) {
    if (tabs.length <= 1 || index < 0 || index >= tabs.length) return;
    tabs.removeAt(index);
    if (activeIndex.value >= tabs.length) {
      activeIndex.value = tabs.length - 1;
    }
    _save();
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
