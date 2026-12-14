# 我的词本 (word_notes)

一个记录单词、缩写及其意思的个人速记 App。遇到不懂的词随手记下，随时搜索翻查。

## 功能（V1）

- 添加词条：单词/缩写 + 意思 + 类型 + 分类标签 + 备注
- 搜索：按词、意思或备注实时过滤
- 分类标签：按标签筛选词条
- 编辑/删除：修改或删除已记录的词条
- 本地存储：数据存在手机本地，断网可用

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
