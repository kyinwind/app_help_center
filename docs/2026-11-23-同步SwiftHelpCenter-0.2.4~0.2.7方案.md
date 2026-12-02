# 同步 SwiftHelpCenter 0.2.4～0.2.7 方案

> 日期：2026-11-23
> 状态：决策已确认，待实施
> 基线：SwiftHelpCenter `main` @ 0.2.7（2026-11-23）；app_help_center 代码 @ 0.2.8（最后功能提交 2026-09-10），CHANGELOG 已写 0.2.9
> 本版发版号：**0.2.10**（与 Swift 数字无对应关系）

## 0. 前提与边界（已确认）

1. **两个包版本号独立演进**，不做数字对齐。文档只描述同步了哪个功能。本版 Flutter 发 `0.2.10`，四处版本号统一（pubspec / CHANGELOG / README / tag）。
2. **Discord 与 Swift 0.2.6 一致：以后不再显示**。渠道选择器、反馈 UI 中不出现 Discord；但配置字段、枚举值、发送实现、截图逻辑全部保留并标 `@Deprecated`，以后单独一版再彻底删除。
3. **必读公告整套移植**：不只是加 `mustRead` 字段，必须含单条/多条阅读与确认窗口、不可跳过、持久化、远程合并与启动触发规则。
4. **App Store 版本检查不移植**：不新增 lookup 服务、不改入口红点逻辑、不加「软件升级」按钮。`AppHelpCenterButton` 红点继续只看 `hasUnreadContent`。
5. **运行时语言切换本版实现**：不是只留接口。
6. QQ 群信息由宿主提供：群号、描述均为字符串；二维码图片可选，用 Flutter 通用 `ImageProvider` 接收（见 4.1）。
7. 本次只产出方案，不改任何代码。

不移植：App Store 检测与升级红点、Swift 内置设计系统（已删除）、搜索/分类/富文本/客服（从未实现）、macOS 独立窗口 Presenter（Flutter 用现有 Navigator 路由）。

## 1. 同步范围

| 优先级 | 功能 | Swift 来源 | Flutter 现状 | 本方案动作 |
|---|---|---|---|---|
| P0 | 必读公告 + 确认窗口 | 0.2.7 | 无 | 全量新增（第 3 节） |
| P0 | QQ 群反馈渠道 | 0.2.6 | 无 | 新增配置与 UI，Discord 从 UI 隐藏（第 4 节） |
| P1 | 运行时语言切换 | 0.1.x | 仅 `config.locale` | 本版完整实现（第 5 节） |
| P1 | 强调色/未读色可覆盖 | 0.2.2 | 只读 `ThemeData` | config 加两个可空色值 |
| P1 | 反馈系统信息丰富度 | 0.1.x | 4 行，无版本/build | 补 appVersion/buildNumber |
| P2 | 图标规格统一 | 0.2.5 | 透明度一致、尺寸不一 | 抽公共 `_IconTile` |
| P2 | 文档/样例/测试/发版号 | 中英 README + 6 docs + 4 JSON | 单 README + 4 docs + 2 JSON，版本号三处打架 | 同步并统一到 0.2.10（第 6 节） |

## 2. 改动点总览

```
config  AppHelpCenterConfig      + 颜色覆盖；config.locale 作为语言兜底
model   HelpAnnouncement         + mustRead
model   HelpFeedbackConfig       + qqGroup；discord 标 @Deprecated 且退出 availableChannels
model   HelpFeedbackChannel      + qqGroup；discord 标 @Deprecated
model   AppHelpCenterLocalePreference / AppHelpCenterLocaleController (新增)
service AnnouncementService      + fetchWithFlags：解析 mustRead 显式覆盖
service FeedbackService          + qqGroup 信息性分支；discord 分支保留但标弃用
storage AppHelpCenterStorage     + 确认 ID 读写 + 语言偏好读写 + reset
ctrl    AppHelpCenterController  + pending/acknowledge/consume/prepare
view    MustReadAnnouncementDialog / MustReadAnnouncementPrompt (新增)
view    AppHelpCenterLanguageSelector (新增，可选使用)
view    AppHelpCenterPage        + QQ 群反馈区、色值/语言接入
view    HelpFeedbackPage         + QQ 群展示与复制、Discord 从选项移除、语言接入
view    AppHelpCenterButton      + 语言接入（红点逻辑不变）
l10n    AppHelpCenterLocalizations + mustRead / qqGroup 文案
docs    README / CHANGELOG / mapping / example / 测试 / pubspec 版本号
```

## 3. P0：必读公告 + 确认窗口

### 3.1 数据契约

`HelpAnnouncement` 增加 `this.mustRead = false`（默认 false，旧调用方零改动）：

- 构造参数末尾追加，不影响已有位置参数；
- `fromJson`：读 `json['mustRead'] as bool? ?? false`，兼容 `must_read` 别名；
- `toJson`：写入 `'mustRead': mustRead`；
- `copyWith` 按需补（当前无，可不新增）。

远程 JSON 契约沿用 Swift：`[{"id": "...", "mustRead": true, ...}]`。

### 3.2 远程 mustRead 提取与合并（关键，不能简化）

Swift 用 `decodeIfPresent` 区分「远程显式写了 mustRead」和「远程没写」。Flutter 的 `fromJson` 会把缺失值吞成 false，直接合并会**误清本地同 id 的强制标记**。处理办法：

