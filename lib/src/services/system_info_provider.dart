import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Collects lightweight app and platform details for feedback payloads.
class SystemInfoProvider {
  /// Creates a system information provider.
  const SystemInfoProvider();

  /// Collects app/version/build, platform, locale, and Flutter build mode.
  String collect({
    required String appName,
    Locale? locale,
    String? appVersion,
    String? buildNumber,
  }) {
    return [
      'App: $appName',
      if (appVersion != null && appVersion.isNotEmpty)
        'App version: $appVersion',
      if (buildNumber != null && buildNumber.isNotEmpty) 'Build: $buildNumber',
      'Platform: ${defaultTargetPlatform.name}',
      'Locale: ${locale?.toLanguageTag() ?? PlatformDispatcher.instance.locale.toLanguageTag()}',
      'Flutter mode: ${kReleaseMode ? 'release' : kProfileMode ? 'profile' : 'debug'}',
    ].join('\n');
  }
}
