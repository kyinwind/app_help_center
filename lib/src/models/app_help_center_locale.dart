import 'package:flutter/widgets.dart';

import '../l10n/date_formatting.dart';
import '../services/app_help_center_storage.dart';

/// Language preference for the built-in help center copy.
enum AppHelpCenterLocalePreference {
  /// Follow the device locale resolved from `Localizations.localeOf(context)`.
  system,

  /// Always use Simplified Chinese copy.
  zhHans,

  /// Always use English copy.
  english,
}

/// Owns the host app's language preference and persists it across launches.
///
/// Pass the same controller to every help center entry so a language change
/// rebuilds all of them.
class AppHelpCenterLocaleController extends ChangeNotifier {
  /// Creates a locale controller with optional storage injection.
  ///
  /// Pass [storageKey] to share the preference with the host app's own settings
  /// key, or to isolate it from other help center instances.
  AppHelpCenterLocaleController({
    AppHelpCenterStorage? storage,
    String? storageKey,
  })  : _storage = storage ?? AppHelpCenterStorage(),
        storageKey = storageKey ?? defaultStorageKey;

  /// Default SharedPreferences key for the language preference.
  static const defaultStorageKey = 'app_help_center.language_preference';

  /// SharedPreferences key this controller reads and writes.
  final String storageKey;

  final AppHelpCenterStorage _storage;

  var _loaded = false;
  var _preference = AppHelpCenterLocalePreference.system;

  /// Currently selected preference.
  AppHelpCenterLocalePreference get preference => _preference;

  /// Loads the persisted preference. Safe to call more than once.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    // Switching languages also switches the date language used by announcement
    // cards, so load intl symbols before listeners rebuild.
    await ensureHelpCenterDateFormatting();
    final stored = await _storage.readLanguagePreference(storageKey);
    _preference = _decode(stored) ?? AppHelpCenterLocalePreference.system;
    notifyListeners();
  }

  /// Persists a new preference and notifies listeners.
  Future<void> setPreference(AppHelpCenterLocalePreference value) async {
    if (_preference == value) return;
    _preference = value;
    // Symbols for the newly selected language must exist before listeners
    // rebuild, otherwise date formatting falls back to English.
    await ensureHelpCenterDateFormatting();
    await _storage.setLanguagePreference(storageKey, _encode(value));
    notifyListeners();
  }

  /// Resolves the preference against the current device locale.
  Locale effectiveLocale(Locale deviceLocale) {
    switch (_preference) {
      case AppHelpCenterLocalePreference.system:
        return deviceLocale;
      case AppHelpCenterLocalePreference.zhHans:
        return const Locale('zh');
      case AppHelpCenterLocalePreference.english:
        return const Locale('en');
    }
  }

  String _encode(AppHelpCenterLocalePreference value) => switch (value) {
        AppHelpCenterLocalePreference.system => 'system',
        AppHelpCenterLocalePreference.zhHans => 'zhHans',
        AppHelpCenterLocalePreference.english => 'english',
      };

  AppHelpCenterLocalePreference? _decode(String? value) => switch (value) {
        'system' => AppHelpCenterLocalePreference.system,
        'zhHans' => AppHelpCenterLocalePreference.zhHans,
        'english' => AppHelpCenterLocalePreference.english,
        _ => null,
      };
}

/// Resolves the locale used by the built-in help center copy.
///
/// Priority: explicit controller preference → config fallback → device locale.
Locale resolveAppHelpCenterLocale(
  BuildContext context, {
  AppHelpCenterLocaleController? localeController,
  Locale? fallbackLocale,
}) {
  final deviceLocale = Localizations.localeOf(context);
  return localeController?.effectiveLocale(deviceLocale) ??
      fallbackLocale ??
      deviceLocale;
}
