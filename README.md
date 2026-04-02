# ChronoNote

ChronoNote 是一个 Android-first 的 Flutter 便签应用，目标是还原纸张式便签的浏览、编辑和分类体验，并在移动端提供更贴近原生系统的沉浸式界面。

## 技术栈

- Flutter 3.41
- Dart 3.11
- flutter_riverpod
- go_router
- sqflite
- image_picker
- url_launcher

## 已实现能力

- 首页、编辑页、设置页、分类弹层的完整主流程
- SQLite 本地持久化
- 新建便签、自动保存、返回前强制保存、空白便签自动清理
- 首页便签列表支持纸张式卡片样式、相对时间加具体时间展示
- 列表搜索、置顶、收藏、更新时间展示
- 分类筛选、分类分配、分类管理弹层
- 图片插入、预览、删除、长按拖拽调整位置
- 图片按原始比例显示，并将占位高度吸附到整数行，保证图片后的文字与纸张背景线对齐
- 编辑器轻量富文本能力
- 标题、居中、列表、粗体、引用、待办
- 链接识别与外跳
- 顶栏与状态栏沉浸式显示，并适配底部手势条区域

## 当前边界

- 仅面向 Android 首版场景
- 不包含账号体系、云同步、真实分享和回收站恢复
- 图片不支持缩放、裁剪和多列排版
- 编辑器是受控的轻量富文本模型，不是通用复杂文档编辑器

## 项目结构

```text
lib/
  app/        启动入口、路由、Provider 装配
  data/       SQLite、Repository 实现
  domain/     实体模型与抽象接口
  features/   列表、编辑、设置、分类等页面与交互
  shared/     主题、间距、颜色、工具函数
test/         核心单测与界面测试
```

## 本地运行

```bash
flutter pub get
flutter run
```

## 检查与测试

```bash
flutter analyze
flutter test
```

当前仓库已包含这些测试：

- `test/date_time_utils_test.dart`
- `test/editor_block_test.dart`
- `test/notes_list_screen_test.dart`
- `test/summary_utils_test.dart`

## 编码要求

- 所有文件读写统一使用 UTF-8 无 BOM
- PowerShell 写入前先执行 `chcp 65001`
- 出现中文乱码时，必须先确认原文，再进行替换
