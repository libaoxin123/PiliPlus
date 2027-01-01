# 本地/CI 构建说明（Fork 必读）

## 结论先说

PiliPlus 不是"随便装个 Flutter 就能跑"的项目。它在 `lib/scripts/` 下维护了 20 多个 `.patch` 文件，构建前必须把这些补丁打进 **Flutter SDK 自身** 以及 pub 缓存里的 `material_ui`、`cupertino_ui`，由 `lib/scripts/patch.ps1` 完成。

不打补丁直接 `flutter analyze`，会在上游代码（`common/widgets/flutter/dyn_tab_bar.dart`、`common/widgets/scaffold/mini_scaffold.dart`、`common/widgets/draggable_sheet/dyn.dart` 等）里报出 150+ 条 `undefined_class` / `extends_non_class` / `undefined_method`。这些报错跟业务代码无关，是 SDK 缺补丁导致的假错误。

## 版本与步骤（实测）

- Flutter：必须是 `3.47.9`（`pubspec.yaml` 里 `environment: flutter: 3.47.9` 是精确约束，换成 3.50.x 会直接 `version solving failed`）。
- Dart：3.13.7（随 3.47.9 附带）。
- 步骤：

```bash
# 1) 准备 3.47.9 的 SDK（要保留 .git，patch.ps1 会 git apply / git reset）
git clone -b 3.47.9 --depth 1 https://github.com/flutter/flutter.git $HOME/flutter

# 2) 拉依赖
flutter pub get

# 3) 打补丁（GITHUB_WORKSPACE 指向仓库根，FLUTTER_ROOT 指向 SDK）
export FLUTTER_ROOT=$HOME/flutter
export GITHUB_WORKSPACE=$PWD
pwsh lib/scripts/patch.ps1 -platform linux     # windows / macos / android / ios 同理

# 4) 分析或构建
flutter analyze
flutter build linux --release
```

## 实测数据（在干净 3.47.9 + 完整补丁上）

| 状态 | `flutter analyze` 结果 |
| --- | --- |
| 官方 SDK，未打补丁 | 159 errors（全在上游 vendored widget 文件里） |
| 仅打 framework 补丁 | 76 errors（缺 material_ui 补丁） |
| framework + material_ui 1.11.0 补丁 | **0 errors，0 warnings，38 infos** |

注意：`pubspec.lock` 锁的是 `material_ui 1.11.0`，补丁要打进这个目录；pub 缓存里同时存在 1.14.0 之类的其他版本，别打错目录。

## 对 CI 的影响

`patch.ps1` 依赖两件事，写 workflow 时必须满足：

1. SDK 目录是 git 仓库（`git reset --hard HEAD` + `git apply`），所以要用 `subosito/flutter-action` 的 git 安装方式，而不是手工下载 tar.xz 解压。
2. `$env:FLUTTER_ROOT`、`$env:GITHUB_WORKSPACE` 有值；Actions 默认给后者，前者由 flutter-action 设置。

`.github/workflows/build-desktop.yml` 已按这个顺序编排：checkout → flutter-action(3.47.9) → `pwsh lib/scripts/patch.ps1` → analyze / build。
