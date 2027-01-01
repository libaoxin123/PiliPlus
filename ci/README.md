# ci

`analyze.log` 由 `.github/workflows/ci-analyze.yml` 自动生成并提交，
记录每次推送时 `flutter pub get` + `flutter analyze` 的真实输出，
用来在没有本地 Flutter 3.50.4 的环境里定位编译错误。

不要手动编辑。
