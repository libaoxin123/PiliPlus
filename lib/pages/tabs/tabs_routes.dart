import 'package:PiliPlus/pages/download/download/view.dart';
import 'package:PiliPlus/pages/dynamics/view.dart';
import 'package:PiliPlus/pages/fav/view.dart';
import 'package:PiliPlus/pages/follow/view.dart';
import 'package:PiliPlus/pages/history/view.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/hot/view.dart';
import 'package:PiliPlus/pages/later/view.dart';
import 'package:PiliPlus/pages/search/view.dart';
import 'package:material_ui/material_ui.dart';

/// 可以放进标签页的一级页面（限无必填参数的页面）。
class WorkspaceDestination {
  const WorkspaceDestination({
    required this.route,
    required this.title,
    required this.icon,
    required this.builder,
  });

  final String route;
  final String title;
  final IconData icon;
  final Widget Function() builder;
}

final List<WorkspaceDestination> workspaceDestinations = [
  WorkspaceDestination(
    route: '/home',
    title: '首页',
    icon: Icons.home_outlined,
    builder: () => const HomePage(),
  ),
  WorkspaceDestination(
    route: '/hot',
    title: '热门',
    icon: Icons.whatshot_outlined,
    builder: () => const HotPage(),
  ),
  WorkspaceDestination(
    route: '/search',
    title: '搜索',
    icon: Icons.search_outlined,
    builder: () => const SearchPage(),
  ),
  WorkspaceDestination(
    route: '/dynamics',
    title: '动态',
    icon: Icons.dynamic_feed_outlined,
    builder: () => const DynamicsPage(),
  ),
  WorkspaceDestination(
    route: '/follow',
    title: '关注',
    icon: Icons.group_outlined,
    builder: () => const FollowPage(),
  ),
  WorkspaceDestination(
    route: '/fav',
    title: '收藏',
    icon: Icons.star_outline,
    builder: () => const FavPage(),
  ),
  WorkspaceDestination(
    route: '/history',
    title: '历史',
    icon: Icons.history,
    builder: () => const HistoryPage(),
  ),
  WorkspaceDestination(
    route: '/later',
    title: '稍后再看',
    icon: Icons.watch_later_outlined,
    builder: () => const LaterPage(),
  ),
  WorkspaceDestination(
    route: '/download',
    title: '下载',
    icon: Icons.download_outlined,
    builder: () => const DownloadPage(),
  ),
];

/// 会自己占满屏幕的沉浸式页面：进标签后要给它们整块画面，
/// 播放坞这类侧栏必须让位，否则窄窗口里视频会被压成一条。
const Set<String> immersiveRoutes = {
  '/videoV',
  '/liveRoom',
  '/videoWeb',
  '/ssWeb',
};

WorkspaceDestination? destinationOf(String route) {
  for (final destination in workspaceDestinations) {
    if (destination.route == route) return destination;
  }
  return null;
}
