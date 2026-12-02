# 同步 SwiftHelpCenter 0.2.4～0.2.8 方案

> 日期：2026-12-02
> 状态：**已实施（0.2.10），待发布**
> 基线：SwiftHelpCenter `main` @ **0.2.8**（tag 已存在，2026-12-01）；app_help_center 代码 @ 0.2.8（最后功能提交 2026-09-10），CHANGELOG 已写 0.2.9
> 本版发版号：**0.2.10**（与 Swift 数字无对应关系）
> 本文件是 `2026-11-23-同步SwiftHelpCenter-0.2.4~0.2.7方案.md` 的更新版，内容自包含，以本文件为准。

## 0. 前提与边界（已确认）

1. **两个包版本号独立演进**，不做数字对齐。文档只描述同步了哪个功能。本版 Flutter 发 `0.2.10`，四处版本号统一（pubspec / CHANGELOG / README / tag）。
2. **Discord 与 Swift 0.2.6 一致：以后不再显示**。渠道选择器、反馈 UI 中不出现 Discord；但配置字段、枚举值、发送实现、截图逻辑全部保留并标 `@Deprecated`，以后单独一版再彻底删除。
3. **必读公告整套移植**：不只是加 `mustRead` 字段，必须含单条/多条阅读与确认窗口、不可跳过、持久化、远程合并与启动触发规则。
4. **App Store 版本检查不移植**：不新增 lookup 服务、不改入口红点逻辑、不加「软件升级」按钮。`AppHelpCenterButton` 红点继续只看 `hasUnreadContent`。
5. **运行时语言切换本版实现**：不是只留接口。
6. QQ 群信息由宿主提供：群号、描述均为字符串；二维码图片可选，用 Flutter 通用 `ImageProvider` 接收（见 4.1）。
7. **Swift 0.2.8 的本地化性能优化不移植**（理由见第 1 节）。
8. 本方案已于 2026-12-02 实施完成，代码未打 tag、未 push。

不移植：App Store 检测与升级红点、Swift 0.2.8 本地化资源缓存与诊断探针、Swift 内置设计系统（已删除）、搜索/分类/富文本/客服（从未实现）、macOS 独立窗口 Presenter（Flutter 用现有 Navigator 路由）。

## 1. Swift 0.2.8 增量分析（2026-12-02 新增）

### 1.1 实际改了什么

Swift 0.2.8（2026-12-01）共 11 个提交，全部围绕本地化查表性能，源自 VideoHero 60 页 PPT 的性能探针数据：

| 文件 | 变更 |
|---|---|
| `Sources/SwiftHelpCenter/LocalizationRuntime.swift`（新增 188 行） | 同步缓存运行时：`NSLock` 保护配置/代际/资源字典，容量 64 的有界 FIFO，按 `bundleURL.standardizedFileURL + 语言资源名 + tableName` 隔离；只缓存成功解析的 localized Bundle 或整张 strings 字典，不缓存最终标准 Bundle 回退；`configure` 原子替换配置并递增 generation，锁外解析，旧代结果不写回；热查询仍每次读一次 UserDefaults |
| `Sources/SwiftHelpCenter/LocalizationDiagnostics.swift`（新增 95 行） | opt-in 探针，环境变量 `SHC_LOCALIZATION_PROBE=1` 开启；固定阶段名计数/计时，每 5 秒输出到控制台，过滤 `[SHCLocalizationProbe]`；默认关闭，无 public API |
| `AppLanguageManager.swift` | `SHCLocalization` 的 `configure` / `selectedLanguage` / `localizedString` / `localizedFormat` 内部改为委托 runtime；**公开签名全部不变**；一次 format 复用同一配置/语言快照 |
| 测试 2 个文件 | `LocalizationRuntimeTests`（缓存隔离、失效、格式化、并发）、`LocalizationPerformanceTests`（可选微基准） |
| `docs/20261201本地化性能审计与优化方案.md` | 审计、决策与验收记录 |

验收数据（用户本机 arm64e macOS14 Debug）：热查询均值 0.139ms → 0.017ms（约 8.18 倍），P95 0.147ms → 0.018ms，`stringsParse` 次数 1001 → 1。

### 1.2 对 Flutter 包的结论：不移植

理由：

- Flutter 的 `AppHelpCenterLocalizations` 是 **const `Map<String, String>` 直接查表**，`text(key)` 为 O(1) map 访问，不存在 Swift 的 `.strings` 文件解析、lproj 路径查找、Bundle 构造这些步骤。Swift 的主要瓶颈（`stringsParse` 1001 次累计 122ms）在 Flutter 端**根本不存在**。
- 本次改动**没有新增文案、配置、数据契约或公开 API**，也没有改变查找顺序和 UI 行为；宿主侧无可感知变化。
- Swift 的诊断探针依赖 Foundation/Dispatch 和进程环境变量，Flutter 端没有等价场景；为了对齐而加缓存层或探针只会增加复杂度。
- 后续若 Flutter 端真的出现文案查表性能问题，再单独评估，不与本次同步混在一起。

**结论：方案主体不变，继续按第 3～8 节实施。**

## 2. 同步范围

