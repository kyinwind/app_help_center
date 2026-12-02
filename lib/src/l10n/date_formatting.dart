import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Date languages with bundled intl symbols for the built-in help center.
///
/// The plugin ships Chinese and English copy, so those are the only two date
/// languages it ever formats.
const _supportedDateLanguages = ['en', 'zh'];

/// Collapses any locale (`zh_Hans_CN`, `en_US`, `fr`, ...) onto a date language
/// the help center can actually format.
///
/// Unsupported device locales fall back to English, matching the copy fallback
/// in [AppHelpCenterLocalizations].
String helpCenterDateLanguage(Locale locale) {
  return locale.languageCode.toLowerCase() == 'zh' ? 'zh' : 'en';
}

final _initializedLanguages = <String>{};

/// Loads intl date symbols for the help center languages.
///
/// Call this before the first build. Formatting also degrades gracefully
/// without it, so a missed call never throws.
Future<void> ensureHelpCenterDateFormatting() async {
  for (final language in _supportedDateLanguages) {
    if (_initializedLanguages.contains(language)) continue;
    await initializeDateFormatting(language);
    _initializedLanguages.add(language);
  }
}

/// Formats [date] in the given UI locale without requiring host setup.
///
/// Hosts often skip `flutter_localizations`, which leaves `DateFormat` without
/// symbol data for `zh` and throws `LocaleDataException` at build time. English
/// symbols are always bundled, so use them until loading finishes.
String formatHelpCenterDate(Locale locale, DateTime date) {
  final language = helpCenterDateLanguage(locale);
  final usable = language == 'en' || _initializedLanguages.contains(language);
  return DateFormat.yMMMd(usable ? language : 'en').format(date);
}