- `AnnouncementService` 新增 record 返回：
  ```dart
  typedef AnnouncementFetchResult = ({
    List<HelpAnnouncement> items,
    Map<String, bool> mustReadOverrides,
  });
  ```
  - `Future<AnnouncementFetchResult> fetchWithFlags(AppHelpCenterConfig config)`：真实实现，GET 后先 `jsonDecode`，再 `parseAnnouncementsWithFlags(decoded)`；
  - `static AnnouncementFetchResult parseAnnouncementsWithFlags(Object decoded)`：解析数组 / `announcements` 包裹，遍历原始 JSON map，仅当 key 显式存在且为 bool 时写入 overrides；
  - 原 `fetch(config)` **保留签名**，内部 `return (await fetchWithFlags(config)).items;`；
  - `fetchWithFlags` 给默认实现 `async => (items: await fetch(config), mustReadOverrides: const {})`，这样现有测试替身（`_GatedAnnouncementService` 等）不用改。
- Controller 保存 `_remoteMustReadOverrides`，合并规则：
  ```dart
  final remoteMustRead = overrides[remote.id]
      ?? localById[remote.id]?.mustRead
      ?? remote.mustRead;
  ```
  即**远程显式优先 → 本地同 id 继承 → 远程自身值**。
- 自定义 `remoteAnnouncementsParser` 时拿不到原始 JSON 的「显式」信息：约定此时 parser 返回的 `mustRead` 视为显式值（文档写明）。

### 3.3 持久化

`AppHelpCenterStorage` 新增方法：

| 用途 | key | 默认实际值 |
|---|---|---|
| 已确认必读公告 ID | `'$announcementStorageKey.mustReadAcknowledged'` | `app_help_center.announcements.read_ids.mustReadAcknowledged` |

- `readAcknowledgedMustReadIds(String key) -> Future<Set<String>>`
- `setAcknowledgedMustReadIds(String key, Set<String> ids)`
- `reset` 增加可选第三参数 `String mustReadAcknowledgementKey = ''`，为空时跳过删除，避免破坏现有调用。
- 与 Swift 一致：确认时同时写入「已读」和「已确认」集合；`resetReadState()` 清三份状态。

### 3.4 Controller API（只增不改）

```dart
List<HelpAnnouncement> get pendingMustReadAnnouncements;  // visible 且 mustRead 且未确认
bool get hasPendingMustReadAnnouncements;
Future<void> acknowledgeMustReadAnnouncements([List<HelpAnnouncement>? items]);
List<HelpAnnouncement>? consumeMustReadPromptIfNeeded();
Future<List<HelpAnnouncement>?> prepareMustReadPromptIfNeeded({Duration timeout = const Duration(seconds: 5)});
```

行为逐条对齐 Swift：

1. `pending` 基于 `announcements`（已过滤过期），按置顶+时间排序；
2. `acknowledge`：过滤出 `mustRead && 未确认` → 写确认集合 → 逐条 `markAnnouncementRead` → `notifyListeners()`；不传参时确认当前全部 pending；
3. `consume`：内存标志 `_didPresentMustReadPromptThisLaunch` 保证**每次进程启动只领取一次**，多窗口不会重复弹；返回 null 表示已弹过或无 pending；
4. `prepare`：若配置了 `remoteAnnouncementsUrl` 且远程拉取未完成，最多等 `timeout`（默认 5 秒，50ms 轮询 Completer，可取消），超时用现有数据，然后 `consume`；
5. 远程拉取失败时完成标志仍要置位（避免白等 5 秒），但**本次启动不弹**：失败标志置位后 `prepare` 直接返回 null，下次启动成功后再处理；
6. `resetReadState()` 清三份存储与内存标志；
7. `load()` 的并行 Future.wait 里 `fetchRemoteAnnouncements` 用 `fetchWithFlags` 并更新 `_remoteMustReadOverrides`（受代次隔离保护，只有最新代能写）。

### 3.5 UI：确认窗口（支持一条或多条）

新增 `lib/src/views/must_read_announcement_dialog.dart`：

**`MustReadAnnouncementDialog`**（StatelessWidget，`showDialog` 内容）
- 入参：`items`、`accentColor`、`confirm()`、`openUrl(Uri)`、`l10n`；
- 结构照 Swift 三段式：
  - Header：图标气泡 + 标题 `mustRead.title` + 副标题 `mustRead.subtitle`；`items.length > 1` 时显示 `format('mustRead.count', items.length)` 徽标；
  - Content：`ConstrainedBox(maxHeight: 420)` + `SingleChildScrollView`，每条一个 `Card`：级别徽标（`l10n.text('announcement.${level.name}')`）、置顶徽标、发布日期（`DateFormat.yMMMd`）、标题、正文、可选详情链接；详情链接点击只 `openUrl`，**不关闭弹窗**；
  - Footer：提示文案 `mustRead.footerHint` + 全宽、高 48 的 FilledButton `mustRead.confirm`，点击调 `confirm`；
- 尺寸：宽 `min(620, screenWidth - 32)`，桌面端最小高 400；
- 不可跳过：`barrierDismissible: false` + `PopScope(canPop: false)`；没有取消按钮。