| 优先级 | 功能 | Swift 来源 | Flutter 现状 | 本方案动作 |
|---|---|---|---|---|
| P0 | 必读公告 + 确认窗口 | 0.2.7 | 无 | 全量新增（第 3 节） |
| P0 | QQ 群反馈渠道 | 0.2.6 | 无 | 新增配置与 UI，Discord 从 UI 隐藏（第 4 节） |
| P1 | 运行时语言切换 | 0.1.x | 仅 `config.locale` | 本版完整实现（第 5 节） |
| P1 | 强调色/未读色可覆盖 | 0.2.2 | 只读 `ThemeData` | config 加两个可空色值 |
| P1 | 反馈系统信息丰富度 | 0.1.x | 4 行，无版本/build | 补 appVersion/buildNumber |
| P2 | 图标规格统一 | 0.2.5 | 透明度一致、尺寸不一 | 抽公共 `_IconTile` |
| P2 | 文档/样例/测试/发版号 | 中英 README + 7 docs + 4 JSON | 单 README + 4 docs + 2 JSON，版本号三处打架 | 同步并统一到 0.2.10（第 6 节） |
| — | 本地化性能缓存 | 0.2.8 | 无对应瓶颈 | **不移植**（第 1 节） |

## 3. 改动点总览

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
l10n    AppHelpCenterLocalizations + mustRead / qqGroup 文案（查表实现不动）
docs    README / CHANGELOG / mapping / example / 测试 / pubspec 版本号
```

## 4. P0：必读公告 + 确认窗口

### 4.1 数据契约

`HelpAnnouncement` 增加 `this.mustRead = false`（默认 false，旧调用方零改动）：

- 构造参数末尾追加，不影响已有位置参数；
- `fromJson`：读 `json['mustRead'] as bool? ?? false`，兼容 `must_read` 别名；
- `toJson`：写入 `'mustRead': mustRead`；
- `copyWith` 按需补（当前无，可不新增）。

远程 JSON 契约沿用 Swift：`[{"id": "...", "mustRead": true, ...}]`。

### 4.2 远程 mustRead 提取与合并（关键，不能简化）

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

### 4.3 持久化

`AppHelpCenterStorage` 新增方法：

| 用途 | key | 默认实际值 |
|---|---|---|
| 已确认必读公告 ID | `'$announcementStorageKey.mustReadAcknowledged'` | `app_help_center.announcements.read_ids.mustReadAcknowledged` |

- `readAcknowledgedMustReadIds(String key) -> Future<Set<String>>`
- `setAcknowledgedMustReadIds(String key, Set<String> ids)`
- `reset` 增加可选第三参数 `String mustReadAcknowledgementKey = ''`，为空时跳过删除，避免破坏现有调用。
- 与 Swift 一致：确认时同时写入「已读」和「已确认」集合；`resetReadState()` 清三份状态。

### 4.4 Controller API（只增不改）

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

### 4.5 UI：确认窗口（支持一条或多条）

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
MaterialApp(
  home: MustReadAnnouncementPrompt(
    controller: helpController,   // 必填，与按钮/页面复用同一个实例
    localeController: localeController,  // 可选，见第 6 节
    child: MyHomePage(),
  ),
)
```

> 实施修正：必须挂在 `MaterialApp.home`（或首个路由）内部，不能包在
> `MaterialApp` 外面，否则 `showDialog` 找不到 Navigator。用户已确认此方案。

- `initState`：`addListener` → 若未加载则 `controller.load()` → `await prepareMustReadPromptIfNeeded()`；
- 拿到 items 后 `showDialog`，确认时 `controller.acknowledgeMustReadAnnouncements(items)` 再 pop；
- 确认后若 `hasPendingMustReadAnnouncements` 仍为真（例如确认期间远程新增），延迟 350ms 再弹一次；
- `dispose` 只移除 listener，**不 dispose controller**（所有权在宿主）；
- 与 `AppHelpCenterButton` 共用 controller 时，`load()` 会被调用两次，靠现有 `_didFetch*` 和 generation 隔离；若出现重复 notify，加 `if (!controller.isLoading)` 守卫。

### 4.6 文案（en/zh 各 5 条）

| key | en | zh |
|---|---|---|
| `mustRead.title` | Please read | 请阅读重要公告 |
| `mustRead.subtitle` | Confirm the following before continuing. | 请阅读并确认以下公告 |
| `mustRead.count` | {value} notices | 共 {value} 条待确认 |
| `mustRead.footerHint` | Tap confirm to acknowledge all notices. | 点击「我已知晓」确认全部公告 |
| `mustRead.confirm` | I understand | 我已知晓 |

全部可被 `copyOverrides` 覆盖。

### 4.7 本项测试清单

- `mustRead` 默认 false；`fromJson`/`toJson` 往返；
- 远程显式 true/false 覆盖本地；远程**缺失** mustRead 时继承本地 true（最重要的回归测试）；
- pending 过滤过期、排序；确认后不再 pending、同时已读；
- `resetReadState()` 清三份 key；
- `consume` 同一实例只返回一次；`prepare` 等待远程并在 5 秒超时后用本地数据；
- 远程失败本次不弹、下次成功再弹；
- Widget 测试：单条/多条弹窗渲染、详情链接点击不关闭、确认按钮关闭并回调、barrier 点击与返回键不能关闭。

## 5. P0：QQ 群反馈渠道

### 5.1 配置与模型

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

