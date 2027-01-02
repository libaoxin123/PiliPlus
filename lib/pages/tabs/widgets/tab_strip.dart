import 'package:PiliPlus/models/common/tabs/tab_mode.dart';
import 'package:PiliPlus/pages/tabs/controller.dart';
import 'package:PiliPlus/pages/batch_download/view.dart';
import 'package:PiliPlus/pages/tabs/tab_item.dart';
import 'package:PiliPlus/pages/tabs/tabs_routes.dart';
import 'package:PiliPlus/utils/tabs_storage.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 顶部标签条：切换 / 关闭 / 拖拽排序 / 新建 / 形态与上限。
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
          // 固定在左侧的后退 / 前进（Alt+← / Alt+→ 同效）
          _NavButton(
            controller: controller,
            tooltip: '后退 (Alt+←)',
            icon: Icons.arrow_back,
            forward: false,
          ),
          _NavButton(
            controller: controller,
            tooltip: '前进 (Alt+→)',
            icon: Icons.arrow_forward,
            forward: true,
          ),
          Expanded(
            child: Obx(
              () => ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                itemCount: controller.tabs.length,
                onReorderItem: controller.move,
                itemBuilder: (context, index) => ReorderableDragStartListener(
                  key: ValueKey(controller.tabs[index].id),
                  index: index,
                  child: _TabChip(
                    tab: controller.tabs[index],
                    selected: controller.activeIndex.value == index,
                    onTap: () => controller.select(index),
                    onClose: controller.tabs.length > 1
                        ? () => controller.closeAt(index)
                        : null,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '新建标签 (Ctrl+T)',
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
              PopupMenuItem(
                value: 'max',
                child: Text('标签数量上限（当前 ${controller.maxTabs.value}）'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'batch',
                child: Text('批量下载稍后再看'),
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
    if (value == 'batch') {
      Get.to(() => const BatchDownloadPage());
      return;
    }
    if (value == 'disable') {
      TabsStorage.setEnabled(false);
      SmartDialog.showToast('已关闭，重启后回到单页面模式');
      return;
    }
    if (value == 'max') {
      final next = controller.maxTabs.value >= 10
          ? 2
          : controller.maxTabs.value + 1;
      controller.setMaxTabs(next);
      SmartDialog.showToast('标签上限：$next');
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
                  Icon(
                    destination.icon,
                    size: 15,
                    color: selected
                        ? theme.colorScheme.onSecondaryContainer
                        : theme.colorScheme.outline,
                  ),
                const SizedBox(width: 6),
                Text(
                  tab.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? theme.colorScheme.onSecondaryContainer
                        : null,
                  ),
                ),
                if (onClose != null)
                  IconButton(
                    iconSize: 13,
                    visualDensity: VisualDensity.compact,
                    tooltip: '关闭标签 (Ctrl+W)',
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

/// 标签条左侧固定的小箭头：不可用时置灰。
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.controller,
    required this.tooltip,
    required this.icon,
    required this.forward,
  });

  final TabsController controller;
  final String tooltip;
  final IconData icon;
  final bool forward;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // 读一下 navTick，导航变化时按钮状态才会跟着刷新
      controller.navTick.value;
      final enabled = forward ? controller.canGoForward : controller.canGoBack;
      return IconButton(
        tooltip: tooltip,
        iconSize: 16,
        visualDensity: VisualDensity.compact,
        onPressed: enabled
            ? (forward ? controller.goForward : controller.goBack)
            : null,
        icon: Icon(icon),
      );
    });
  }
}