**`MustReadAnnouncementPrompt`**（StatefulWidget，宿根挂载）
```dart
MustReadAnnouncementPrompt(
  controller: helpController,   // 必填，与按钮/页面复用同一个实例
  localeController: localeController,  // 可选，见第 5 节
  child: const MyApp(),
)
```
- `initState`：`addListener` → 若未加载则 `controller.load()` → `await prepareMustReadPromptIfNeeded()`；
- 拿到 items 后 `showDialog`，确认时 `controller.acknowledgeMustReadAnnouncements(items)` 再 pop；
- 确认后若 `hasPendingMustReadAnnouncements` 仍为真（例如确认期间远程新增），延迟 350ms 再弹一次；
- `dispose` 只移除 listener，**不 dispose controller**（所有权在宿主）；
- 与 `AppHelpCenterButton` 共用 controller 时，`load()` 会被调用两次，靠现有 `_didFetch*` 和 generation 隔离；若出现重复 notify，加 `if (!controller.isLoading)` 守卫。

### 3.6 文案（en/zh 各 5 条）

| key | en | zh |
|---|---|---|
| `mustRead.title` | Please read | 请阅读重要公告 |
| `mustRead.subtitle` | Confirm the following before continuing. | 请阅读并确认以下公告 |
| `mustRead.count` | {value} notices | 共 {value} 条待确认 |
| `mustRead.footerHint` | Tap confirm to acknowledge all notices. | 点击「我已知晓」确认全部公告 |
| `mustRead.confirm` | I understand | 我已知晓 |

全部可被 `copyOverrides` 覆盖。

### 3.7 本项测试清单

- `mustRead` 默认 false；`fromJson`/`toJson` 往返；
- 远程显式 true/false 覆盖本地；远程**缺失** mustRead 时继承本地 true（最重要的回归测试）；
- pending 过滤过期、排序；确认后不再 pending、同时已读；
- `resetReadState()` 清三份 key；
- `consume` 同一实例只返回一次；`prepare` 等待远程并在 5 秒超时后用本地数据；
- 远程失败本次不弹、下次成功再弹；
- Widget 测试：单条/多条弹窗渲染、详情链接点击不关闭、确认按钮关闭并回调、barrier 点击与返回键不能关闭。

## 4. P0：QQ 群反馈渠道

### 4.1 配置与模型

宿主提供群号、描述（都是字符串），二维码图片可选。用 `ImageProvider` 作为图片抽象，宿主可传 `AssetImage('assets/qq.png')`、`NetworkImage(url)` 或 `MemoryImage(bytes)`，一个字段覆盖所有来源（**无需在包内声明 asset，也不新增依赖**）。

```dart
const HelpQqGroupConfig({
  required this.groupNumber,     // 群号，必填，trim 后非空
  required this.description,     // 描述，必填，trim 后非空
  this.qrCodeImage,              // ImageProvider?，可选二维码图片
});
bool get isValid => groupNumber.trim().isNotEmpty && description.trim().isNotEmpty;
```

`HelpFeedbackConfig` 新增 `this.qqGroup`；`HelpFeedbackChannel` 新增 `qqGroup`。

`availableChannels` 顺序：`email → qqGroup → webForm → dingTalk → custom`，**不再包含 discordWebhook**（即使宿主仍传 `discordWebhookUrl`）。

> ⚠️ 行为变化需写进 CHANGELOG：只配置了 Discord 的宿主升级后 `availableChannels` 为空 → 反馈入口消失，需补配邮件 / QQ 群 / 钉钉。

### 4.2 UI 行为（对齐 Swift FeedbackView）

- 渠道 Chip 增加「QQ 群」；
- **选中 QQ 群时**：隐藏反馈内容输入、联系方式、截图、系统信息开关与发送按钮，只展示说明文字、群号、复制按钮、可选二维码（`Image(image: config.qqGroup.qrCodeImage)`）+ 扫码提示；未选中时维持现有表单；
- 复制群号用 `Clipboard.setData`，成功提示 `feedback.qqGroup.copySuccess`；
- 二维码是**信息展示**，不做扫码/跳转；
- `FeedbackService.submit` 遇 qqGroup 直接 return（信息性渠道，不发网络请求）。

### 4.3 Discord 弃用处理（与 Swift 0.2.6 一致）

- `HelpFeedbackConfig.discordWebhookUrl`、`HelpFeedbackChannel.discordWebhook`、`FeedbackService` 的 Discord 分支、截图选择器全部**保留代码**，标 `@Deprecated('Discord is deprecated; use QQ group, email, or DingTalk.')`；
- **UI 不再显示 Discord**：从 `availableChannels` 移除，反馈页不会出现该 Chip；
- 默认渠道随 `availableChannels` 生成，Swift 的「默认渠道改为邮件」在 Flutter 多选模型下等价于默认只选可用渠道，无需额外改 `FeedbackPayload.channels` 默认值；
- 彻底删除另开一版。

### 4.4 文案（en/zh 各 6 条）

`feedback.qqGroup`、`feedback.qqGroup.number`、`feedback.qqGroup.copy`、`feedback.qqGroup.copySuccess`、`feedback.qqGroup.qrCode`、`feedback.qqGroup.scanHint`；描述文字由宿主在 `HelpQqGroupConfig.description` 传入，不算内置文案。

### 4.5 测试

- `isValid` 空串/空白判定；
- `availableChannels` 各配置组合顺序，含「只配 Discord → 空列表」的回归测试；
- Widget：选 QQ 群后表单消失、二维码/群号/复制出现，三种 `ImageProvider` 都能渲染；复制调用与成功提示；
- `FeedbackService.submit` 对 qqGroup 不发请求；
- Discord 渠道不在 UI 选项中，但直接调用 submit 仍能发送（保留代码的回归保护）。

## 5. P1：运行时语言切换（本版实现）