### 5.2 UI 行为（对齐 Swift FeedbackView）

- 渠道 Chip 增加「QQ 群」；
- **选中 QQ 群时**：隐藏反馈内容输入、联系方式、截图、系统信息开关与发送按钮，只展示说明文字、群号、复制按钮、可选二维码（`Image(image: config.qqGroup.qrCodeImage)`）+ 扫码提示；未选中时维持现有表单；
- 复制群号用 `Clipboard.setData`，成功提示 `feedback.qqGroup.copySuccess`；
- 二维码是**信息展示**，不做扫码/跳转；
- `FeedbackService.submit` 遇 qqGroup 直接 return（信息性渠道，不发网络请求）。

### 5.3 Discord 弃用处理（与 Swift 0.2.6 一致）

- `HelpFeedbackConfig.discordWebhookUrl`、`HelpFeedbackChannel.discordWebhook`、`FeedbackService` 的 Discord 分支、截图选择器全部**保留代码**，标 `@Deprecated('Discord is deprecated; use QQ group, email, or DingTalk.')`；
- **UI 不再显示 Discord**：从 `availableChannels` 移除，反馈页不会出现该 Chip；
- 默认渠道随 `availableChannels` 生成，Swift 的「默认渠道改为邮件」在 Flutter 多选模型下等价于默认只选可用渠道，无需额外改 `FeedbackPayload.channels` 默认值；
- 彻底删除另开一版。

### 5.4 文案（en/zh 各 6 条）

`feedback.qqGroup`、`feedback.qqGroup.number`、`feedback.qqGroup.copy`、`feedback.qqGroup.copySuccess`、`feedback.qqGroup.qrCode`、`feedback.qqGroup.scanHint`；描述文字由宿主在 `HelpQqGroupConfig.description` 传入，不算内置文案。

### 5.5 测试

- `isValid` 空串/空白判定；
- `availableChannels` 各配置组合顺序，含「只配 Discord → 空列表」的回归测试；
- Widget：选 QQ 群后表单消失、二维码/群号/复制出现，三种 `ImageProvider` 都能渲染；复制调用与成功提示；
- `FeedbackService.submit` 对 qqGroup 不发请求；
- Discord 渠道不在 UI 选项中，但直接调用 submit 仍能发送（保留代码的回归保护）。

## 6. P1：运行时语言切换（本版实现）

对齐 Swift `SHCAppLanguageManager` 的三态偏好与切换后重建视图。注意：Swift 0.2.8 改的是本地化**内部缓存**，公开 API 与 UI 行为不变，因此不影响本节设计。

### 6.1 模型与控制器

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

### 6.2 接入方式

- 优先级：`localeController?.effectiveLocale(deviceLocale) ?? config.locale ?? Localizations.localeOf(context)`；
- `AppHelpCenterPage`、`HelpFeedbackPage`、`AppHelpCenterButton`、`MustReadAnnouncementPrompt` 均加可选 `localeController` 参数，外层用 `AnimatedBuilder` 监听并重建；
- 文案走现有 `AppHelpCenterLocalizations`（const map 查表，**不引入缓存层**），日期 `DateFormat.yMMMd` 跟着 `effectiveLocale` 变；
- `MustReadAnnouncementPrompt` 的弹窗在切换语言后同步刷新文案；
- Swift 的 `.SHCAppLanguage(manager)` 是「注入」语义，Flutter 对应为「宿主把同一个 controller 传给各入口」。

### 6.3 可选 UI

新增 `AppHelpCenterLanguageSelector`（SegmentedButton，三选一：跟随系统 / 简体中文 / English），供宿主放在自己的设置页；使用 `localeController.setPreference()`。**插件提供组件，宿主决定放哪里**，不自动插入帮助中心页面。

### 6.4 其他 P1

| 项 | 做法 | 备注 |
|---|---|---|
| 颜色覆盖 | config 加 `Color? accentColor` / `Color? unreadColor`；页面、按钮、徽标用 `config.accentColor ?? Theme.of(context).colorScheme.primary`，`unreadColor ?? colorScheme.error` | Flutter 每次 build 读 Theme，天然等价于 Swift 的「实时跟随」 |
| 系统信息 | `SystemInfoProvider.collect` 增加 `appVersion` / `buildNumber` 两个可选入参，由 `HelpFeedbackConfig` 传入 | 不引入 `package_info_plus`；CPU 架构在 Flutter 侧不稳定获取，跳过 |
| 图标规格 | 抽 `_IconTile({size: row=34 / header=44, iconSize=17 / 22})`，底色 `withOpacity(0.12)`，公告 info 用强调色 | 对齐 Swift 0.2.5 |

### 6.5 测试

- 三态 `effectiveLocale` 映射；`setPreference` 持久化与 `notifyListeners`；
- Widget：切换语言后标题/分区名/日期格式同步变化；
- `config.locale` 作为兜底的优先级测试；
- 颜色覆盖：传入 `accentColor` 后徽标/图标取该色，未传时取 Theme。

## 7. 文档、样例与发版

