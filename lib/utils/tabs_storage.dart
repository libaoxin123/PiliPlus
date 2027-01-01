import 'dart:convert';

import 'package:PiliPlus/models/common/tabs/tab_mode.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';

/// 标签工作区的持久化读写。键名集中在这里，避免散落到各页面。
abstract final class TabsStorage {
  static const String keyEnabled = 'tabsWorkspaceEnabled';
  static const String keyMode = 'tabsWorkspaceMode';
  static const String keyMaxCount = 'tabsWorkspaceMaxCount';
  static const String keySession = 'tabsWorkspaceSession';

  /// 桌面端默认开启，移动端不启用。
  static bool get enabled => GStorage.setting.get(
    keyEnabled,
    defaultValue: PlatformUtils.isDesktop,
  );

  static void setEnabled(bool value) {
    GStorage.setting.put(keyEnabled, value);
  }

  static TabMode get mode {
    final index = GStorage.setting.get(keyMode, defaultValue: 0);
    return index >= 0 && index < TabMode.values.length
        ? TabMode.values[index]
        : TabMode.single;
  }

  static void setMode(TabMode value) {
    GStorage.setting.put(keyMode, value.index);
  }

  static int get maxCount {
    final value = GStorage.setting.get(keyMaxCount, defaultValue: 5);
    return value.clamp(2, 10);
  }

  static void setMaxCount(int value) {
    GStorage.setting.put(keyMaxCount, value.clamp(2, 10));
  }

  /// 上次会话的标签列表：[{'route': '/home', 'title': '首页'}]
  static List<Map<String, String>> get session {
    final raw = GStorage.setting.get(keySession);
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final item in list)
          if (item is Map)
            item.map((key, value) => MapEntry('$key', '$value')),
      ];
    } catch (_) {
      return const [];
    }
  }

  static void setSession(List<Map<String, String>> value) {
    GStorage.setting.put(keySession, jsonEncode(value));
  }
}