对齐 Swift `SHCAppLanguageManager` 的三态偏好与切换后重建视图。

### 5.1 模型与控制器

新增 `lib/src/models/app_help_center_locale.dart`：

```dart
enum AppHelpCenterLocalePreference { system, zhHans, english }

class AppHelpCenterLocaleController extends ChangeNotifier {
  AppHelpCenterLocaleController({AppHelpCenterStorage? storage});
  AppHelpCenterLocalePreference get preference;
  Locale effectiveLocale(Locale deviceLocale);   // system→deviceLocale, zhHans→zh, english→en
  Future<void> load();                            // 读取持久化偏好
  Future<void> setPreference(AppHelpCenterLocalePreference value); // 写入并 notifyListeners
}
```

- 持久化 key：`app_help_center.language_preference`，复用 `AppHelpCenterStorage` 加一对 `readLanguagePreference` / `setLanguagePreference`；
- 不引入新依赖；设备语言从 `Localizations.localeOf(context)` 传入，不自行读平台 API。

### 5.2 接入方式

- 优先级：`localeController?.effectiveLocale(deviceLocale) ?? config.locale ?? Localizations.localeOf(context)`；
- `AppHelpCenterPage`、`HelpFeedbackPage`、`AppHelpCenterButton`、`MustReadAnnouncementPrompt` 均加可选 `localeController` 参数，外层用 `AnimatedBuilder` 监听并重建；
- 文案走现有 `AppHelpCenterLocalizations`，日期 `DateFormat.yMMMd` 跟着 `effectiveLocale` 变；
- `MustReadAnnouncementPrompt` 的弹窗在切换语言后同步刷新文案；
- Swift 的 `.SHCAppLanguage(manager)` 是「注入」语义，Flutter 对应为「宿主把同一个 controller 传给各入口」。

### 5.3 可选 UI

新增 `AppHelpCenterLanguageSelector`（SegmentedButton，三选一：跟随系统 / 简体中文 / English），供宿主放在自己的设置页；使用 `localeController.setPreference()`。**插件提供组件，宿主决定放哪里**，不自动插入帮助中心页面。

### 5.4 其他 P1

| 项 | 做法 | 备注 |
|---|---|---|
| 颜色覆盖 | config 加 `Color? accentColor` / `Color? unreadColor`；页面、按钮、徽标用 `config.accentColor ?? Theme.of(context).colorScheme.primary`，`unreadColor ?? colorScheme.error` | Flutter 每次 build 读 Theme，天然等价于 Swift 的「实时跟随」 |
| 系统信息 | `SystemInfoProvider.collect` 增加 `appVersion` / `buildNumber` 两个可选入参，由 `HelpFeedbackConfig` 传入 | 不引入 `package_info_plus`；CPU 架构在 Flutter 侧不稳定获取，跳过 |
| 图标规格 | 抽 `_IconTile({size: row=34 / header=44, iconSize=17 / 22})`，底色 `withOpacity(0.12)`，公告 info 用强调色 | 对齐 Swift 0.2.5 |

### 5.5 测试

- 三态 `effectiveLocale` 映射；`setPreference` 持久化与 `notifyListeners`；
- Widget：切换语言后标题/分区名/日期格式同步变化；
- `config.locale` 作为兜底的优先级测试；
- 颜色覆盖：传入 `accentColor` 后徽标/图标取该色，未传时取 Theme。

## 6. 文档、样例与发版

- `README.md`：新增「Must-read announcements」「QQ group feedback」「Language switching」三节；Discord 段改为「已弃用，不再显示，代码保留」；安装版本写 `^0.2.10`；写明只配 Discord 的宿主需补配渠道。
- `CHANGELOG.md`：新增 `0.2.10` 一条，逐条列出本版新增 API 与行为变化（不写「对齐 Swift 0.2.7」这类版本号表述）。
- `pubspec.yaml`：`version: 0.2.10`；README 安装示例同步 `^0.2.10`；发版时打 `0.2.10` tag。**四处统一**。
- `docs/swifthelpcenter-mapping.md`：修正「入口按钮暂未实现」「反馈/评分为未来阶段」的滞后描述，新增 mustRead / QQ 群 / 语言切换映射，注明 App Store 检查刻意不移植。
- `docs/development-plan.md`：阶段 9 全勾，阶段 10 按实际勾选；macOS 旧路径改相对路径。
- `example/`：加 `assets:` 声明让两个 sample JSON 真正打包；补一份含 `mustRead: true` 的公告样例；配置里演示 QQ 群和语言控制器。

## 7. 全量 API 变更表

| 位置 | 现状 | 改为 | 兼容 |
|---|---|---|---|
| `HelpAnnouncement` | 9 参数 | 末尾加 `mustRead = false` | ✅ |
| `AnnouncementService` | `fetch -> List` | 加 `fetchWithFlags` + `parseAnnouncementsWithFlags`；`fetch` 保留 | ✅ |
| `AppHelpCenterStorage` | 2 个 key | 加确认 key、语言 key；`reset` 加可选第三参数 | ✅ |
| `AppHelpCenterController` | — | 加 5 个 mustRead API | ✅ |
| `AppHelpCenterConfig` | 21 参数 | 加 2 个颜色；`config.locale` 降级为兜底 | ✅ |
| `HelpFeedbackConfig` | 10 参数 | 加 `qqGroup`；Discord 标弃用且退出可用渠道 | ⚠️ 只配 Discord 的宿主需补配渠道 |
| `HelpFeedbackChannel` | 5 值 | 加 `qqGroup`；Discord 标弃用 | ⚠️ 枚举新增值，`switch` 穷尽处需检查 |
| `AppHelpCenterButton` | — | 加可选 `localeController`；**红点逻辑不变** | ✅ |
| `AppHelpCenterPage` / `HelpFeedbackPage` | — | 加 QQ 群、颜色、语言接入 | ✅ |
| 新增文件 | — | `must_read_announcement_dialog.dart`、`app_help_center_locale.dart`、`app_help_center_language_selector.dart` | — |