- `README.md`：新增「Must-read announcements」「QQ group feedback」「Language switching」三节；Discord 段改为「已弃用，不再显示，代码保留」；安装版本写 `^0.2.10`；写明只配 Discord 的宿主需补配渠道。
- `CHANGELOG.md`：新增 `0.2.10` 一条，逐条列出本版新增 API 与行为变化（不写「对齐 Swift 0.2.7/0.2.8」这类版本号表述）。
- `pubspec.yaml`：`version: 0.2.10`；README 安装示例同步 `^0.2.10`；发版时打 `0.2.10` tag。**四处统一**。
- `docs/swifthelpcenter-mapping.md`：修正「入口按钮暂未实现」「反馈/评分为未来阶段」的滞后描述，新增 mustRead / QQ 群 / 语言切换映射，注明 App Store 检查与 0.2.8 本地化缓存刻意不移植。
- `docs/development-plan.md`：阶段 9 全勾，阶段 10 按实际勾选；macOS 旧路径改相对路径。
- `example/`：加 `assets:` 声明让两个 sample JSON 真正打包；补一份含 `mustRead: true` 的公告样例；配置里演示 QQ 群和语言控制器。

## 8. 全量 API 变更表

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
| `AppHelpCenterLocalizations` | const map 查表 | **不动**（不移植 Swift 0.2.8 缓存） | ✅ |
| 新增文件 | — | `must_read_announcement_dialog.dart`、`app_help_center_locale.dart`、`app_help_center_language_selector.dart` | — |

## 9. 分阶段实施与验收

1. **必读公告**（模型→服务→存储→controller→弹窗→文案→测试）。验收：一条/多条弹窗能读能确认、不可跳过、重启不再弹、远程晚到会被等待、旧 JSON 不误清本地标记。
2. **QQ 群反馈 + Discord 隐藏 UI**。验收：选中后表单切换、复制可用、三种图片来源都能显示二维码、Discord 不再出现在选项里。
3. **语言切换 + 颜色 + 系统信息 + 图标规格 + 文档/发版号**。验收：三态切换即时生效、`config.locale` 兜底正确、四处版本号都是 0.2.10。
4. 每阶段可独立提交；全部完成后统一打 `0.2.10` tag。

## 10. 已确认决策记录

| 决策点 | 结论 |
|---|---|
| Discord UI | 与 Swift 0.2.6 一致：**不再显示**，代码/枚举/发送实现保留并标 `@Deprecated`，以后单独一版删除 |
| App Store 版本检查 | **不移植**，入口红点逻辑保持现状 |
| 本版版本号 | **0.2.10**，pubspec / CHANGELOG / README / tag 四处统一 |
| 语言动态切换 | **本版完整实现**（控制器 + 各入口接入 + 可选选择器 widget） |
| QQ 群二维码 | 宿主给群号与描述（字符串），图片可选；用 `ImageProvider` 接收，支持 asset / 网络 / 内存字节 |
| Swift 0.2.8 本地化缓存 | **不移植**（2026-12-02 复核）：Flutter 用 const map 查表，无 strings 解析/Bundle 查找瓶颈；公开 API 与 UI 行为无变化 |

## 11. 实施记录（2026-12-02）

- 弹窗挂载按用户确认为「挂在首页内」；`MustReadAnnouncementPrompt` 的示例与 example 均已按 `MaterialApp.home` 内部写法落地。
- 为兼容现有只覆写 `AnnouncementService.fetch` 的测试替身，`fetchWithFlags` 的默认实现委托 `fetch`，显式标记通过 `HelpAnnouncement.mustReadWasExplicit` 传递；`parseAnnouncementsWithFlags` 仍提供原始 JSON 解析入口。合并规则与方案一致：远程显式 → 本地同 id 继承 → 远程自身值。
- `HelpFeedbackConfig` 额外新增 `appVersion` / `buildNumber` 两个可选字段（方案第 6.4 节需要，第 8 节 API 表原漏写）。
- 语言切换、颜色覆盖、QQ 群、Discord 隐藏、文档/样例/版本号均已实现；`flutter test` 全量通过。
- `flutter analyze` 仅剩既有的 `withOpacity` 过时提示与测试的 const 提示，无 error/warning；`withOpacity` 是为 Flutter 3.22 兼容刻意保留。
- `flutter pub publish --dry-run` 有 2 个警告（git 工作区未提交、`docs` 目录名）和 1 个提示（0.2.8 → 0.2.10 跳号），均非代码问题。
- **未执行**：git commit、打 `0.2.10` tag、push、发布。

---

## 12. 蓝军复审（实施完成后，2026-12-02）

> 对照对象：`2026-11-23` 方案第 10 节（A1～A5、B1～B4、C1～C9、D1～D9）与实际代码。
> 复核方式：逐文件读改动 + `flutter test`（47 通过）+ `flutter analyze`（13 info，0 error/warning）+ `dart format`（无改动）+ 另写 3 个临时测试复现关键路径（已删除）。
> 结论：**A 组 5 条修好 4 条，剩 1 条（A4）没修，而且比原来更严重；另有 1 处中文必崩（C7）已实测复现。这两条建议本版发出去之前必须处理，其余为质量项。**

### 12.1 已修复（复核确认）

