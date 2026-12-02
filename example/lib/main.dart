import 'package:app_help_center/app_help_center.dart';
import 'package:flutter/material.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  late final _helpController = AppHelpCenterController(config: _config);
  late final _localeController = AppHelpCenterLocaleController();

  @override
  void dispose() {
    _helpController.dispose();
    _localeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'app_help_center example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepOrange,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: MustReadAnnouncementPrompt(
        controller: _helpController,
        localeController: _localeController,
        child: _ExampleHome(
          controller: _helpController,
          localeController: _localeController,
        ),
      ),
    );
  }
}

class _ExampleHome extends StatelessWidget {
  const _ExampleHome({
    required this.controller,
    required this.localeController,
  });

  final AppHelpCenterController controller;
  final AppHelpCenterLocaleController localeController;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('app_help_center example'),
        actions: [
          AppHelpCenterButton(
            config: _config,
            controller: controller,
            localeController: localeController,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Help center language'),
              const SizedBox(height: 12),
              AppHelpCenterLanguageSelector(controller: localeController),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () => showAppHelpCenter<void>(
                  context,
                  config: _config,
                  controller: controller,
                  localeController: localeController,
                ),
                icon: const Icon(Icons.help_outline),
                label: const Text('Open help center'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _config = AppHelpCenterConfig(
  appName: 'Demo App',
  accentColor: Colors.deepOrange,
  unreadColor: Colors.deepOrange,
  supportUrl: Uri.parse('https://example.com/support'),
  ratingUrl: Uri.parse('https://example.com/rate'),
  feedback: HelpFeedbackConfig(
    email: 'feedback@example.com',
    webFormUrl: Uri.parse('https://example.com/feedback'),
    qqGroup: const HelpQqGroupConfig(
      groupNumber: '123456789',
      description: 'Join the demo QQ group for version updates and support.',
    ),
    appVersion: '1.0.0',
    buildNumber: '1',
    submitHandler: (payload) async {
      debugPrint(payload.combinedContent);
    },
  ),
  reviewPrompt: ReviewPromptConfig(
    appName: 'Demo App',
    defaultClickThreshold: 5,
    defaultDaysThreshold: 3,
    onReview: () {
      debugPrint('Open your store listing or in-app review flow here.');
    },
  ),
  remoteAnnouncementsUrl: Uri.parse('https://example.com/announcements.json'),
  remoteVersionSupplementUrl:
      Uri.parse('https://example.com/version-supplements.json'),
  trainingVideos: TrainingVideoConfig(
    items: [
      TrainingVideo(
        id: 'getting-started',
        title: 'Getting started',
        url: Uri.parse('https://example.com/training/getting-started'),
      ),
    ],
    remoteUrl: Uri.parse('https://example.com/training-videos.json'),
  ),
  announcements: [
    HelpAnnouncement(
      id: 'welcome-help-center',
      title: 'Welcome to the help center',
      message:
          'Use this area for product announcements, support notices, and user communication.',
      publishedAt: DateTime(2026, 6, 3),
      level: HelpAnnouncementLevel.info,
      linkTitle: 'View project',
      linkUrl: Uri.parse('https://github.com/kyinwind/app_help_center'),
      isPinned: true,
    ),
    HelpAnnouncement(
      id: 'important-data-migration',
      title: 'Data migration notice',
      message:
          'Local data is migrated on first launch. Do not close the app during migration.',
      publishedAt: DateTime(2026, 12, 2),
      level: HelpAnnouncementLevel.critical,
      isPinned: true,
      mustRead: true,
    ),
    HelpAnnouncement(
      id: 'scheduled-maintenance',
      title: 'Support maintenance notice',
      message:
          'The support page may be briefly unavailable during maintenance. Email feedback remains available.',
      publishedAt: DateTime(2026, 6),
      level: HelpAnnouncementLevel.warning,
      expiresAt: DateTime(2026, 7),
    ),
  ],
  versionHistory: [
    VersionHistoryItem(
      versionName: 'v1.1.0',
      publishedAt: DateTime(2026, 6, 6),
      changes:
          '1. Added remote announcements\n2. Improved help center layout\n3. Fixed several experience issues',
      videoTitle: 'Release walkthrough',
      videoLinks: [
        HelpVideoLink(title: 'YouTube', url: Uri.parse('https://youtube.com')),
        HelpVideoLink(
          title: 'Bilibili',
          url: Uri.parse('https://bilibili.com'),
        ),
      ],
    ),
    VersionHistoryItem(
      versionName: 'v1.0.0',
      publishedAt: DateTime(2026, 5, 20),
      changes:
          'Initial release with help center, FAQ, quick links, and rating entry points.',
    ),
  ],
  quickLinks: [
    HelpQuickLink.url(
      title: 'User guide',
      subtitle: 'Read the online documentation',
      icon: Icons.menu_book_outlined,
      url: Uri.parse('https://example.com/guide'),
    ),
  ],
  faqItems: [
    const HelpFaqItem(
      question: 'How do I get started?',
      answer:
          'Import app_help_center, create an AppHelpCenterConfig, then show AppHelpCenterPage.',
    ),
    const HelpFaqItem(
      question: 'Which remote announcement format is supported?',
      answer:
          'Use a SwiftHelpCenter-style JSON array or wrap the array in an announcements field.',
    ),
  ],
);