## 8. 分阶段实施与验收

1. **必读公告**（模型→服务→存储→controller→弹窗→文案→测试）。验收：一条/多条弹窗能读能确认、不可跳过、重启不再弹、远程晚到会被等待、旧 JSON 不误清本地标记。
2. **QQ 群反馈 + Discord 隐藏 UI**。验收：选中后表单切换、复制可用、三种图片来源都能显示二维码、Discord 不再出现在选项里。
3. **语言切换 + 颜色 + 系统信息 + 图标规格 + 文档/发版号**。验收：三态切换即时生效、`config.locale` 兜底正确、四处版本号都是 0.2.10。
4. 每阶段可独立提交；全部完成后统一打 `0.2.10` tag。

## 9. 已确认决策记录

| 决策点 | 结论 |
|---|---|
| Discord UI | 与 Swift 0.2.6 一致：**不再显示**，代码/枚举/发送实现保留并标 `@Deprecated`，以后单独一版删除 |
| App Store 版本检查 | **不移植**，入口红点逻辑保持现状 |
| 本版版本号 | **0.2.10**，pubspec / CHANGELOG / README / tag 四处统一 |
| 语言动态切换 | **本版完整实现**（控制器 + 各入口接入 + 可选选择器 widget） |
| QQ 群二维码 | 宿主给群号与描述（字符串），图片可选；用 `ImageProvider` 接收，支持 asset / 网络 / 内存字节 |

---

## 10. 蓝军审查记录（2026-11-23）

> 角色：红军 = 混元 4 Flash（1～9 节作者），蓝军 = 本审查。
> 审查方式：逐条对照本仓库现有代码（`lib/`、`test/`）与 SwiftHelpCenter 真实源码（`Sources/SwiftHelpCenter/`，HEAD `b4a9518`，0.2.7）。
> 结论：**方案方向正确、范围划分合理，但按现文直接施工会在 4 处卡住（编译不过或运行时崩），另有 6 处会「做出来和 Swift 不是一回事」。** 建议先修 A 组再进入第 8 节实施。

先记红军做对的部分（复核通过，不用改）：`mustRead` 默认值 + JSON 别名、确认 key 命名 `"<announcementStorageKey>.mustReadAcknowledged"`、`resetReadState()` 清三份状态、确认时同时写已读、`consume/prepare` 的「每启动一次」语义、弹窗尺寸（620/420/400/48）、350ms 重弹、QQ 六条文案 key —— 与 Swift 源码逐条对得上。

### A. 阻断级：照文施工会失败

**A1. `fetch` 与 `fetchWithFlags` 互相委托 = 无限递归（§3.2）**

方案同时要求：「`fetch` 内部 `return (await fetchWithFlags(config)).items;`」且「`fetchWithFlags` 默认实现 `async => (items: await fetch(config), ...)`」。基类自调用时构成环：

```dart
fetch() -> fetchWithFlags() -> fetch() -> ...  // StackOverflow
```

只要有任何实例没有覆写其中之一就必炸；而 `AppHelpCenterController` 的默认字段就是 `const AnnouncementService()`（`app_help_center_controller.dart:36`），必然命中。

建议：真实网络逻辑只放一处。`fetchWithFlags` 走 `_getDecoded()` → `parseAnnouncementsWithFlags`，`fetch` 仅做 `(await fetchWithFlags(config)).items`，**不要再给 `fetchWithFlags` 写回退到 `fetch` 的默认实现**。代价是 `test/app_help_center_test.dart:747/760/774/787` 那四个只覆写 `fetch` 的测试替身要改成覆写 `fetchWithFlags`（包内文件，改起来比递归好）。方案里「现有测试替身不用改」这句正是这个 bug 的来源，删掉。

**A2. 没有 `copyWith`，远程 `mustRead` 合并无处落地（§3.1 vs §3.2）**

§3.1 写「`copyWith` 按需补（当前无，可不新增）」，但 §3.2 的合并规则要求把 `overrides[id] ?? local.mustRead ?? remote.mustRead` 写回条目本身 —— `HelpAnnouncement` 全字段 final 且无 `copyWith`（`models/help_announcement.dart:17-100`），不新增就只能重新跑一遍构造函数。

后果：`pendingMustReadAnnouncements` 读的是 `announcements`（`controller.dart:135`），远程条目仍是远程原始 `mustRead=false` → **远程显式 true 的公告永远不会弹，本地 true 被远程覆盖也会丢**，正是第 3 节要防的那个问题。Swift 靠 `var merged = item; merged.mustRead = override`（`HelpCenter.swift:993-999`）实现。

建议：`HelpAnnouncement` 补 `copyWith`（或私有 `_withMustRead`），并在 `announcements` getter（或 fetch 落库时）产出**合并后的副本**；`_remoteMustReadOverrides` 只作为输入，不要留到渲染期再算。

**A3. `MustReadAnnouncementPrompt(child: MyApp())` 挂在 `MaterialApp` 之外 → `showDialog` 必崩（§3.5）**

