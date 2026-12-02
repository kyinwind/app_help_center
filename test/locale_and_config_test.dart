import 'package:app_help_center/app_help_center.dart';
import 'package:app_help_center/src/l10n/date_formatting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('locale preference maps to effective locale and persists', () async {
    final controller = AppHelpCenterLocaleController();
    await controller.load();
    expect(controller.preference, AppHelpCenterLocalePreference.system);
    expect(controller.effectiveLocale(const Locale('zh', 'CN')),
        const Locale('zh', 'CN'));

    await controller.setPreference(AppHelpCenterLocalePreference.zhHans);
    expect(controller.effectiveLocale(const Locale('en')), const Locale('zh'));

    final restored = AppHelpCenterLocaleController();
    await restored.load();
    expect(restored.preference, AppHelpCenterLocalePreference.zhHans);

    await controller.setPreference(AppHelpCenterLocalePreference.english);
    expect(controller.effectiveLocale(const Locale('zh')), const Locale('en'));
  });

  test('custom storageKey isolates the language preference', () async {
    final custom = AppHelpCenterLocaleController(
      storageKey: 'app.demo.language',
    );
    await custom.load();
    await custom.setPreference(AppHelpCenterLocalePreference.english);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app.demo.language'), 'english');
    expect(
      prefs.getString(AppHelpCenterLocaleController.defaultStorageKey),
      isNull,
    );

    final defaultController = AppHelpCenterLocaleController();
    await defaultController.load();
    expect(
      defaultController.preference,
      AppHelpCenterLocalePreference.system,
      reason: 'a custom key must not leak into the default preference',
    );
  });

  testWidgets('language selector updates the controller', (tester) async {
    final controller = AppHelpCenterLocaleController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AppHelpCenterLanguageSelector(controller: controller),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('System'), findsOneWidget);
    expect(find.text('简体中文'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(controller.preference, AppHelpCenterLocalePreference.english);
  });

  testWidgets('controller preference overrides config.locale and rebuilds',
      (tester) async {
    final controller = AppHelpCenterLocaleController();
    await controller.setPreference(AppHelpCenterLocalePreference.english);
    final config = AppHelpCenterConfig(
      appName: 'Demo',
      locale: const Locale('zh'),
    );

    await tester.pumpWidget(MaterialApp(
      home: AppHelpCenterPage(
        config: config,
        localeController: controller,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Help Center'), findsWidgets);

    await controller.setPreference(AppHelpCenterLocalePreference.zhHans);
    await tester.pumpAndSettle();

    expect(find.text('帮助中心'), findsWidgets);
  });

  testWidgets('switching to Chinese formats dates without host localization',
      (tester) async {
    // Hosts commonly skip flutter_localizations. Formatting must still work
    // and unsupported locales must degrade to English instead of throwing.
    expect(helpCenterDateLanguage(const Locale('zh', 'CN')), 'zh');
    expect(helpCenterDateLanguage(const Locale('fr')), 'en');

    final localeController = AppHelpCenterLocaleController();
    await localeController.load();
    final config = AppHelpCenterConfig(
      appName: 'Demo',
      announcements: [
        HelpAnnouncement(
          id: 'a1',
          title: 'Local notice',
          message: 'Body',
          publishedAt: DateTime(2026, 11, 23),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: AppHelpCenterPage(
        config: config,
        localeController: localeController,
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await localeController.setPreference(AppHelpCenterLocalePreference.zhHans);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('公告'), findsWidgets);
    expect(find.text('Local notice'), findsOneWidget);
    // Chinese date symbols are really loaded, not the English fallback.
    expect(find.textContaining('2026年'), findsWidgets);
  });

  testWidgets('accentColor overrides theme color on header icon',
      (tester) async {
    const accent = Color(0xFF123456);
    await tester.pumpWidget(MaterialApp(
      home: AppHelpCenterPage(
        config: const AppHelpCenterConfig(
          appName: 'Demo',
          accentColor: accent,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(find.byIcon(Icons.help_outline).first);
    expect(icon.color, accent);
  });

  test('system info includes app version and build number', () {
    final info = const SystemInfoProvider().collect(
      appName: 'Demo',
      locale: const Locale('zh'),
      appVersion: '1.2.3',
      buildNumber: '42',
    );

    expect(info, contains('App: Demo'));
    expect(info, contains('App version: 1.2.3'));
    expect(info, contains('Build: 42'));
    expect(info, contains('Locale: zh'));
  });
}
