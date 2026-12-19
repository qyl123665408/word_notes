# 我的词本 (word_notes)

一个记录单词、英文缩写及其释义的个人速记 App。遇到不懂的词随手记下，按卡片归类，随时搜索、发音、复习，并可与 AI 学习助手问答。

## 当前状态

- 当前版本为 [`v1.1.1`](https://github.com/qyl123665408/word_notes/releases/tag/v1.1.1)（`1.1.1+6`）。[下载正式 APK](https://github.com/qyl123665408/word_notes/releases/download/v1.1.1/app-release.apk) · [更新说明](release-notes/v1.1.1.md) · [历史版本](https://github.com/qyl123665408/word_notes/releases)
- 从 `v1.1.0` 升级时，在「设置 → 应用更新」里点「检查更新」，或直接覆盖安装。桌面名称改为「我的词本」，包名仍为 `com.example.word_notes`，数据库沿用 v3。卸载会删除本地数据。
- 真实密钥问答按原安排暂缓，发音实际听感待人工确认。
- 完整工作区的两个交接文件为 `../新版功能实施计划.md` 和 `../项目完成说明.md`，单独克隆此子仓库时以本 README 为准。

## v1.1.1 更新

- 首页用山湖插画展示复习入口和学习进度，深色模式切换到月夜。插画由 Flutter 在本地绘制，离线可用。新词本直接显示添加入口。
- 学习卡片按屏幕宽度和字号排成一至三列。复习时点击卡片显示释义和例句。统计页集中显示总词条数、已掌握、待复习和平均掌握度。
- 首页和学习卡片共用紧凑列表。手机上单词和释义各占一行，宽屏并排显示。点整行进入详情页，查看并复制完整单词、释义、例句与备注，也能查看标签和管理卡片。点喇叭只播放发音。
- 点击详情后返回会保留搜索词、分类和滚动位置。分类和「添加词条」随列表滚动固定在上方。切换分类时展示第一条匹配结果，保存新词后回到顶部。
- 新增和编辑时可多选卡片。首页和网页取词默认选择「我的词本」，从卡片进入时选中来源卡片。取消全部可仅存总词库。
- 重复录入会显示已有释义。留空其余内容可只加卡片，补充释义、例句或备注会合并到原词条，并保留已有卡片和掌握度。需要移除归属时，在词条详情或编辑页操作。
- 点击卡片内的「从总词库添加」，可以按单词、意思或备注搜索，多次搜索的勾选会一起提交。词条和归属在同一事务中写入，批量操作失败时整批回滚。
- 搜索无结果时可带着关键词直接添加。新建、重命名卡片时检查重名。删除或修改最后一个使用当前标签的词时会自动解除该筛选。

## 功能

### 基础功能

- 添加词条：单词/缩写 + 释义 + 类型 + 分类标签 + 备注 + 例句
- 搜索：按词、释义或备注实时过滤
- 分类标签：按标签筛选词条
- 编辑/删除：修改或删除已记录的词条
- 本地存储：数据存在本机 SQLite，断网可用
- 网页取词：App 内置浏览器打开网址，长按选中文字可一键存为词条
- 翻译：DeepSeek 网页版或 DeepSeek API，设置里切换
- 复习卡片：翻面看释义，"再学一遍 / 记住了"调整掌握程度，5 级毕业
- 学习统计：总词条数、已掌握数、平均掌握度，以及掌握程度/类型/标签分布
- 应用内更新：读取最新 Release 的 `version.json`，下载 APK 校验 SHA-256 后调用系统安装器

### v1.1.0 新增功能（已发布）

- 学习卡片：创建、重命名、删除可命名卡片，卡片词条数一目了然
- 多卡片归属：同一个单词可加入多张卡片；从卡片移除不会删除总词库词条
- 按卡片复习：可直接进入某张卡片的复习队列
- 总词库去重：按规范化键去重，忽略大小写、首尾空白和连续空白，保留词形与标点差异
- 安全迁移：数据库升级到 v3，重复词条合并而非删除，迁移在事务中执行
- 美式发音：首页、详情页和复习页均可调用系统 `en-US` 语音朗读
- AI 学习助手：多轮问答、快捷问题、当前词条上下文、错误状态提示
- 平板适配：首页快捷入口、卡片自适应网格、AI 对话布局、加载/空状态/错误提示

## 技术栈

- Flutter 3.24.5（当前目标 Android）
- SQLite（`sqflite`）本地数据库
- Provider 状态管理
- `flutter_tts` 系统语音朗读
- `http` + DeepSeek Chat Completions API（密钥仅保存在本机）

## 项目结构

```text
lib/
├── main.dart                   入口与全局 Provider
├── notebook_theme.dart         浅色、深色主题与阅读区域边距
├── models/                     词条、学习卡片、对话消息模型
├── data/                       本地数据库、仓库接口、设置与 AI 服务
├── sync/                       云同步接口预留（当前未启用）
├── providers/                  状态管理 / 业务逻辑
├── services/                   发音与应用内更新服务
├── pages/                      首页、卡片、AI、编辑、详情、复习、统计、浏览器、设置
└── widgets/                    山湖插画、词条行、发音按钮和更新弹窗等组件
```

## 数据与扩展

- `words` 为总词库，`normalizedKey` 唯一索引保证不出现重复词条。
- `cards` 为卡片表，`card_words` 为卡片与词条的多对多关联表。
- 默认卡片名为「我的词本」，旧数据升级后自动归入其中。
- 去重键忽略大小写、首尾空白和连续空白；`TCP`/`tcp` 合并，`apple`/`apples` 不合并。
- 重复词条合并时，释义、备注、例句按条目合并，掌握度取最高值。
- 搜索和标签筛选基于已加载数据完成；增删改后直接更新本地状态，不重复查询整表。
- AI 密钥通过 `SettingsService` 保存在本机 `SharedPreferences`，不会写入源码或 APK。使用 API 翻译或问答时，会将密钥发给 DeepSeek 进行身份验证，同时发送翻译内容或对话。从词条提问时，还会附带当前单词、释义、类型、例句和备注。
- 云同步通过 `data/repository.dart` 抽象接口 + `sync/sync_service.dart` 预留，当前未启用。

## 本地运行与质量检查

在仓库根目录运行以下命令，测试使用独立数据库。已有正式版数据的设备可以使用下文的独立预览包。

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter test --dart-define=WORD_NOTES_PREVIEW=true
```

| 验证对象 | 结果 |
| --- | --- |
| v1.1.0 正式版 CI | 格式检查、静态分析、40 项测试和 Release APK 打包均通过 |
| v1.1.0 候选包 | 已验证官方 `v1.0.3` 旧数据迁移、网页翻译跳转和 TTS 调用 |
| v1.1.0 正式 APK | Android 16 平板上 `adb install -r` 成功。应用 ID 与首次安装时间保留，设置页显示 `1.1.0 (5)`。创建、复习、掌握度和统计更新、删除卡片保留词条均正常。已清理本次测试词和卡片，未发现运行错误 |
| v1.1.1 功能验证 | 格式检查和静态分析通过。默认配置和预览配置各通过 78 项测试，覆盖 SQLite 事务、查重、归属、搜索、窄屏键盘、列表密度、分类定位、横竖屏切换、大字号复习和详情返回 |
| 独立预览包 `1.1.1-preview+8` | 联想 TB321FU 从 `+7` 覆盖升级后，18 个示例词和 4 个已掌握词保留。默认字号竖屏首页完整显示 12 条，滑到底部完整显示 16 条。已检查详情返回、分类切换、双列卡片、复习翻面和统计。正式版安装包摘要不变 |
| 历史独立预览包 `1.1.1-preview+6` | 已验证从使用 `v1.1.0` 代码的独立测试基线覆盖升级，卡片归属、释义与复习进度保留。正式版使用单独的签名和数据目录 |

本仓库默认不提交 `android/` 原生工程。在干净的开发副本中，可执行 `flutter create --platforms=android .` 生成 Android 工程。需要调试更新功能时再执行 `python tool/configure_android_update.py`。网络功能还需要 Android 清单中的 `INTERNET` 权限，完整步骤可参考 `.github/workflows/build-apk.yml`。使用 Java 17 和 `flutter_tts 3.8.5` 与当前工具链配套。开发调试包和正式 APK 使用不同签名，建议通过模拟器运行 `flutter run`。

### 本地独立预览包

使用 Flutter 3.24.5、Java 17、Android SDK 和 Python 3，在项目目录执行以下命令。

```bash
flutter pub get
python tool/build_preview.py 1.1.1-preview+8
```

脚本在临时目录生成 Android 工程，输出 `build/preview/word-notes-preview.apk`。应用名为「我的词本 · 预览」，包名为 `com.example.word_notes.preview`。它使用本机调试证书，数据与正式版隔离，关闭了正式渠道的更新检查。版本参数仅用于这次预览构建。正式版请使用下文的发布流程。

## 下载安卓 APK

### 正式版本发布

1. 更新 `pubspec.yaml` 中的版本号，并递增正式版的 Android 版本序号。为该版本编写 `release-notes/v版本号.md`，首行是应用内更新弹窗的纯文本摘要，全文用于 GitHub Release。
2. 提交并推送到 `main` 后，给通过验证的提交打上新标签。以本次发布为例，后续发布请改用新版本号。

   ```bash
   git tag -a v1.1.1 -m "我的词本 v1.1.1"
   git push origin refs/tags/v1.1.1
   ```

3. GitHub Actions 会执行质量检查、生成 Android 工程、校验版本标签和发布说明，使用固定 Release 密钥签名构建 APK，并自动创建 GitHub Release。
4. Release 同时上传 `app-release.apk` 和 `version.json`。App 会读取最新 Release 的 `version.json` 判断更新。
5. 打开仓库 **Releases** 页面，下载对应版本的 `app-release.apk`。

[查看最新正式版](https://github.com/qyl123665408/word_notes/releases/latest)

Release 附件默认持续保留，直到手动删除。仓库已设为公开，Release 可匿名访问。

### 签名与应用内更新

- GitHub Actions Secrets 中保存固定签名密钥：`ANDROID_KEYSTORE_BASE64`、`ANDROID_STORE_PASSWORD`、`ANDROID_KEY_PASSWORD`、`ANDROID_KEY_ALIAS`。
- 所有正式版本必须使用同一把密钥签名，否则 Android 会拒绝覆盖安装。
- 正式版启动时会自动检查更新，也可以在「设置 → 应用更新」中手动检查。
- Android 8.0 及以上需要用户允许"安装未知应用"，最后一步由系统安装器确认。

### 测试构建

`main` 的 GitHub Actions 产物使用正式包名和正式签名。若要在已有正式版的设备上独立试用，请按上文「本地独立预览包」构建，避免覆盖正式应用。

1. 打开仓库页面 → 顶部 **Actions** 标签。
2. 左侧选 **构建安卓 APK** → 点开最新一次运行记录。
3. 在页面底部 **Artifacts** 区域下载 `word-notes-apk`（压缩包），解压得到 `app-release.apk`。

> 手机首次安装需开启「允许安装未知来源应用」。
> 也可以手动触发测试构建：Actions → 构建安卓 APK → Run workflow。

v1.1.0 候选构建：<https://github.com/qyl123665408/word_notes/actions/runs/50229639898>，候选包 SHA-256 `e952d643bcee5b05bacfdb22a3ffc47beb5952f1d9803395b5c4aad18e44e9da`。

v1.1.0 正式构建：<https://github.com/qyl123665408/word_notes/actions/runs/50274345280>。正式包为 23,382,614 字节，SHA-256 `2d54104d5ce024dd5a3bb6d2b0be69ce922a2526ed0f9da90e8cf4bdc7a01baf`，签名证书与 v1.0.3 固定密钥一致。两次独立 CI 构建并非字节级可复现，因此哈希不同，但功能代码、版本和签名一致。