方案示意：

```dart
MustReadAnnouncementPrompt(controller: ..., child: const MyApp())  // MyApp 里才是 MaterialApp
```

`showDialog` 需要 `Navigator`/`Overlay` 祖先（`Navigator.of(context, rootNavigator: true)`），而 `Navigator` 是 `MaterialApp` **内部**创建的。挂在外层，`initState` 跑完 `prepare` 后调用 `showDialog` 会抛 `No Navigator widget found`。Swift 侧对应写法也是挂在根视图**内部**：`WindowGroup { ContentView().SHCMustReadAnnouncementPrompt() }`（`MustReadAnnouncement.swift:181-186`），`ContentView` 本身在窗口树里。

建议：文档示例改成 `MaterialApp(builder: (context, child) => MustReadAnnouncementPrompt(controller: c, child: child!))`，或 `home:` 里包一层；并在文档里明确写「必须在 `MaterialApp` 以内」。

**A4. QQ 群默认全选 → 打开反馈页表单直接消失（§4.2 vs 现状多选模型）**

现状 `_selectedChannels = _feedback.availableChannels.toSet()`（`help_feedback_page.dart:58`）——**默认选中全部渠道**。§4.2 又规定「选中 QQ 群时隐藏内容输入、联系方式、截图、系统信息和发送按钮」。

于是只要宿主同时配了邮件 + QQ 群，用户一进反馈页看到的就是：说明文字 + 群号 + 复制按钮，**没有输入框、没有发送按钮**，得先手动点掉 QQ 群 chip 才能写反馈。§4.3 那句「Flutter 多选模型下等价于默认只选可用渠道，无需额外改」是把 Swift 的**单选**（`selectedChannel: FeedbackChannel = .mail`，`FeedbackManager.swift:497`，`Picker(.segmented)`）硬套到多选上了，不成立。

建议：明确默认选中规则 —— 默认选中「全部非信息性渠道」，QQ 群默认不选中；若只有 QQ 群一个渠道，才默认选中它。补一条 widget 测试：`email + qqGroup` 配置下首屏必须能看到输入框。

**A5. `submit` 遇 `qqGroup`「直接 return」会吞掉后面的渠道（§4.2）**

现状是 `for (channel in channels)` 顺序发送、收集 `lastError`（`feedback_service.dart:32-55`）。`return` 会直接退出整个循环，`channels = [qqGroup, dingTalk]` 时钉钉永远发不出去。Swift 用的是 `continue`（`FeedbackManager.swift:321-324`）。

建议：`case HelpFeedbackChannel.qqGroup: continue;`（或 `break`），保持「跳过、不影响其它渠道」。

### B. 与 Swift 实际行为不符 / 会静默丢功能

**B1. 「远程失败本次启动不弹」会把本地必读一起吞掉（§3.4-5）**

方案依据的是 Swift **CHANGELOG** 的措辞（`CHANGELOG.md` 0.2.7「远程拉取失败时本次启动不弹」）。但 Swift 代码不是这样：`fetchRemoteAnnouncements()` 用 `defer { didCompleteRemoteAnnouncementsFetch = true }`（`HelpCenter.swift:819-822`），失败也置位，随后 `prepare` → `consume` 取 `pendingMustReadAnnouncements` —— 里面是**本地 + 上次成功的远程快照**，本地必读公告照弹。

也就是说：照方案实现，宿主在 `config.announcements` 里配置的必读公告，只要启动时断网就**这次不弹了**（用户可能一直在离线状态，永远不弹）。这是比 Swift 更严的降级。

建议：改成「远程失败 → 完成标志置位、用现有数据照常 `consume`」；文档里注明「Swift CHANGELOG 与此处实际行为不一致，Flutter 以代码行为为准」。同时 `/docs` 里别把这条写成「对齐 Swift」。

**B2. 截图能力会被静默删除，`image_picker` 变成死依赖（§4.3）**

截图选区的显示条件是 `_selectedChannels.contains(HelpFeedbackChannel.discordWebhook)`（`help_feedback_page.dart:171-173`）。Discord 从 `availableChannels` 移除后，这个条件**永不为真** ——截图入口彻底消失，`HelpFeedbackPayload.attachments` 再无来源，但 pubspec 仍硬依赖 `image_picker: ^1.0.0`（会影响 Web 构建与包体积）。

方案把它归在「代码保留、标 `@Deprecated`」，等于把一个用户可见功能悄悄关掉，却没写进 CHANGELOG 的「破坏性变化」。

建议：二选一并写进 CHANGELOG ——（a）本版明确「截图附件仅 Discord 可用，随 Discord 一起下线」，同时评估移除 `image_picker` 依赖；（b）把截图挂到 email（作为附件说明）/ custom 渠道上。不要在方案里含糊带过。

**B3. 必读弹窗文案与 Swift 不对称，丢了关键信息（§3.6）**

Swift 原文（`Localizable.strings:31-35`）：

| key | Swift en | Swift zh-Hans |
|---|---|---|
| `mustRead.title` | Important Announcements | 重要公告 |
| `mustRead.subtitle` | Please review the following and confirm. | 请阅读以下内容后确认 |
| `mustRead.footerHint` | You won't be prompted again. You can still find it in Help Center. | 确认后将不再重复提示，你仍可在帮助中心查看。 |