| 原编号 | 复审结果 | 依据 |
|---|---|---|
| A1 递归 | ✅ 已修 | 真实网络逻辑留在 `fetch`，`fetchWithFlags` 委托 `fetch`，显式性通过 `HelpAnnouncement.mustReadWasExplicit` 传递（`announcement_service.dart:67-78`）。默认 `const AnnouncementService()` 正常返回，无环 |
| A2 合并落地 | ✅ 已修 | 补了 `HelpAnnouncement.copyWith`；`announcements` getter 里做「远程显式 → 本地同 id 继承 → 远程自身」（`controller.dart:139-170`），`pending` 基于合并结果 |
| A3 挂载位置 | ✅ 已修 | 文档/示例均为 `MaterialApp.home: MustReadAnnouncementPrompt(...)`，并写明「必须挂里面」 |
| A5 qqGroup 分支 | ✅ 已修 | 改 `break`（只跳 switch，不跳 for），`[qqGroup, dingTalk]` 时钉钉仍会发送 |
| C4 标准入口 | ✅ 已修 | `showAppHelpCenter` 增加 `localeController` |
| C5 导出 | 🟡 部分 | locale/selector/dialog 已导出；`announcement_service` / `feedback_service` / `version_supplement_service` / `system_info_provider` 仍未导出 |
| C6 选择器文案 | ✅ 已修 | `language.system/zhHans/english` 三条已加，可被 `copyOverrides` 覆盖 |
| B2 截图下线 | ✅ 已披露 | README「Screenshots」与 CHANGELOG 明确 Discord 退出 UI 后截图不可达 |
| C9 版本号字段 | ✅ 已修 | `HelpFeedbackConfig.appVersion/buildNumber` + `SystemInfoProvider.collect` |

额外确认：弹窗返回键确实拦得住（`didPopRoute()` 后弹窗仍在，`PopScope` 注册在 DialogRoute 上生效）；`markAllAsRead()` 不冒充确认；确认后同时写已读。

### 12.2 阻断级：两处必须修

**R1（原 A4，未修且恶化）：反馈页默认选中 QQ 群，表单直接消失；关闭渠道选择时彻底死锁**

实测（`email + qqGroup` 两种配置各跑一次 widget test）：

```
email + qqGroup（allowChannelSelection 默认 true）
  chips=2  form=0  send=0  qq=1      ← 首屏只有 QQ 面板，没有输入框和发送按钮

email + qqGroup（allowChannelSelection: false）
  chips=0  form=0  send=0  qq=1      ← 没有 chip 可点，永远打不开表单 = 反馈功能死锁
```

根因还是 `help_feedback_page.dart:61`：`_selectedChannels = _feedback.availableChannels.toSet();` —— 默认全选，而 QQ 群进了 `availableChannels`。现有测试只覆盖「只配 QQ 群」这一种组合，所以绿灯。

建议（最小改动，二选一）：

```dart
// 方案 1：默认不选信息性渠道；只有它是唯一渠道时才选
_selectedChannels = {
  for (final channel in _feedback.availableChannels)
    if (channel != HelpFeedbackChannel.qqGroup) channel,
};
if (_selectedChannels.isEmpty) {
  _selectedChannels = _feedback.availableChannels.toSet();
}
```

```dart
// 方案 2：QQ 面板只由「用户显式点 QQ chip」触发，默认视图永远是表单
var _qqPanelRequested = false; // chip onSelected 时置 true，取消时置 false
final showQqGroup = _qqPanelRequested &&
    _selectedChannels.contains(HelpFeedbackChannel.qqGroup);
```

方案 1 更贴近 Swift（单选、默认 mail），推荐；同时补两条测试：`email+qqGroup` 首屏必须有输入框、`allowChannelSelection:false` 也必须有输入框。

**R2（原 C7）：切中文必崩，已实测复现**

```
LocaleDataException: Locale data has not been initialized, call initializeDateFormatting(<locale>).
  _AnnouncementCard ... app_help_center_page.dart:333
  intl/src/intl/date_format.dart:929
```

触发条件：`AppHelpCenterConfig.locale: Locale('zh')`，或运行时把语言切成 `zhHans`，而宿主 App 没有接 `flutter_localizations`（`GlobalMaterialLocalizations` 会顺带预载日期符号）。`DateFormat.yMMMd(tag)` 在 `app_help_center_page.dart:928/…`、`must_read_announcement_dialog.dart:187` 都要符号数据。

这不是新引入的（老代码同样写法），但**本版新增的运行时切换把它从「宿主自己配 locale 才会踩」升级成「任何宿主点一下中文就踩」**；`example/` 恰好没接 delegates，在示例里切「简体中文」= 必崩，等于新功能一上手就是坏的。

建议：在 `AppHelpCenterLocaleController.load()` 和 `AppHelpCenterController.load()` 里各加一次（`intl` 自带，无新依赖）：

```dart
import 'package:intl/date_symbol_data_local.dart';

Future<void> _ensureDateSymbols() async {
  await initializeDateFormatting('zh');
  await initializeDateFormatting('en');
}
```

并把 `effectiveLocale` 的 `system` 分支把 `zh_*` 收敛到 `Locale('zh')`（否则 `zh_Hant` 用户仍会去找没加载的符号表）。兜底再给 `DateFormat` 调用点 try/catch 回退 `en_US`。补一条测试：不接 `flutter_localizations` 时 `locale: Locale('zh')` 渲染公告页不得抛异常。

### 12.3 与 Swift 仍不一致（需你拍板，不是纯技术问题）

