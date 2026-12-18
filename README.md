# 我的词本 (word_notes)

一个记录单词、缩写及其意思的个人速记 App。遇到不懂的词随手记下，随时搜索翻查。

## 功能（V1）

- 添加词条：单词/缩写 + 意思 + 类型 + 分类标签 + 备注
- 搜索：按词、意思或备注实时过滤
- 分类标签：按标签筛选词条
- 编辑/删除：修改或删除已记录的词条
- 本地存储：数据存在手机本地，断网可用
- 网页取词：App 内置浏览器打开网址，长按选中文字可一键存为词条
- 翻译（两种方式，设置里切换）：
  - DeepSeek 网页版：免费，打开官网自动填入选中的词，手动看结果
  - DeepSeek API：填自己的密钥后一键自动翻译（按用量计费，很便宜）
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
├── pages/                 页面（首页、编辑、详情、复习、统计、浏览器、设置）
└── widgets/               通用组件
```

## 数据与扩展

搜索和标签筛选基于已加载的全量词条在内存中完成；增删改成功后直接更新本地状态，
避免重复查询整张表。数据库为更新时间、单词和标签字段建立了索引。

数据模型包含 `example`（例句）、`mastery`（掌握程度）、`createdAt/updatedAt` 字段。
云同步通过 `data/repository.dart` 抽象接口 + `sync/sync_service.dart` 预留，当前未启用。

## 本地运行

```bash
flutter pub get
flutter run
```

## 质量检查

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

GitHub Actions 在打包 APK 前会自动执行以上检查；检查失败时不会继续构建。

## 下载安卓 APK（无需在本机装 Flutter）

已配置 GitHub Actions 云端自动打包：每次推送到 `main` 分支都会构建测试 APK，并上传为保留 90 天的 Artifact。

### 正式版本发布

1. 更新 `pubspec.yaml` 中的版本号，例如 `1.0.3+4`。
2. 提交代码并推送版本标签，例如：

   ```bash
   git tag v1.0.3
   git push origin v1.0.3
   ```

3. GitHub Actions 会校验标签与 `pubspec.yaml` 版本一致，再执行质量检查、使用固定 Release 密钥签名构建 APK，并自动创建 GitHub Release。
4. Release 同时上传 `app-release.apk` 和 `version.json`。App 会读取最新 Release 的 `version.json` 判断更新，下载 APK 校验 SHA-256 后调用系统安装器。
5. 打开仓库 **Releases** 页面，下载对应版本的 `app-release.apk`。

Release 附件默认持续保留，直到手动删除。仓库已设为公开，Release 可匿名访问。

### 签名与应用内更新

- GitHub Actions Secrets 中保存固定签名密钥：`ANDROID_KEYSTORE_BASE64`、`ANDROID_STORE_PASSWORD`、`ANDROID_KEY_PASSWORD`、`ANDROID_KEY_ALIAS`。
- 所有正式版本必须使用同一把密钥签名，否则 Android 会拒绝覆盖安装。
- 应用启动时会自动检查更新；也可以在「翻译设置 → 应用更新」中手动检查。
- Android 8.0 及以上需要用户允许“安装未知应用”，最后一步由系统安装器确认。

### 测试构建

1. 打开仓库页面 → 顶部 **Actions** 标签。
2. 左侧选 **构建安卓 APK** → 点开最新一次运行记录。
3. 在页面底部 **Artifacts** 区域下载 `word-notes-apk`（压缩包），解压得到 `app-release.apk`。

> 手机首次安装需开启「允许安装未知来源应用」。
> 也可以手动触发测试构建：Actions → 构建安卓 APK → Run workflow。
