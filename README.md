# 我的词本 (word_notes)

一个记录单词、缩写及其意思的个人速记 App。遇到不懂的词随手记下，随时搜索翻查。

## 功能（V1）

- 添加词条：单词/缩写 + 意思 + 类型 + 分类标签 + 备注
- 搜索：按词、意思或备注实时过滤
- 分类标签：按标签筛选词条
- 编辑/删除：修改或删除已记录的词条
- 本地存储：数据存在手机本地，断网可用

## 功能（V2）

- 复习卡片：点卡片翻面看意思，"再学一遍 / 记住了"调整掌握程度，掌握到 5 级即毕业
- 学习统计：总词条数、已掌握数、平均掌握度，以及掌握程度/类型/标签分布
- 例句字段：编辑页可填例句，复习翻面时显示

## 技术栈

- Flutter（一套代码，当前目标 Android）
- SQLite（sqflite）本地数据库
- Provider 状态管理

## 项目结构

```
lib/
├── main.dart              入口与全局组装
├── models/                数据模型（含 V2/V3 预留字段）
├── data/                  本地存储层（仓库接口 + 本地实现）
├── sync/                  云同步接口（预留，V1 空实现）
├── providers/             状态管理 / 业务逻辑
├── pages/                 页面（首页、编辑、详情）
└── widgets/               通用组件
```

## 后续扩展预留

数据模型已预留 `example`（例句）、`mastery`（掌握程度）、`createdAt/updatedAt` 字段，
云同步通过 `data/repository.dart` 抽象接口 + `sync/sync_service.dart` 预留。
未来加复习卡片、学习统计、云同步时无需改动页面层。

## 本地运行

```bash
flutter pub get
flutter run
```

## 下载安卓 APK（无需在本机装 Flutter）

已配置 GitHub Actions 云端自动打包：每次推送到 `main` 分支都会自动构建 APK。

1. 打开仓库页面 → 顶部 **Actions** 标签
2. 左侧选 **构建安卓 APK** → 点开最新一次运行记录
3. 拉到页面底部 **Artifacts** 区域 → 下载 `word-notes-apk`（压缩包）
4. 解压得到 `app-release.apk`，传到安卓手机点击安装

> 手机首次安装需开启「允许安装未知来源应用」。
> 也可以手动触发：Actions → 构建安卓 APK → Run workflow。
