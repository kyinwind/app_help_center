# SwiftHelpCenter 到 app_help_center 概念映射

本文档记录 Flutter 版第一阶段 MVP 与 SwiftHelpCenter 的概念对应关系。

## 总体原则

- 保留 SwiftHelpCenter 的产品概念和用户体验。
- 不复制 SwiftUI、AppKit、UIKit 专属 API。
- Flutter 版第一版保持轻量，以 Flutter Widget、Dart model 和 URL-first 外部动作作为核心。
- 第二版开始再补更开放的反馈、评分提醒和平台回调能力。

## 核心入口

| SwiftHelpCenter | app_help_center | 说明 |
| --- | --- | --- |
| `SHCHelpCenterConfiguration` | `AppHelpCenterConfig` | 帮助中心配置模型 |
| `SHCHelpCenterManager` | `AppHelpCenterController` | 状态、刷新、未读、打开链接 |
| `SHCVersionHistoryListView` | `AppHelpCenterPage` | 帮助中心主页面 |
| `SHCHelpButton` | `AppHelpCenterButton` | 标准入口按钮，红点只看未读内容 |
| `SHCHelpNavigationLink` | `showAppHelpCenter` | 用 `Navigator` 打开标准帮助中心页面 |
| `SHCMustReadAnnouncementView` | `MustReadAnnouncementPrompt` / `MustReadAnnouncementDialog` | 挂在首页内，单弹窗支持一条或多条公告 |
| `SHCAppLanguageManager` | `AppHelpCenterLocaleController` | 三态偏好 + 持久化 |
| Swift QQ 群反馈 | `HelpQqGroupConfig` | 信息性渠道，二维码用 `ImageProvider` |

## 数据模型

| SwiftHelpCenter | app_help_center | 说明 |
| --- | --- | --- |
| `SHCAnnouncementItem` | `HelpAnnouncement` | 公告模型 |
| `SHCAnnouncementLevel` | `HelpAnnouncementLevel` | 公告级别：`info`、`success`、`warning`、`critical` |
| `SHCVersionHistoryItem` | `VersionHistoryItem` | 版本历史 |
| `SHCVersionHistorySupplement` | `VersionHistorySupplement` | 远程版本补充信息 |
| `SHCHelpVideoLink` | `HelpVideoLink` | 版本视频链接 |
| `SHCHelpFAQItem` | `HelpFaqItem` | FAQ |
| `SHCHelpQuickLinkItem` | `HelpQuickLink` | 快速入口 |
| `SHCHelpQuickLinkAction` | `HelpQuickLinkActionType` | URL、反馈、评分、技术支持 |

## 行为映射

| SwiftHelpCenter 行为 | app_help_center 第一版实现 |
| --- | --- |
| 本地公告 | 已支持 |
| 远程公告 JSON | 已支持 |
| SwiftHelpCenter 公告 JSON 字段 | 已兼容 |
| 公告置顶 | 已支持 |
| 公告过期时间 | 已支持 |
| 公告未读状态 | 已支持 |
| 必读公告强制确认（单条/多条） | 已支持，一个弹窗内合并多条 |
| 远程 `mustRead` 显式覆盖 | 已支持，缺失时继承本地同 id 值 |
| QQ 群反馈渠道 | 已支持，信息展示 + 复制群号 + 可选二维码 |
| Discord 渠道 | 代码保留但标弃用，UI 不再显示 |
| 运行时语言切换 | 已支持，系统 / 简体中文 / English |
| 强调色与未读色覆盖 | 已支持，通过 config 传入 |
| 版本历史默认显示最新一条 | 已支持 |
| 展开全部版本历史 | 已支持 |
| 版本视频链接 | 已支持 |
| 远程版本补充 JSON | 已支持，使用 `remoteVersionSupplementUrl` |
| FAQ 展开项 | 已支持 |
| 快速入口 | 已支持 |
| 默认反馈/评分/支持入口 | 已支持，基于配置自动出现 |
| App Store 版本检测 | 刻意不移植，入口红点只看未读内容 |
| 原生评分弹窗 | 不移植，使用内置四按钮评分提醒 + URL-first 评分入口 |
| 反馈表单 | 已支持 |
| 评分提醒管理 | 已支持 |
| Swift 0.2.8 本地化缓存 / 诊断探针 | 刻意不移植，Flutter 使用 const map 查表 |
| DesignSystem 独立组件库 | Flutter 版不复刻独立设计系统 |

## 远程公告 JSON 兼容字段

app_help_center 第一版兼容 SwiftHelpCenter 示例公告字段：

- `id`
- `title`
- `message`
- `publishedAt`
- `level`
- `linkTitle`
- `linkURL`
- `isPinned`
- `expiresAt`
- `mustRead`

也额外兼容部分 Flutter/Dart 风格别名：

- `body`
- `linkUrl`
- `url`
- `published_at`
- `expires_at`
- `is_pinned`
- `must_read`

## 远程版本补充 JSON 兼容字段

app_help_center 兼容 SwiftHelpCenter 的版本补充字段：

- `id`
- `videoTitle`
- `videoLinks`

其中 `id` 会按以下顺序匹配本地版本历史：

- 本地版本项 `id`
- 本地版本项 `versionName`
- 去掉开头 `v` 并转小写后的版本号，例如 `v1.8.2` 可匹配 `1.8.2`

## 第一版刻意不做的事情

- 不内置客服 SDK。
- Discord 渠道已弃用：代码保留但 UI 不再显示，彻底删除另开一版。
- 不依赖原生 in-app review 插件。
- 不解析 `CHANGELOG.md`。
- 不实现独立窗口 presenter。
- 不复制 SwiftHelpCenter 的 SwiftUI DesignSystem。
