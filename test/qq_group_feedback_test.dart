import 'dart:convert';

import 'package:app_help_center/app_help_center.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('QQ group config validates required strings', () {
    expect(
      const HelpQqGroupConfig(groupNumber: '  ', description: 'desc').isValid,
      isFalse,
    );
    expect(
      const HelpQqGroupConfig(groupNumber: '123', description: ' ').isValid,
      isFalse,
    );
    expect(
      const HelpQqGroupConfig(groupNumber: ' 123 ', description: ' desc ')
          .isValid,
      isTrue,
    );
  });

  test('availableChannels hides Discord and orders QQ group after email', () {
    final config = HelpFeedbackConfig(
      email: 'feedback@example.com',
      qqGroup: const HelpQqGroupConfig(groupNumber: '123', description: 'desc'),
      webFormUrl: Uri.parse('https://example.com/form'),
      dingTalkWebhookUrl: Uri.parse('https://example.com/dingtalk'),
      submitHandler: (payload) async {},
      // ignore: deprecated_member_use
      discordWebhookUrl: Uri.parse('https://example.com/discord'),
    );

    expect(config.availableChannels, [
      HelpFeedbackChannel.email,
      HelpFeedbackChannel.qqGroup,
      HelpFeedbackChannel.webForm,
      HelpFeedbackChannel.dingTalkWebhook,
      HelpFeedbackChannel.custom,
    ]);
  });

  test('Discord-only configuration has no available channel', () {
    final config = HelpFeedbackConfig(
      // ignore: deprecated_member_use
      discordWebhookUrl: Uri.parse('https://example.com/discord'),
    );
    expect(config.availableChannels, isEmpty);
    expect(config.isConfigured, isFalse);
  });

  testWidgets('email + QQ group opens with the feedback form, not the card',
      (tester) async {
    const description = 'Join our QQ group for help.';
    const config = AppHelpCenterConfig(
      appName: 'Demo',
      feedback: HelpFeedbackConfig(
        email: 'feedback@example.com',
        qqGroup: HelpQqGroupConfig(
          groupNumber: '123456789',
          description: description,
        ),
      ),
    );

    await tester.pumpWidget(const MaterialApp(
      home: HelpFeedbackPage(config: config),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Feedback'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
    expect(find.text(description), findsNothing);

    final chips = tester
        .widgetList<FilterChip>(find.byType(FilterChip))
        .toList(growable: false);
    expect(chips, hasLength(2));
    expect(chips[0].selected, isTrue, reason: 'email stays pre-selected');
    expect(chips[1].selected, isFalse, reason: 'QQ group must not be default');
  });

  testWidgets('allowChannelSelection:false still renders the feedback form',
      (tester) async {
    const config = AppHelpCenterConfig(
      appName: 'Demo',
      feedback: HelpFeedbackConfig(
        email: 'feedback@example.com',
        allowChannelSelection: false,
        qqGroup: HelpQqGroupConfig(
          groupNumber: '123456789',
          description: 'Join our QQ group for help.',
        ),
      ),
    );

    await tester.pumpWidget(const MaterialApp(
      home: HelpFeedbackPage(config: config),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(FilterChip), findsNothing);
    expect(find.text('Feedback'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
    expect(find.text('Join our QQ group for help.'), findsNothing);
  });

  testWidgets('selecting the QQ group adds its card without hiding the form',
      (tester) async {
    const description = 'Join our QQ group for help.';
    const config = AppHelpCenterConfig(
      appName: 'Demo',
      feedback: HelpFeedbackConfig(
        email: 'feedback@example.com',
        qqGroup: HelpQqGroupConfig(
          groupNumber: '123456789',
          description: description,
        ),
      ),
    );

    await tester.pumpWidget(const MaterialApp(
      home: HelpFeedbackPage(config: config),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'QQ Group'));
    await tester.pumpAndSettle();

    expect(find.text(description), findsOneWidget);
    expect(find.text('Feedback'), findsOneWidget,
        reason: 'the form must stay usable alongside the group card');
    expect(find.text('Send'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'QQ Group'));
    await tester.pumpAndSettle();

    expect(find.text(description), findsNothing);
    expect(find.text('Feedback'), findsOneWidget);
  });

  testWidgets('QQ group-only configuration shows group details and no form',
      (tester) async {
    const groupNumber = '123456789';
    const description = 'Join our QQ group for help.';

    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') return null;
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': groupNumber};
      }
      return null;
    });

    final config = AppHelpCenterConfig(
      appName: 'Demo',
      feedback: HelpFeedbackConfig(
        qqGroup: HelpQqGroupConfig(
          groupNumber: groupNumber,
          description: description,
          qrCodeImage: MemoryImage(Uint8List.fromList([
            137, 80, 78, 71, 13, 10, 26, 10, //
            0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0,
            0, 31, 21, 196, 137, //
            0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 255, 255, 255, 255, 0,
            0, 255, 255, 255, 255, //
            0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
          ])),
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(
      home: HelpFeedbackPage(config: config),
    ));
    await tester.pumpAndSettle();

    expect(find.text(description), findsOneWidget);
    expect(find.text(groupNumber), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Feedback'), findsNothing);
    expect(find.text('Send'), findsNothing);
    expect(find.text('Discord'), findsNothing);

    await tester.tap(find.text('Copy number'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Group number copied'), findsOneWidget);
  });

  test('QQ group submit is informational and sends no request', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('', 200);
    });
    final service = FeedbackService(client: client);

    await expectLater(
      service.submit(
        config: HelpFeedbackConfig(
          qqGroup: const HelpQqGroupConfig(
            groupNumber: '123',
            description: 'desc',
          ),
        ),
        payload: const HelpFeedbackPayload(
          content: 'hello',
          channels: [HelpFeedbackChannel.qqGroup],
        ),
      ),
      throwsStateError,
    );

    expect(requests, isEmpty);
  });

  test('Discord submit still works when called directly', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('', 200);
    });
    final service = FeedbackService(client: client);

    await service.submit(
      config: HelpFeedbackConfig(
        // ignore: deprecated_member_use
        discordWebhookUrl: Uri.parse('https://example.com/discord'),
      ),
      payload: HelpFeedbackPayload(
        content: 'hello',
        // ignore: deprecated_member_use
        channels: const [HelpFeedbackChannel.discordWebhook],
      ),
    );

    expect(requests, hasLength(1));
    expect(requests.first.url, Uri.parse('https://example.com/discord'));
    expect(jsonDecode(requests.first.body)['content'], 'hello');
  });

  testWidgets('feedback system info uses the language shown in the UI',
      (tester) async {
    final provider = _RecordingSystemInfoProvider();
    final localeController = AppHelpCenterLocaleController();
    await localeController.setPreference(AppHelpCenterLocalePreference.zhHans);

    final config = AppHelpCenterConfig(
      appName: 'Demo',
      feedback: HelpFeedbackConfig(submitHandler: (payload) async {}),
    );

    await tester.pumpWidget(MaterialApp(
      home: HelpFeedbackPage(
        config: config,
        localeController: localeController,
        systemInfoProvider: provider,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'hello');
    await tester.tap(find.text('发送'));
    await tester.pumpAndSettle();

    expect(provider.lastLocale, const Locale('zh'));
  });
}

class _RecordingSystemInfoProvider extends SystemInfoProvider {
  Locale? lastLocale;

  @override
  String collect({
    required String appName,
    Locale? locale,
    String? appVersion,
    String? buildNumber,
  }) {
    lastLocale = locale;
    return super.collect(
      appName: appName,
      locale: locale,
      appVersion: appVersion,
      buildNumber: buildNumber,
    );
  }
}