方案把 `footerHint` 写成「Tap confirm to acknowledge all notices. / 点击「我已知晓」确认全部公告」，**丢掉了「不再重复提示、仍可在帮助中心查看」这两句用户最需要的话**；标题也从「重要公告」弱化成「请阅读」。

建议：直接沿用 Swift 三条原文（本方案自称「逐条对齐 Swift」，文案是用户唯一能感知的部分，没有理由改）。

**B4. 二维码渲染缺两个细节（§4.2）**

Swift：`.resizable().interpolation(.none).scaledToFit().frame(maxWidth: 240, maxHeight: 240)` + `accessibilityLabel`（`FeedbackManager.swift:699-708`）。方案只写 `Image(image: config.qqGroup.qrCodeImage)`。

建议：`Image(image: ..., filterQuality: FilterQuality.none, fit: BoxFit.contain)`，外面套 `ConstrainedBox(maxWidth: 240, maxHeight: 240)`，并给 `semanticLabel`。二维码用默认插值会糊到扫不出来，这是硬伤。

### C. 语义与一致性缺口

**C1. 「每进程一次」用实例字段，会重复弹（§3.4-3）**

`_didPresentMustReadPromptThisLaunch` 若为实例字段，则「一次」= 「一个 controller 实例一次」。宿主常见组合是：`AppHelpCenterButton` 不传 controller（自己 new 一个，`app_help_center_entry.dart:79-81`）+ Prompt 另持一个 controller → 两个实例 → 同一次启动可能弹两轮。Swift 侧是单例 `SHCHelpCenterManager.shared`（`HelpCenter.swift:750`）。

建议：该标志（以及 `didCompleteRemoteAnnouncementsFetch` 等同类标记）用 `static`／进程级单例承载；或明确要求宿主全局只建一个 controller 并在文档里给出写法。

**C2. `prepare` 用 50ms 轮询 Completer，语义含糊（§3.4-4）**

Swift 轮询是因为没有可等待的 Future（`HelpCenter.swift:774-781`）。Dart 里 `fetchRemoteAnnouncements()` 本身就是 `Future`，再轮询 50ms 属于多余且容易漏取消（dispose 后仍跑）。

建议：controller 暴露 `Future<void> get remoteAnnouncementsLoading`（内部 `Completer`，在 `fetchRemoteAnnouncements` 的 `finally` 里完成），`prepare` 用 `Future.any([that, Future.delayed(timeout)])`。

**C3. 启动即 `load()` 会顺带拉 4 个远程源（§3.5）**

`MustReadAnnouncementPrompt.initState` 调 `controller.load()`，而 `load()` 的 `Future.wait` 会并发拉公告 + 版本补充 + FAQ + 培训视频（`controller.dart:217-222`），且不受 `config.refreshRemoteOnOpen` 约束。为了弹一个必读公告，在 App 冷启动最贵的时刻打 4 个请求。

建议：Prompt 只触发公告源（`fetchRemoteAnnouncements()`），或 `load(refreshRemote: false)` + 单拉公告；顺手避免 `_isLoading` 引起的首页进度条闪烁。

**C4. 标准入口 `showAppHelpCenter` 没进改动表（§2/§7）**

`showAppHelpCenter(context, {config, controller, ...})`（`app_help_center_entry.dart:9-28`）是宿主最常用的入口，它内部构造 `AppHelpCenterPage`。方案只给 `AppHelpCenterButton` 加了 `localeController`，没提这个函数 —— 宿主用函数式入口时拿不到语言控制器。

建议：`showAppHelpCenter` 同参增加 `localeController`；§2 与 §7 表格补这一行。

**C5. 新公开类未加进 barrel export**

`lib/app_help_center.dart` 是唯一导出面，方案第 7 节新增了 `MustReadAnnouncementPrompt`、`MustReadAnnouncementDialog`、`AppHelpCenterLocaleController`、`AppHelpCenterLocalePreference`、`AppHelpCenterLanguageSelector`、`AnnouncementFetchResult` —— 一个都没说要导出。

更麻烦的是 `AnnouncementFetchResult` 定义在 `announcement_service.dart`，而该文件**当前未导出**（`app_help_center.dart` 只导出 `faq_service` / `training_video_service`）。`AppHelpCenterController` 的公开构造参数里已经有 `AnnouncementService?`、`FeedbackService?` 这类未导出类型（既有漏洞）；这次再把 record 返回值暴露给宿主，等于让宿主无法命名该类型。

建议：本版顺手把 `announcement_service.dart`、`feedback_service.dart`、`version_supplement_service.dart`、`system_info_provider.dart`（`HelpFeedbackPage` 的公开构造参数里也用到它）加进 export，并列出全部新增 export 行。

**C6. 语言选择器没有文案 key（§5.3）**

`AppHelpCenterLanguageSelector` 三个选项（跟随系统 / 简体中文 / English）没有对应的 l10n key，§6.1 的文案表也没列。结果是组件里硬编码中英文，`copyOverrides` 覆盖不到，和「全部内置文案可覆盖」的既有约定冲突。

建议：加 `language.system` / `language.zhHans` / `language.english` 三条，走 `l10n.text()`。

**C7. 运行时强制切 `zh`，`DateFormat` 可能抛异常（§5.2）**

`DateFormat.yMMMd(localeTag)` 需要 intl 的日期符号数据（`app_help_center_page.dart:445-447`、`895`）。目前只有宿主接入了 `flutter_localizations`（`GlobalMaterialLocalizations` 会预载符号）才安全。运行时语言切换后，App 语言是 en 而插件强切 zh，`intl` 侧 `zh` 的符号可能没被加载 → `LocaleDataException`，**页面直接红屏**。