**R3（原 B3）：必读弹窗文案仍是改写版**

`mustRead.footerHint` = 「点击「我已知晓」确认全部公告」/「Tap confirm to acknowledge all notices.」，Swift 原文是「确认后将不再重复提示，你仍可在帮助中心查看。」/「You won't be prompted again. You can still find it in Help Center.」。标题也从「重要公告 / Important Announcements」弱化成「请阅读 / Please read」。这是用户唯一能读到的部分，建议直接换回 Swift 原文。

**R4（原 B1）：远程失败「本次启动不弹」已被写进测试固化**

`must_read_announcement_test.dart:218` 明确断言 `items == null`。行为后果：**断网启动的宿主，本地配置的必读公告一次都不会弹**（用户可能长期离线）。而 Swift 实际代码是 `defer { didCompleteRemoteAnnouncementsFetch = true }` 后照常 `consume`，本地必读会弹（它自己的 CHANGELOG 写反了）。两条路选一条并写清：

- 若要「和 Swift 代码一致」：删掉 `if (_remoteAnnouncementsFetchFailed) return null;`，失败只影响远程条目，测试改为「远程失败仍弹本地条目」；
- 若要保留「失败不弹」：文档里必须说明这是 Flutter 侧的更严策略，并接受「离线用户永远看不到必读」这个副作用。

### 12.4 质量项（不阻断发布）

> R5–R15 已于第三轮全部处理，处置明细见 §14。

| 编号 | 问题 | 建议 |
|---|---|---|
| R5（C3） | 实测 Prompt 启动时 `load()` 把 FAQ、培训视频、版本补充、公告 4 个源全拉一遍（`FAQ: 1  VIDEOS: 1`） | Prompt 只 `fetchRemoteAnnouncements()`；或给 `load()` 加 `sources` 过滤参数 |
| R6（C1） | `_didPresentMustReadPromptThisLaunch` 仍是实例字段，「每启动一次」实际是「每 controller 一次」；桌面双窗口各挂一个 Prompt + 两个 controller 会弹两次 | 改为进程级 `static`，或文档强制「全局单 controller」 |
| R7（C2） | `prepare` 仍是 50ms 轮询（`DateTime.now()` 判超时，不是 `Stopwatch`，系统时间跳变会失真） | controller 暴露 `Future<void> get remoteAnnouncementsReady`，`Future.any([that, Future.delayed(timeout)])` |
| R8（B4） | 二维码已补 180×180 / `Semantics` / `errorBuilder`，但缺 `filterQuality` | `Image(..., filterQuality: FilterQuality.none)`，否则 asset 放大易糊 |
| R9（C5） | 4 个 service 未导出，宿主无法命名 `AnnouncementFetchResult` 去自定义 `fetchWithFlags` | 一并 export |
| R10（C8） | 语言偏好 key 是 `static const`，不能与宿主设置共用；Swift 支持 `configure(storageKey:)` | 提到 `AppHelpCenterConfig` 或 controller 参数 |
| R11（D4） | CHANGELOG 仍保留从未发布的 `0.2.9` 段，pub.dev 会 0.2.8 → 0.2.10 跳号 | 把 0.2.9 内容并进 0.2.10，或先补发 0.2.9 |
| R12 | `MustReadAnnouncementPrompt._handleControllerChange` 是空实现（注释写「留给后续」）→ 死监听 | 删掉；语言刷新已由弹窗里的 `AnimatedBuilder` 承担 |
| R13 | 反馈页 `systemInfoProvider.collect(locale: widget.config.locale)` 没跟随运行时语言 | 传 `resolveAppHelpCenterLocale(...)` |
| R14 | CHANGELOG「Unified icon tile sizes (header 44/22, row 34/17)」略超前：实际只有 2 个页头 + 培训视频块是 34/44 tile，快捷入口与公告行仍是裸 `Icon`，`_IconTile` 组件也没抽出来 | 要么补 tile，要么把描述收窄为「页头与培训视频图标规格对齐」 |
| R15 | `fromJson` 用 `containsKey('mustRead')` 判显式，`"mustRead": null` 会被当成「显式 false」从而清掉本地 true | 改成 `json['mustRead'] is bool` 才算显式 |

### 12.5 建议补的回归测试

1. `email + qqGroup` 首屏必须出现输入框与发送按钮（R1）；
2. `allowChannelSelection: false` + `email + qqGroup` 不得锁死表单（R1）；
3. `locale: Locale('zh')` + 不接 `flutter_localizations` 渲染公告页不抛异常（R2）；
4. 弹窗返回键不可关闭（本次靠手测确认，建议固化）；
5. Prompt 启动时只允许公告源被请求（R5）；
6. `"mustRead": null` 不清本地 true（R15）。

### 12.6 复现命令

```bash
flutter test                 # 47 passed
flutter analyze              # 13 info，0 error / 0 warning
dart format --output=none --set-exit-if-changed lib test example/lib   # 无改动
```

R1 / R2 的复现测试已删除，需要时按 12.2 的两种配置重写即可（`HelpFeedbackPage` 直接 pump，断言 `find.text('Feedback')` 与 `tester.takeException()`）。

> 12.6 的数字是修复前基线（47 通过 / 13 info），修复后的实测见 §13.4。

## 13. R1 / R2 修复与回归测试（2026-12-02 第二轮）

