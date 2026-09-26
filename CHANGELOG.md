## 0.2.9

- 提示用户反馈信息时需要输入邮箱，否则作者无法反馈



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
