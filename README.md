# 时光便签

时光便签是一个 Android-first 的 Flutter 便签应用，目标是还原纸张式便签的浏览、编辑和分类体验，并在移动端提供更贴近原生系统的沉浸式界面。

当前 Android 应用信息：

- 应用名：时光便签
- 包名：`org.shareus.chrononote`
- 版本：`1.0.7`

## 技术栈

- Flutter 3.41
- Dart 3.11
- flutter_riverpod
- share_plus
- go_router
- gal
- sqflite
- image_picker
- url_launcher

## 已实现能力

- 启动品牌页、首页、编辑页、回收站页、设置页、分类弹层的完整主流程
- SQLite 本地持久化
- 新建便签、自动保存、返回前强制保存、空白便签自动清理
- 首页便签列表支持纸张式卡片样式、相对时间加具体时间展示
- 列表搜索、置顶、收藏、更新时间展示
- 分类筛选、分类分配、分类管理弹层、分类下便签数量展示
- 图片插入、预览、删除、长按拖拽调整位置
- 图片按原始比例显示，并将占位高度吸附到整数行，保证图片后的文字与纸张背景线对齐
- 编辑器轻量富文本能力
- 标题、居中、列表、粗体、引用、待办
- 链接识别与外跳
- 回收站首版
- 删除便签进入回收站
- 回收站内恢复便签、永久删除便签
- 图片分享首版
- 编辑页底部分享面板
- 便签内容导出为图片预览、保存到系统相册、分享至其他应用
- 顶栏与状态栏沉浸式显示，并适配底部手势条区域

## 当前边界

- 仅面向 Android 首版场景
- 不包含账号体系、云同步
- 分享能力当前仅支持“作为图片分享”
- 回收站当前不包含“清空回收站”和自动过期清理
- 图片不支持缩放、裁剪和多列排版
- 编辑器是受控的轻量富文本模型，不是通用复杂文档编辑器

## 项目结构

```text
lib/
  app/        启动入口、路由、Provider 装配
  data/       SQLite、Repository 实现
  domain/     实体模型与抽象接口
  features/   启动、列表、编辑、分享、回收站、设置、分类等页面与交互
  shared/     主题、间距、颜色、工具函数
test/         核心单测与界面测试
```

## 本地运行

```bash
flutter pub get
flutter run
```

## 本地打包

### Debug 包

```bash
flutter build apk --debug
```

输出路径：

- `build/app/outputs/flutter-apk/app-debug.apk`

### Release APK

```bash
flutter build apk --release
```

输出路径：

- `build/app/outputs/flutter-apk/时光便签-v1.0.7.apk`

### Release AAB

```bash
flutter build appbundle --release
```

输出路径：

- `build/app/outputs/bundle/release/时光便签-v1.0.7.aab`

### Android 签名说明

当前工程已经支持两种 release 签名模式：

1. 本地没有配置正式签名时：
   会回退使用 debug signing，仅用于内部测试和功能验证。
2. 本地存在 `android/key.properties` 时：
   会自动使用正式 keystore 对 release APK/AAB 签名。

`android/key.properties` 格式如下：

```properties
storeFile=upload-keystore.jks
storePassword=你的_keystore_密码
keyAlias=你的_alias
keyPassword=你的_key_密码
```

说明：

- `storeFile` 路径相对于 `android/` 目录。
- 例如你可以把 keystore 放在 `android/upload-keystore.jks`。
- 不要把 keystore 和 `key.properties` 提交到仓库。

## 检查与测试

```bash
flutter analyze
flutter test
```

当前仓库已包含这些测试：

- `test/date_time_utils_test.dart`
- `test/editor_block_test.dart`
- `test/notes_list_screen_test.dart`
- `test/recycle_bin_repository_test.dart`
- `test/summary_utils_test.dart`

## GitHub Actions 打包发版

仓库已包含工作流：

- `.github/workflows/android-release.yml`

支持两种触发方式：

1. 手动触发：
   在 GitHub 仓库的 `Actions` 页面手动运行 `Android Release`
   这会执行检查、测试、打包并上传 workflow artifact，但不会自动创建 GitHub Release
2. Tag 触发：
   推送形如 `v1.0.7` 的 tag 后自动构建，并自动创建 GitHub Release

### Actions 会做什么

- 执行 `flutter pub get`
- 执行 `flutter analyze`
- 执行 `flutter test`
- 构建 release APK
- 构建 release AAB
- 上传构建产物为 workflow artifact
- 如果是 tag 触发，则自动发布 GitHub Release

### GitHub Secrets

如果你希望 Actions 生成正式签名的 release 包，请在仓库 `Settings > Secrets and variables > Actions` 中配置以下 secrets：

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_STORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

其中：

- `ANDROID_KEYSTORE_BASE64` 是你的 `.jks` / `.keystore` 文件经过 Base64 编码后的文本
- workflow 会在运行时自动还原 keystore，并生成 `android/key.properties`
- 如果你的 keystore 是 `PKCS12`，通常 `ANDROID_KEY_PASSWORD` 需要与 `ANDROID_STORE_PASSWORD` 保持一致

如果这些 secrets 没有配置：

- workflow 仍然可以构建 release 包
- 但会回退到 debug signing，仅适合测试，不建议直接对外发版

### Tag 发版示例

```bash
git push origin master
git tag v1.0.7
git push origin v1.0.7
```

推送后，GitHub Actions 会自动：

- 打包 `时光便签-v1.0.7.apk`
- 打包 `时光便签-v1.0.7.aab`
- 创建对应版本的 GitHub Release
- 把安装包和 AAB 附加到 Release

## 编码要求

- 所有文件读写统一使用 UTF-8 无 BOM
- PowerShell 写入前先执行 `chcp 65001`
- 出现中文乱码时，必须先确认原文，再进行替换