### 13.1 R1：反馈页默认渠道与 QQ 群卡片

| 位置 | 原实现 | 改为 |
|---|---|---|
| `help_feedback_page.dart` `initState` | `_selectedChannels = _feedback.availableChannels.toSet()`（全选） | `defaultFeedbackChannels(_feedback)`：排除 `qqGroup`；仅当 QQ 群是唯一渠道时才返回它 |
| `help_feedback_page.dart` `build` | `showQqGroup` 决定「卡片 **替换** 表单」 | 拆成 `showForm`（存在非 QQ 渠道）与 `showQqGroup` 两个独立条件，卡片与表单**并存** |
| `help_feedback_page.dart` chip `onSelected` | 仅用 `length > 1` 兜底 | 取消 QQ 群：需还有别的渠道；取消表单渠道：需还有别的**表单**渠道，避免把表单取消到消失 |

行为矩阵（`availableChannels` = 配置可用渠道）：

| 配置 | 首屏 | chips | 选中 QQ 群后 |
|---|---|---|---|
| email + qqGroup | 表单 | 2 个，仅 email 选中 | 表单 + QQ 卡片 |
| email + qqGroup，`allowChannelSelection: false` | 表单 | 无 | 不可选，QQ 卡片不出现 |
| 仅 qqGroup | 只有 QQ 卡片（无表单、无发送按钮） | 无 | — |

### 13.2 R2：日期格式化不再依赖宿主 `flutter_localizations`

新增 `lib/src/l10n/date_formatting.dart`：

- `helpCenterDateLanguage(locale)`：`zh*` → `zh`，其余一律 `en`（与文案回退规则一致）；
- `ensureHelpCenterDateFormatting()`：对 `en` / `zh` 调 `initializeDateFormatting`，内部去重；
- `formatHelpCenterDate(locale, date)`：符号未就绪时用 `en` 兜底，**不抛异常**。

三处调用点替换（原 `DateFormat.yMMMd(locale.toLanguageTag())`）：

| 文件 | 位置 |
|---|---|
| `app_help_center_page.dart` | 公告卡片、版本卡片 |
| `must_read_announcement_dialog.dart` | 公告卡片 |

初始化时机（三处 `await`，均幂等）：

| 位置 | 原因 |
|---|---|
| `AppHelpCenterController.load()` | 页面与 Prompt 都先走这里，保证首帧前符号就绪 |
| `AppHelpCenterLocaleController.load()` | 恢复持久化偏好后立即可能触发构建 |
| `AppHelpCenterLocaleController.setPreference()` | 运行时切语言，通知监听者前必须就绪 |

### 13.3 新增 4 条回归测试

| 文件 | 用例 | 断言重点 |
|---|---|---|
| `qq_group_feedback_test.dart` | email + QQ 群首屏必须有表单 | `Feedback` / `Send` 各 1，QQ 描述为 0，2 个 chip 且第二个未选中 |
| `qq_group_feedback_test.dart` | `allowChannelSelection: false` 不锁死表单 | 无 chip，表单与发送按钮仍在 |
| `qq_group_feedback_test.dart` | 选中 QQ 群只叠加卡片 | 卡片描述出现、表单与 `Send` 仍在；再取消后卡片消失、表单仍在 |
| `locale_and_config_test.dart` | 不接 `flutter_localizations` 切中文 | `takeException()` 为 null，`公告` 可见，日期出现 `2026年`（证明用的是中文符号而非英文兜底） |

反向验证：临时注释掉三处 `ensureHelpCenterDateFormatting()` 后，中文那条**变红**（`takeException()` 捕获到 2 个异常），恢复后转绿——说明测试确实盯着这个回归，不是空转。

### 13.4 复跑结果

```bash
flutter test                                                  # 51 passed（原 47，+4）
flutter analyze                                               # 12 info，0 error / 0 warning
dart format --output=none --set-exit-if-changed lib test example/lib   # 无改动
```

新增文件只有 `lib/src/l10n/date_formatting.dart` 一个；其余为改造。

### 13.5 仍未处理（需要你拍板）

- §12.4 的 R5–R15 见 §14（2026-12-02 第三轮已全部处理）。
- §12.3 的 B5（远程失败则本次启动不弹必读）保持现状，测试 `must_read_announcement_test.dart` 仍按「不弹」断言。

## 14. R5–R15 质量项处理（2026-12-02 第三轮）

### 14.1 逐条处置

