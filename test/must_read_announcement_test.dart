import 'dart:async';
import 'dart:convert';

import 'package:app_help_center/app_help_center.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  HelpAnnouncement notice(
    String id, {
    bool mustRead = false,
    bool pinned = false,
    DateTime? publishedAt,
    DateTime? expiresAt,
  }) {
    return HelpAnnouncement(
      id: id,
      title: 'Title $id',
      message: 'Message $id',
      publishedAt: publishedAt ?? DateTime(2026, 6, 1),
      isPinned: pinned,
      expiresAt: expiresAt,
      mustRead: mustRead,
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The prompt can only be claimed once per process, so each test starts from
    // a clean launch.
    AppHelpCenterController.debugResetMustReadPromptLaunchState();
  });

  test('mustRead defaults false and survives JSON round trip', () {
    final plain = notice('plain');
    expect(plain.mustRead, isFalse);

    final restored = HelpAnnouncement.fromJson(jsonDecode(jsonEncode({
      ...plain.toJson(),
      'mustRead': true,
    })));
    expect(restored.mustRead, isTrue);
    expect(restored.mustReadWasExplicit, isTrue);

    final snakeCase = HelpAnnouncement.fromJson({
      'id': 'snake',
      'title': 'Snake',
      'message': 'Snake',
      'publishedAt': '2026-06-01',
      'must_read': true,
    });
    expect(snakeCase.mustRead, isTrue);
  });

  test('parseAnnouncementsWithFlags records only explicit flags', () {
    final result = AnnouncementService.parseAnnouncementsWithFlags([
      {'id': 'on', 'title': 'On', 'message': 'On', 'mustRead': true},
      {'id': 'off', 'title': 'Off', 'message': 'Off', 'mustRead': false},
      {'id': 'missing', 'title': 'Missing', 'message': 'Missing'},
    ]);

    expect(result.mustReadOverrides, {'on': true, 'off': false});
    expect(result.items.map((item) => item.id), ['on', 'off', 'missing']);
  });

  test('remote explicit mustRead overrides local value', () async {
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('a', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: _FlagsAnnouncementService(
        [notice('a').copyWith(mustReadWasExplicit: true)],
        const {'a': false},
      ),
    );

    await controller.load();

    expect(controller.announcements.single.mustRead, isFalse);
    expect(controller.pendingMustReadAnnouncements, isEmpty);
  });

  test('remote without mustRead inherits local true for the same id', () async {
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('a', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: _FlagsAnnouncementService(
        [notice('a')],
        const {},
      ),
    );

    await controller.load();

    expect(controller.announcements.single.mustRead, isTrue);
    expect(
        controller.pendingMustReadAnnouncements.map((item) => item.id), ['a']);
  });

  test('pending filters expired items and keeps pinned order', () {
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [
          notice('new', mustRead: true, publishedAt: DateTime(2026, 6, 3)),
          notice(
            'pinned',
            mustRead: true,
            pinned: true,
            publishedAt: DateTime(2026, 5, 1),
          ),
          notice(
            'expired',
            mustRead: true,
            expiresAt: DateTime(2025),
          ),
        ],
      ),
    );

    expect(
      controller.pendingMustReadAnnouncements.map((item) => item.id),
      ['pinned', 'new'],
    );
  });

  test(
      'acknowledge writes both read and confirmed keys, markAllAsRead does not',
      () async {
    final config = AppHelpCenterConfig(
      appName: 'Demo',
      markExistingVersionsAsReadOnFirstLoad: false,
      announcements: [notice('a', mustRead: true)],
    );
    final controller = AppHelpCenterController(config: config);
    await controller.load();

    await controller.markAllAsRead();
    expect(controller.hasPendingMustReadAnnouncements, isTrue);

    await controller.acknowledgeMustReadAnnouncements();
    expect(controller.hasPendingMustReadAnnouncements, isFalse);
    expect(controller.isAnnouncementUnread(notice('a')), isFalse);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(config.announcementStorageKey), contains('a'));
    expect(
      prefs.getStringList(config.mustReadAcknowledgementKey),
      contains('a'),
    );

    final restarted = AppHelpCenterController(config: config);
    await restarted.load(refreshRemote: false);
    expect(restarted.hasPendingMustReadAnnouncements, isFalse);
  });

  test('resetReadState clears all three storage keys', () async {
    final config = AppHelpCenterConfig(
      appName: 'Demo',
      announcements: [notice('a', mustRead: true)],
    );
    final controller = AppHelpCenterController(config: config);
    await controller.load(refreshRemote: false);
    await controller.acknowledgeMustReadAnnouncements();

    await controller.resetReadState();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(config.announcementStorageKey), isNull);
    expect(prefs.getStringList(config.mustReadAcknowledgementKey), isNull);
    expect(controller.consumeMustReadPromptIfNeeded(), isNotNull);
  });

  test('consume only returns one prompt per launch', () {
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('a', mustRead: true)],
      ),
    );

    expect(controller.consumeMustReadPromptIfNeeded(), hasLength(1));
    expect(controller.consumeMustReadPromptIfNeeded(), isNull);
  });

  test('prepare waits for late remote announcements before consuming',
      () async {
    final gate = Completer<void>();
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('local', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: _DeferredFlagsAnnouncementService(
        gate.future,
        [
          notice('remote', mustRead: true).copyWith(mustReadWasExplicit: true),
        ],
      ),
    );

    final loading = controller.load();
    final preparing = controller.prepareMustReadPromptIfNeeded(
        timeout: const Duration(seconds: 2));

    await Future<void>.delayed(const Duration(milliseconds: 60));
    gate.complete();
    await loading;
    final items = await preparing;

    expect(items, hasLength(2));
    expect(items!.map((item) => item.id), ['local', 'remote']);
  });

  test('failed remote fetch still presents bundled must-read notices',
      () async {
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('local', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: const _FailingFlagsAnnouncementService(),
    );

    await controller.load();
    final items = await controller.prepareMustReadPromptIfNeeded(
      timeout: const Duration(milliseconds: 100),
    );

    expect(items, hasLength(1));
    expect(items!.single.id, 'local');
  });

  test('concurrent initial loads wait for the same announcement request',
      () async {
    final gate = Completer<void>();
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('local', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: _DeferredFlagsAnnouncementService(
        gate.future,
        [notice('remote', mustRead: true)],
      ),
    );

    final firstLoad = controller.load(
      remoteSources: const {HelpCenterRemoteSource.announcements},
    );
    final secondLoad = controller.load(
      remoteSources: const {HelpCenterRemoteSource.announcements},
    );
    var ready = false;
    controller.remoteAnnouncementsReady.then((_) => ready = true);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(ready, isFalse);
    gate.complete();
    await Future.wait([firstLoad, secondLoad]);

    final items = await controller.prepareMustReadPromptIfNeeded();
    expect(items!.map((item) => item.id), ['local', 'remote']);
  });

  testWidgets('confirm button ignores repeated taps while saving',
      (tester) async {
    final gate = Completer<void>();
    var confirmations = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MustReadAnnouncementDialog(
          items: [notice('a', mustRead: true)],
          accentColor: Colors.blue,
          l10n: const AppHelpCenterLocalizations(locale: Locale('en')),
          openUrl: (_) async {},
          confirm: () async {
            confirmations++;
            await gate.future;
          },
        ),
      ),
    ));

    await tester.tap(find.text('I understand'));
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(confirmations, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete();
    await tester.pump();
  });

  testWidgets('dialog shows a single notice and confirms it', (tester) async {
    final item = notice('a', mustRead: true);
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(appName: 'Demo', announcements: [item]),
    );

    await tester.pumpWidget(MaterialApp(
      home: MustReadAnnouncementPrompt(
        controller: controller,
        child: const Scaffold(body: Text('Home')),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Please read'), findsOneWidget);
    expect(find.text('Title a'), findsOneWidget);
    expect(find.text('I understand'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);

    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();

    expect(find.text('Please read'), findsNothing);
    expect(controller.hasPendingMustReadAnnouncements, isFalse);
  });

  testWidgets('dialog shows multiple notices and details link keeps it open',
      (tester) async {
    final opened = <Uri>[];
    final withLink = notice(
      'a',
      mustRead: true,
    ).copyWith(
      linkTitle: 'View project',
      linkUrl: Uri.parse('https://example.com/a'),
    );
    final linkedController = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [withLink, notice('b', mustRead: true)],
      ),
    );

    await tester.pumpWidget(MaterialApp(
      home: MustReadAnnouncementPrompt(
        controller: linkedController,
        openUrl: (uri) async => opened.add(uri),
        child: const Scaffold(body: Text('Home')),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('2 notices'), findsOneWidget);
    expect(find.text('Title a'), findsOneWidget);
    expect(find.text('Title b'), findsOneWidget);

    await tester.tap(find.text('View project'));
    await tester.pumpAndSettle();

    expect(opened, [Uri.parse('https://example.com/a')]);
    expect(find.text('Please read'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Please read'), findsOneWidget);
  });

  test('load(remoteSources:) refreshes only the requested sources', () async {
    var announcementFetches = 0;
    var faqFetches = 0;
    var supplementFetches = 0;
    var videoFetches = 0;

    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('local', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
        remoteFaqUrl: Uri.parse('https://example.com/faq.json'),
        remoteVersionSupplementUrl: Uri.parse('https://example.com/v.json'),
        trainingVideos: TrainingVideoConfig(
          remoteUrl: Uri.parse('https://example.com/videos.json'),
        ),
      ),
      announcementService: _CountingAnnouncementService(
        () => announcementFetches++,
      ),
      faqService: _CountingFaqService(() => faqFetches++),
      versionSupplementService:
          _CountingVersionSupplementService(() => supplementFetches++),
      trainingVideoService: _CountingTrainingVideoService(() => videoFetches++),
    );

    await controller.load(
      remoteSources: const {HelpCenterRemoteSource.announcements},
    );

    expect(announcementFetches, 1);
    expect(faqFetches, 0, reason: 'the prompt must not warm the FAQ source');
    expect(supplementFetches, 0);
    expect(videoFetches, 0);

    // The help center page still refreshes everything it needs afterwards.
    await controller.load();
    expect(faqFetches, 1);
    expect(supplementFetches, 1);
    expect(videoFetches, 1);
  });

  testWidgets('the prompt only refreshes announcements on startup',
      (tester) async {
    var faqFetches = 0;
    var supplementFetches = 0;
    var videoFetches = 0;

    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('local', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
        remoteFaqUrl: Uri.parse('https://example.com/faq.json'),
        remoteVersionSupplementUrl: Uri.parse('https://example.com/v.json'),
        trainingVideos: TrainingVideoConfig(
          remoteUrl: Uri.parse('https://example.com/videos.json'),
        ),
      ),
      announcementService: _CountingAnnouncementService(() {}),
      faqService: _CountingFaqService(() => faqFetches++),
      versionSupplementService:
          _CountingVersionSupplementService(() => supplementFetches++),
      trainingVideoService: _CountingTrainingVideoService(() => videoFetches++),
    );

    await tester.pumpWidget(MaterialApp(
      home: MustReadAnnouncementPrompt(
        controller: controller,
        child: const Scaffold(body: Text('Home')),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Please read'), findsOneWidget);
    expect(faqFetches, 0);
    expect(supplementFetches, 0);
    expect(videoFetches, 0);
  });

  test('the prompt is claimed once per process across controllers', () {
    final config = AppHelpCenterConfig(
      appName: 'Demo',
      announcements: [notice('a', mustRead: true)],
    );
    final firstWindow = AppHelpCenterController(config: config);
    final secondWindow = AppHelpCenterController(config: config);

    expect(firstWindow.consumeMustReadPromptIfNeeded(), hasLength(1));
    expect(
      secondWindow.consumeMustReadPromptIfNeeded(),
      isNull,
      reason: 'a second controller must not show the prompt again',
    );
  });

  test('remoteAnnouncementsReady completes when the fetch fails', () async {
    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: const _FailingFlagsAnnouncementService(),
    );

    await controller.load();
    await controller.remoteAnnouncementsReady.timeout(
      const Duration(seconds: 1),
      onTimeout: () => fail('remoteAnnouncementsReady never completed'),
    );
  });

  test('mustRead:null in remote JSON does not clear a local mustRead',
      () async {
    const raw = '[{"id":"a","title":"T","message":"M","mustRead":null}]';
    final parsed = AnnouncementService.parseAnnouncementsWithFlags(
      jsonDecode(raw),
    );
    expect(parsed.mustReadOverrides, isEmpty);
    expect(
      HelpAnnouncement.fromJson(jsonDecode(
        '{"id":"a","title":"T","message":"M","mustRead":null}',
      )).mustReadWasExplicit,
      isFalse,
    );

    final controller = AppHelpCenterController(
      config: AppHelpCenterConfig(
        appName: 'Demo',
        announcements: [notice('a', mustRead: true)],
        remoteAnnouncementsUrl: Uri.parse('https://example.com/a.json'),
      ),
      announcementService: _RawFlagsAnnouncementService(raw),
    );

    await controller.load();
    expect(controller.announcements.single.mustRead, isTrue);
  });
}

class _CountingAnnouncementService extends AnnouncementService {
  _CountingAnnouncementService(this.onFetch);

  final void Function() onFetch;

  @override
  Future<List<HelpAnnouncement>> fetch(AppHelpCenterConfig config) async {
    onFetch();
    return const [];
  }
}

class _RawFlagsAnnouncementService extends AnnouncementService {
  _RawFlagsAnnouncementService(this.raw);

  final String raw;

  @override
  Future<AnnouncementFetchResult> fetchWithFlags(
    AppHelpCenterConfig config,
  ) async =>
      AnnouncementService.parseAnnouncementsWithFlags(jsonDecode(raw));
}

class _CountingFaqService extends FaqService {
  _CountingFaqService(this.onFetch);

  final void Function() onFetch;

  @override
  Future<List<HelpFaqItem>> fetch(AppHelpCenterConfig config) async {
    onFetch();
    return const [];
  }
}

class _CountingVersionSupplementService extends VersionSupplementService {
  _CountingVersionSupplementService(this.onFetch);

  final void Function() onFetch;

  @override
  Future<List<VersionHistorySupplement>> fetch(
    AppHelpCenterConfig config,
  ) async {
    onFetch();
    return const [];
  }
}

class _CountingTrainingVideoService extends TrainingVideoService {
  _CountingTrainingVideoService(this.onFetch);

  final void Function() onFetch;

  @override
  Future<List<TrainingVideo>> fetch(AppHelpCenterConfig config) async {
    onFetch();
    return const [];
  }
}

class _FlagsAnnouncementService extends AnnouncementService {
  _FlagsAnnouncementService(this.items, [this.overrides = const {}]);

  final List<HelpAnnouncement> items;
  final Map<String, bool> overrides;

  @override
  Future<List<HelpAnnouncement>> fetch(AppHelpCenterConfig config) async =>
      items;

  @override
  Future<AnnouncementFetchResult> fetchWithFlags(
    AppHelpCenterConfig config,
  ) async =>
      (items: items, mustReadOverrides: overrides);
}

class _DeferredFlagsAnnouncementService extends AnnouncementService {
  _DeferredFlagsAnnouncementService(this.gate, this.items);

  final Future<void> gate;
  final List<HelpAnnouncement> items;

  @override
  Future<AnnouncementFetchResult> fetchWithFlags(
    AppHelpCenterConfig config,
  ) async {
    await gate;
    return (
      items: items,
      mustReadOverrides: {
        for (final item in items)
          if (item.mustReadWasExplicit) item.id: item.mustRead,
      },
    );
  }
}

class _FailingFlagsAnnouncementService extends AnnouncementService {
  const _FailingFlagsAnnouncementService();

  @override
  Future<AnnouncementFetchResult> fetchWithFlags(
    AppHelpCenterConfig config,
  ) async {
    throw StateError('offline');
  }
}
