import 'package:flutter/material.dart';

import '../l10n/app_help_center_localizations.dart';
import '../models/app_help_center_locale.dart';

/// Optional three-state language picker for host settings screens.
///
/// The plugin provides the widget but does not insert it into the help center
/// page automatically.
class AppHelpCenterLanguageSelector extends StatelessWidget {
  /// Creates a language selector bound to [controller].
  const AppHelpCenterLanguageSelector({
    super.key,
    required this.controller,
    this.locale,
    this.copyOverrides = const {},
  });

  /// Controller whose preference is read and updated.
  final AppHelpCenterLocaleController controller;

  /// Optional locale override for the selector labels.
  final Locale? locale;

  /// Optional per-key copy overrides.
  final Map<String, String> copyOverrides;

  @override
  Widget build(BuildContext context) {
    final l10n = AppHelpCenterLocalizations.of(
      context,
      locale: locale,
      overrides: copyOverrides,
    );

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return SegmentedButton<AppHelpCenterLocalePreference>(
          segments: [
            ButtonSegment(
              value: AppHelpCenterLocalePreference.system,
              label: Text(l10n.text('language.system')),
              icon: const Icon(Icons.settings_suggest_outlined),
            ),
            ButtonSegment(
              value: AppHelpCenterLocalePreference.zhHans,
              label: Text(l10n.text('language.zhHans')),
            ),
            ButtonSegment(
              value: AppHelpCenterLocalePreference.english,
              label: Text(l10n.text('language.english')),
            ),
          ],
          selected: {controller.preference},
          onSelectionChanged: (selection) {
            if (selection.isNotEmpty) {
              controller.setPreference(selection.first);
            }
          },
        );
      },
    );
  }
}