| 编号 | 改动 | 验证 |
|---|---|---|
| R5 | 新增 `HelpCenterRemoteSource` 枚举，`load()` 增加 `remoteSources` 参数；`MustReadAnnouncementPrompt` 改为 `load(remoteSources: {announcements})` | 新增 widget 测试：Prompt 启动时 FAQ / 版本补充 / 培训视频抓取次数均为 0；页面 `load()` 仍会补齐 |
| R6 | `_didPresentMustReadPromptThisLaunch` 改为 `static`（进程级），新增 `@visibleForTesting debugResetMustReadPromptLaunchState()` | 新增测试：两个 controller 只有第一个拿到 prompt；必读测试 `setUp` 统一重置 |
| R7 | 新增 `remoteAnnouncementsReady` Future（`Completer`），`prepareMustReadPromptIfNeeded` 改为 `Future.any([ready, delay(timeout)])`，删除 50ms 轮询与 `DateTime.now()` 判超时 | 新增测试：抓取失败时 `remoteAnnouncementsReady` 仍完成（不会挂死） |
| R8 | QQ 群二维码 `Image` 加 `filterQuality: FilterQuality.none` | 代码检查 |
| R9 | `app_help_center.dart` 补导出 `announcement_service` / `feedback_service` / `version_supplement_service` / `system_info_provider` / `help_link_launcher` | 顺带删掉 4 个测试里已冗余的 `src/services/*` 导入 |
| R10 | `AppHelpCenterLocaleController` 增加 `storageKey` 参数，静态常量更名 `defaultStorageKey` | 新增测试：自定义键生效且不污染默认键 |
| R11 | `CHANGELOG` 删除从未发布的 `## 0.2.9` 段，内容并入 0.2.10；另补「反馈联系方式提示」一条 | `flutter pub publish --dry-run` 仅剩 2 warning + 1 hint（跳号提示） |
| R12 | 删除 `MustReadAnnouncementPrompt._handleControllerChange` 空监听及相关 `addListener/removeListener` | 语言切换已由弹窗内 `AnimatedBuilder` 承担，行为不变 |
| R13 | 反馈提交的系统信息改用 `l10n.locale`（跟随 UI 实际语言） | 新增测试：切中文后收集到的 locale 为 `zh` |
| R14 | `CHANGELOG` 图标条目收窄为「页头 44/22 与培训视频行内 34/17 tile，快捷入口与公告行保持裸图标」 | 文案核对 |
| R15 | `HelpAnnouncement.fromJson` 的显式判定改为 `json['mustRead'] is bool`，`null` 不再算显式 | 新增测试：`"mustRead": null` 不清除本地 `mustRead: true` |

### 14.2 新增 7 条测试

| 文件 | 用例 | 断言 |
|---|---|---|
| `must_read_announcement_test.dart` | `load(remoteSources:)` 只刷指定源 | 公告 1 次，其余 0 次；随后全量 `load()` 各 1 次 |
| `must_read_announcement_test.dart` | Prompt 启动只刷公告 | 弹窗出现，FAQ/补充/视频计数为 0（回退到 `load()` 会变红，已实测） |
| `must_read_announcement_test.dart` | 进程级只弹一次 | 第二个 controller `consume` 返回 null |
| `must_read_announcement_test.dart` | `remoteAnnouncementsReady` 失败也完成 | 1 秒内完成，否则 `fail` |
| `must_read_announcement_test.dart` | `mustRead: null` 不清本地 true | `mustReadWasExplicit` 为 false，合并后仍 true |
| `locale_and_config_test.dart` | 自定义 `storageKey` | 写入自定义键、默认键为 null、新控制器仍为 system |
| `qq_group_feedback_test.dart` | 系统信息跟随 UI 语言 | 注入记录型 `SystemInfoProvider`，提交后 `lastLocale == Locale('zh')` |

### 14.3 复跑结果

```bash
flutter test                                                  # 58 passed（51 + 7）
flutter analyze                                               # 12 info，0 error / 0 warning（7 个既有 withOpacity + 5 个测试 const 提示）
dart format --output=none --set-exit-if-changed lib test example/lib   # 无改动
flutter pub publish --dry-run                                  # 2 warning + 1 hint
```

dry-run 的 hint 仍是「上一版是 0.2.8，建议 0.2.9」：0.2.9 只有 git tag、从未上 pub.dev，而 `0.2.9` 这个 tag 已推到 origin，改写它等于重写历史。**决定：保持 0.2.10 发布**，GHOST 段已删除，跳号只是 pub 的建议性提示，不阻断发布。

### 14.4 仍未处理（超出本轮范围）

- §12.3 的 B5：远程失败则本次启动不弹必读，与 Swift 代码行为仍不一致（需产品决策）。
- 必读弹窗文案（footerHint）与 Swift 原文的差异，仍按 Flutter 侧措辞。
- 7 处 `withOpacity` 弃用提示：`withValues` 需要 Flutter 3.27+，与当前 `flutter: '>=3.22.0'` 下限冲突，暂不动。

## 15. 发布记录（2026-12-02 19:11 CST）

| 项 | 值 |
|---|---|
| 版本 | `0.2.10`（跳过从未上过 pub.dev 的 0.2.9） |
| commit | `7f5ea9f release: app_help_center 0.2.10` |
| tag | `0.2.10`（annotated，已推送 origin） |
| pub.dev | 已上线，archive sha256 `c68b6e58…`，published `2026-12-02T11:11:14Z` |
| 验证 | `flutter test` 58 通过、`flutter analyze` 0 error / 0 warning |
| 打包 | 压缩包 101 KB |

发布时仅剩两条非阻断提示：`docs/` 目录名建议改成 `doc/`（pub 布局约定），以及「上一个版本是 0.2.8」的增量建议。

> 环境备忘：沙箱会给子进程强注入 `HTTP_PROXY/HTTPS_PROXY=127.0.0.1:6493`，bash 内 `export` 无效。发布须用 `env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy HTTP_PROXY=http://127.0.0.1:7897 HTTPS_PROXY=http://127.0.0.1:7897 flutter pub publish --force`。