建议：controller `load()` 里 `initializeDateFormatting('zh')` / `('en')`（`package:intl/date_symbol_data_local.dart`，不新增依赖）；或 `DateFormat` 调用点 try/catch 回退到 `DateFormat.yMMMd()`。这条要在 example 里实测：宿主不接 `flutter_localizations` 时切到中文。

**C8. 语言偏好 key 硬编码，与既有风格不一致（§5.1）**

其它存储键都是 config 字段（`versionHistoryStorageKey`、`announcementStorageKey`，`app_help_center_config.dart:52-54`），语言键却写死 `app_help_center.language_preference`；Swift 侧 `configure(storageKey:)` 也开放（`AppLanguageManager.swift:186-198`）。宿主想和自家设置页共用语言偏好时无法复用。

建议：`AppHelpCenterConfig.languagePreferenceStorageKey` 或 controller 构造参数。

**C9. `appVersion` / `buildNumber` 落在 `HelpFeedbackConfig` 与 §7 表不一致（§5.4 vs §7）**

§5.4 说这两个值「由 `HelpFeedbackConfig` 传入」，但 §7「`HelpFeedbackConfig` | 10 参数 | 加 `qqGroup`」只写了一项；且 `SystemInfoProvider.collect` 的现有调用点（`help_feedback_page.dart:225-228`）需要同步改。另外版本号是「App 级」信息，放 feedback 子配置语义上别扭（`AppHelpCenterConfig` 里已有 `appName` 可并列）。

建议：放 `AppHelpCenterConfig.appVersion` / `buildNumber`，`collect()` 加两个可选参数；§7 表补齐。

### D. 事实与文档核对（红军数字有几处偏差）

| # | 方案写法 | 实际情况 |
|---|---|---|
| D1 | `AppHelpCenterConfig` 21 参数 | 实际 **26** 个命名参数（`app_help_center_config.dart:29-57`） |
| D2 | `HelpFeedbackConfig` 10 参数 | 实际 **11** 个（`models/help_feedback.dart:34-46`） |
| D3 | 代码基线「最后功能提交 2026-09-10」 | `HEAD` 是 `7311b05 2026-09-26 提示用户反馈时需要输入邮箱` |
| D4 | 本版发 `0.2.10` | `0.2.9` 只有 CHANGELOG 条目，pubspec 仍是 `0.2.8` —— 0.2.9 **从未发布**。直接发 0.2.10 会留下一个幽灵版本条目。建议把 0.2.9 内容并入 0.2.10，或先补发 0.2.9 |
| D5 | P2「图标：透明度一致、尺寸不一」 | 这不准确。Flutter 现有 44（页头）/ 48（反馈页头），与 Swift **一样**（`SHCIconTile.header` 44、`FeedbackView` 头 48）。0.2.5 真正改的是：快捷入口 42→34，以及所有行图标统一为 34×34/17pt 的 `SHCIconTile` 底块。Flutter 侧现状是快捷入口 / 公告 / 版本 / FAQ **裸 `Icon`、无底块**（`app_help_center_page.dart:751`、`403`），卡片最小高 76 也没对齐 —— 工作量比方案描述的大，且不要去动 44/48 |
| D6 | §5.4「公告 info 用强调色」 | 对上（Swift 0.2.5 同款修正），但 §2 改动点总览没写 `_levelColor` 改造，实施时容易漏 |
| D7 | 文档同步清单（§6） | 漏了 `docs/api_responsibilities.md`（里面维护「插件自有文案 / 宿主文案」边界，新增 mustRead、QQ 群、语言三组文案必须登记） |
| D8 | 验收（§8） | 只写功能验收，没有 `dart format` / `flutter analyze` / `flutter test` / `dart pub publish --dry-run`；本包此前每次发版都跑（`docs/development-plan.md:93-95`、`130`） |
| D9 | §3.2 自定义 parser 约定 | 这条要同步进 README，否则宿主自定义 parser 时会踩「mustRead 被当成非显式值」的坑 |

### E. 建议补的回归测试（按性价比排序）

1. **`AnnouncementService()` 默认实例（不覆写任何方法）调用 `fetch` 能返回** —— 防 A1 递归。
2. **远程 JSON 缺 `mustRead` + 本地同 id `mustRead=true` → pending 里必须有它** —— 防 A2 合并丢失（这也是 §3.7 里唯一写了「最重要」的那条，但没写清断言对象是 `pending` 而不是 `announcements`）。
3. **`email + qqGroup` 配置：首屏可见输入框与发送按钮；手动选中 QQ 后表单隐藏** —— 防 A4。
4. **`payload.channels = [qqGroup, dingTalk]` 时钉钉仍被调用** —— 防 A5。
5. **远程公告接口 500 + 本地 mustRead → 仍然弹** —— 定 B1 的最终行为。
6. **`MustReadAnnouncementPrompt` 挂在 `MaterialApp` 内**能弹、挂在外面时文档不许这么写（example 里跑一遍即可）。
7. **语言切到 zh 时 `DateFormat` 不抛**（不接 `flutter_localizations` 的宿主配置下）。

### F. 一句话

红军的骨架（范围表、数据契约、持久化键、UI 结构与 Swift 对标）是合格的；A1～A5 是「照抄就会死」的实现级错误，B1～B4 是「做出来和 Swift 不是一回事」，改完这两组再动代码，其余按 D 组纠偏即可。
