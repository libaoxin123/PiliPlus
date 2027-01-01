/// 标签工作区的三种形态。
enum TabMode {
  single('单标签'),
  dual('双标签'),
  multi('多标签');

  final String label;

  const TabMode(this.label);

  /// 是否显示顶部标签条
  bool get showStrip => this != TabMode.single;

  /// 是否右侧留出播放坞（批次 B 接入独立播放窗口）
  bool get showPlayerDock => this == TabMode.dual;
}
