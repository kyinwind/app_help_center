## 0.2.11

- Fixed must-read fallback so bundled notices still appear when the optional
  remote announcement request fails.
- Fixed concurrent initial loads announcing remote readiness too early.
- Prevented repeated must-read confirmation submissions and route pops.
- Restored the declared Flutter 3.22 compatibility for the must-read dialog.
- Fixed stale language-controller listeners when entry configuration changes.
- Aligned QQ-group-only submission behavior with SwiftHelpCenter by reporting
  it as informational instead of a successful submission.

## 0.2.10

- Added `HelpAnnouncement.mustRead` and a blocking confirmation dialog that supports one or many notices in a single window (`MustReadAnnouncementPrompt`, `MustReadAnnouncementDialog`). Confirmation is persisted separately from read state and survives restarts; `markAllAsRead()` does not replace confirmation.
- Added explicit `mustRead` flag tracking for remote announcements: a remote item that omits the field no longer clears a locally configured `mustRead: true` for the same id. Added `AnnouncementService.fetchWithFlags` and `parseAnnouncementsWithFlags` while keeping `fetch` compatible.
- Added QQ group feedback channel (`HelpQqGroupConfig`) with group number, host description, copy action, and optional QR image supplied as an `ImageProvider`.
- Discord is deprecated: it is no longer shown in the feedback UI or `availableChannels`, but its enum value, config field, sending code, and screenshot code remain for compatibility. Hosts that configured only Discord must add another channel before upgrading.
- Added `AppHelpCenterLocaleController` with system / Simplified Chinese / English preferences, persistence, and `AppHelpCenterLanguageSelector`. All help center entries accept the controller and rebuild when the preference changes.
- Added `AppHelpCenterConfig.accentColor` and `unreadColor` overrides.
- Added `HelpFeedbackConfig.appVersion` and `buildNumber`, included in collected feedback system information.
- Unified icon tile sizes for the help center header (44/22) and the training-video row tile (34/17); quick links and announcement rows keep bare icons.
- The feedback form shows a persistent hint that contact information is required for the developer to reply.
- Fixed the feedback page opening without any input fields when a QQ group was configured next to another channel: the group card now shows alongside the form instead of replacing it, and the group is no longer pre-selected by default.
- Fixed date formatting when the host app does not wire up `flutter_localizations` (previously `LocaleDataException` on language switch) and for unsupported device locales, which now fall back to English.
- The must-read prompt now refreshes announcements only (no duplicate FAQ, version, or video requests), waits on `remoteAnnouncementsReady` instead of polling, and is claimed once per process rather than once per controller.
- `load()` accepts `remoteSources` for partial refreshes, and `AppHelpCenterLocaleController` accepts a `storageKey`.
- Fixed `"mustRead": null` in remote JSON being treated as an explicit `false` and clearing a locally configured `mustRead: true`.
- Exported `AnnouncementService`, `FeedbackService`, `VersionSupplementService`, `SystemInfoProvider`, and `HelpLinkLauncher` so hosts can inject custom implementations.

## 0.2.8

- Added SwiftHelpCenter-compatible local and remote training videos.
- Added a responsive, expandable video section with Chinese and English copy.
- Matched the SwiftHelpCenter section order and training-video configuration shape.
- Added per-source loading/error state, parallel remote refresh, retry controls,
  request-generation isolation, and last-successful-snapshot fallback.
- Added `showAppHelpCenter` and `AppHelpCenterButton` standard entry APIs.

## 0.2.7

- Broadened `http`, `http_parser`, and `shared_preferences` constraints while
  preserving the APIs used by the package.
- Restored compatibility with Flutter 3.22 and platform forks by replacing
  `Color.withValues` with `Color.withOpacity`.

## 0.2.6

- Added remote FAQ JSON loading through `AppHelpCenterConfig.remoteFaqUrl`.
- Added `AppHelpCenterConfig.remoteFaqParser` for custom remote FAQ JSON schemas.
- Documented remote FAQ fallback and merge behavior: local FAQ items stay available when the network fails, matching IDs are updated, and new remote items are appended.

## 0.2.5

- Fixed built-in Chinese localization strings for the help center UI.
- Documented the internationalization boundary between the plugin and host apps.
- Clarified that `copyOverrides` is an advanced escape hatch, not a full translation table.
- Added API responsibility documentation for plugin-owned copy and host-owned product content.

## 0.2.4

- Displayed announcement published dates in help center announcement cards.

## 0.2.3

- Added HelpFeedbackConfig.dingTalkContentBuilder to customize DingTalk message content from the app layer.
- Kept DingTalk's default feedback message unchanged when no content builder is configured.
- Documented DingTalk keyword-security usage in the README.

## 0.2.2

- Added review prompt manager with dual click/day thresholds, four-button dialog (Rate Now / Later / Settings / Never), and persistent silent state via `AppHelpCenterConfig.reviewPrompt`.
- Added Discord webhook multipart image upload support in feedback service (`payload_json` + `files[]`).
- Added screenshot picker on the feedback page: tap to add, horizontal thumbnail preview, remove button, up to 5 images via `image_picker`.
- Added rate and tech support action buttons on the feedback page (mirrors SwiftHelpCenter `FeedbackView.feedbackActions`).
- Added character count display (1700-character limit) below the feedback text field.
- Added `image_picker` and `http_parser` dependencies.

## 0.2.1

- Relaxed the `intl` dependency constraint to support `>=0.19.0 <0.21.0`.
- Updated deprecated color opacity calls for newer Flutter SDKs.

## 0.2.0

- Added unified feedback configuration through `AppHelpCenterConfig.feedback`.
- Added built-in `HelpFeedbackPage`.
- Added email, web form, Discord webhook, DingTalk webhook, and custom submit channels.
- Added lightweight system information collection for feedback payloads.
- Updated the default feedback quick link to appear only when feedback is configured.
- Added remote version supplements for updating version history video/article links from JSON.

## 0.1.0

- Initial MVP release.
- Added help center page for announcements, version history, quick links, FAQ, support, feedback, and rating entry points.
- Added SwiftHelpCenter-compatible remote announcement JSON parsing.
- Added unread state storage with `shared_preferences`.
- Added URL-first external actions with `url_launcher`.
- Added built-in Chinese and English copy with caller overrides.
- Added example app, README, tests, and pub.dev metadata.
