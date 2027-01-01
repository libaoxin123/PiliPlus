import 'package:PiliPlus/models/common/tabs/tab_mode.dart';
import 'package:PiliPlus/pages/tabs/controller.dart';
import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:PiliPlus/pages/tabs/tabs_routes.dart';
import 'package:PiliPlus/utils/tabs_storage.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 顶部标签条：切换 / 关闭 / 新建 / 形态切换。
class TabStrip extends StatelessWidget {
  const TabStrip({super.key, required this.controller});

  final TabsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Obx(
              () => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < controller.tabs.length; i++)
                      _TabChip(
                        tab: controller.tabs[i],
                        selected: controller.activeIndex.value == i,
                        onTap: () => controller.select(i),
                        onClose: controller.tabs.length > 1
                            ? () => controller.closeAt(i)
                            : null,
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '新建标签',
            iconSize: 18,
            icon: const Icon(Icons.add),
            onPressed: () => _newTab(context),
          ),
          PopupMenuButton<String>(
            tooltip: '标签设置',
            iconSize: 18,
            icon: const Icon(Icons.more_horiz),
            onSelected: (value) => _onMenu(context, value),
            itemBuilder: (_) => [
              for (final mode in TabMode.values)
                CheckedPopupMenuItem(
                  value: 'mode:${mode.index}',
                  checked: controller.mode.value == mode,
                  child: Text(mode.label),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'disable',
                child: Text('关闭标签工作区（重启生效）'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _newTab(BuildContext context) {
    final available = [
      for (final destination in workspaceDestinations)
        if (controller.tabs.every((tab) => tab.route != destination.route))
          destination,
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('新建标签'),
        children: available.isEmpty
            ? const [
                SimpleDialogOption(child: Text('没有可用的页面')),
              ]
            : [
                for (final destination in available)
                  SimpleDialogOption(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      controller.open(destination.route);
                    },
                    child: Row(
                      children: [
                        Icon(destination.icon, size: 18),
                        const SizedBox(width: 12),
                        Text(destination.title),
                      ],
                    ),
                  ),
              ],
      ),
    );
  }

  void _onMenu(BuildContext context, String value) {
    if (value == 'disable') {
      TabsStorage.setEnabled(false);
      SmartDialog.showToast('已关闭，重启后回到单页面模式');
      return;
    }
    if (value.startsWith('mode:')) {
      final index = int.tryParse(value.substring(5));
      if (index != null && index >= 0 && index < TabMode.values.length) {
        controller.setMode(TabMode.values[index]);
      }
    }
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.tab,
    required this.selected,
    required this.onTap,
    this.onClose,
  });

  final WorkspaceTab tab;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destination = destinationOf(tab.route);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      child: Material(
        color: selected
            ? theme.colorScheme.secondaryContainer
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(left: 10, right: 4),
            child: Row(
              children: [
                if (destination != null)
                  Icon(destination.icon, size: 15, color: selected ? theme.colorScheme.onSecondaryContainer : theme.colorScheme.outline),
                const SizedBox(width: 6),
                Text(
                  tab.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected ? theme.colorScheme.onSecondaryContainer : null,
                  ),
                ),
                if (onClose != null)
                  IconButton(
                    iconSize: 13,
                    visualDensity: VisualDensity.compact,
                    tooltip: '关闭标签',
                    icon: const Icon(Icons.close),
                    onPressed: onClose,
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
