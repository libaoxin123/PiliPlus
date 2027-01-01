# 三功能改造计划

基线：本仓库是 [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus) 的 fork，GPL-3.0。
技术栈：Flutter 3.50.4 / Dart ≥3.14、GetX、media_kit 1.1.11、hive_ce、dio、dlna_dart、canvas_danmaku、window_manager ^0.7.2。
目标平台：Android / iOS / Pad / Windows / Linux / macOS（仓库内 windows、linux、macos、ios 目录已齐备）。

参考实现：[BiliSail（哔帆）](https://github.com/CKopoer/BiliSail)，同为 Flutter/Dart，可移植交互与结构；
**不引入任何 Kotlin/Compose 代码**（bdFun / BiliPai 只作行为参考）。

## 分支

| 分支 | 内容 | 状态 |
|---|---|---|
| `main` | 只做上游同步，功能一律不直接提交 | — |
| `feat/tabs` | 单 / 双 / 多标签 | 待开发 |
| `feat/player-window` | 桌面独立播放窗口 | 待开发 |
| `feat/batch-download` | 批量下载 MP4 / MKV / 分轨 | 待开发 |

每批一个分支、一个 PR，合并前跑 `flutter analyze` 与回归清单。

## 通用工程约束

1. 先读后写：动手前读 `pubspec.yaml`、`lib/router/app_pages.dart`、`lib/pages/main/`、
   `lib/plugin/pl_player/controller.dart`、`lib/utils/storage_pref.dart`，先输出改动计划。
2. 最小改动：优先新增文件；不重排路由、不动 `assets/shaders/`；
   必须改上游高频文件时先给 diff 预览并逐行说明。
3. 锁版本：不改已有依赖版本，尤其 media_kit / canvas_danmaku / audio_service 的 git ref。
4. 零原生：不引入 Kotlin/Java/Dex，不用 MethodChannel 去连 bdFun / BiliPai。
5. 默认关闭：新功能挂设置页、默认 off，pref key 沿用 `lib/utils/storage_pref.dart` 命名习惯。
6. 收尾：`flutter analyze` 零 error → 列改动文件与回归点 → 单 commit（`feat(scope): 中文描述`）。
7. 不删除现有功能，不 force push。

## 批次 A · 单 / 双 / 多标签（feat/tabs）

范围：桌面端（Windows / Linux / macOS）增加单标签、双标签、多标签浏览；移动端维持单栈体验不变。

- 新增 `lib/pages/tabs/controller.dart`、`view.dart`、`widgets/tab_strip.dart`。
- 每标签一个 `GlobalKey<NavigatorState>`，用嵌套 Navigator 承载现有页面；业务页面零重写。
- 路由改造只在 `lib/router/app_pages.dart` 加「标签内白名单」：首页 / 搜索 / 视频 / 番剧 / 动态 / 直播 / 空间进标签；
  登录、设置、全屏播放、WebView 走根 Navigator。
- 设置项：`标签模式`（单 / 双 / 多）、`多标签上限`（2–10，默认 5）；移动端整块隐藏。
- 标签条：可关闭、可拖拽排序、双击新建；标签与会话栈持久化到 hive，重启恢复。
- 双标签模式右侧预留播放区占位 `PlayerDockPlaceholder`，由批次 B 接入。

验收：桌面开 3 个标签来回切、关一个、重启恢复；移动端逐屏行为与改动前一致；analyze 干净。

## 批次 B · 桌面独立播放窗口（feat/player-window）

范围：双标签模式下视频在独立窗口播放，主窗口可继续浏览；关窗停止播放并写回进度。

- `window_manager` 只能管单窗口尺寸 / 位置，**创建第二窗口需 `desktop_multi_window`**（独立 engine）。
- 两个 engine 各有独立 GetX 容器，状态不共享，只通过 `invokeMethod` 传：
  `aid / bvid / cid / epid / 起始进度 / 弹幕开关 / 画质`。
- 播放器复用 `lib/plugin/pl_player`，不复制其 controller 逻辑；第二窗口只放画面 + 极简控制条。
- 若 `desktop_multi_window` 与 media_kit 1.1.11 冲突，停止并回报，禁止自行降级 media_kit。
- 窗口标题跟随视频标题；支持拖到第二屏、窗口内全屏；主窗口点新视频时切换内容而非新开窗口。

验收：双屏拖动、全屏、暂停同步、关窗续播；单标签模式行为不变。

## 批次 C · 批量下载 MP4 / MKV / 分轨（feat/batch-download）

范围：收藏夹、合集、分 P、搜索结果、UP 投稿多选批量下载，三种输出格式。

- 新增 `lib/pages/download/controller.dart`、`view.dart`；
  `lib/utils/download/task_queue.dart`、`segment_fetch.dart`、`muxer.dart`、`naming.dart`。
- 队列：并发默认 3（可设 1–5）、失败指数退避重试 3 次、任务状态持久化到 hive、重启续传。
- 合轨依赖**系统 ffmpeg**：探测 PATH 与常见路径（Windows 同目录 `ffmpeg.exe`、Linux `/usr/bin/ffmpeg`）；
  探测不到自动降级「仅分轨」并在 UI 明示原因；MKV 选项置灰。
- 命名：`{UP名}/{标题}/{分P号}-{分P标题}.{ext}`；番剧 `{番剧名}/S{季}E{集}-{标题}`；过滤非法字符与超长路径。
- 下载目录用 path_provider 的系统下载目录，设置页可改。
- 严禁引入 `ffmpeg_kit`（包体 +60–80MB）。

验收：50 个分 P 入队 → 杀进程 → 重启续传完成；无 ffmpeg 环境降级可见；三格式各成功一次；包体增量 < 2MB。

## 回归清单

- 首页推荐加载、下拉刷新、视频详情进播放、返回。
- 弹幕加载与开关、倍速、画质切换、全屏进出。
- 直播进房退出、动态页、私信打开。
- Android 冷启动到首页、后台播放、画中画。
- 桌面窗口缩放、最小化、系统媒体控制。

## 已知翻车点

1. 两个 engine ≠ 一份状态：别指望第二窗口共享 GetX controller。
2. 嵌套 Navigator 与根路由混用：白名单划不干净会出现返回键错乱、全屏被标签条盖住。
3. ffmpeg 属外部依赖：内置会让 Windows 包涨 60–80MB，只检测不外带。
4. 上游高频文件：`app_pages.dart`、`pages/main`、`pages/home`、`pl_player/controller.dart`，改得越多 rebase 越痛。
5. 别顺手升依赖：media_kit 与 canvas_danmaku 都是私有 fork，升级等于换播放内核。

## 许可

本项目沿用上游 GPL-3.0，公开仓库需保留 `LICENSE` 与 README 致谢；发布 Release 时附对应源码。
