import 'package:flutter/material.dart';

import '../app_help_center_controller.dart';
import '../l10n/app_help_center_localizations.dart';
import '../l10n/date_formatting.dart';
import '../models/app_help_center_locale.dart';
import '../models/help_announcement.dart';

/// Blocking dialog that shows one or more mandatory announcements.
///
/// There is no cancel or dismiss affordance: the only way forward is the
/// confirmation button, matching SwiftHelpCenter's `SHCMustReadAnnouncementView`.
class MustReadAnnouncementDialog extends StatelessWidget {
  /// Creates the dialog content.
  const MustReadAnnouncementDialog({
    super.key,
    required this.items,
    required this.accentColor,
    required this.confirm,
    required this.openUrl,
    required this.l10n,
  });

  /// Announcements to read before continuing.
  final List<HelpAnnouncement> items;

  /// Accent color used for the header tile, badges, and confirm button.
  final Color accentColor;

  /// Called when the user taps the confirmation button.
  final Future<void> Function() confirm;

  /// Opens an announcement detail link without closing the dialog.
  final Future<void> Function(Uri url) openUrl;

  /// Built-in copy provider.
  final AppHelpCenterLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              items: items,
              accentColor: accentColor,
              l10n: l10n,
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in items) ...[
                      _AnnouncementCard(
                        item: item,
                        accentColor: accentColor,
                        l10n: l10n,
                        openUrl: openUrl,
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            _Footer(
              accentColor: accentColor,
              confirm: confirm,
              l10n: l10n,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.items,
    required this.accentColor,
    required this.l10n,
  });

  final List<HelpAnnouncement> items;
  final Color accentColor;
  final AppHelpCenterLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.campaign_outlined, color: accentColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.text('mustRead.title'),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(l10n.text('mustRead.subtitle'),
                    style: theme.textTheme.bodyMedium),
                if (items.length > 1) ...[
                  const SizedBox(height: 8),
                  _MustReadBadge(
                    label: l10n.format('mustRead.count', items.length),
                    color: accentColor,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.item,
    required this.accentColor,
    required this.l10n,
    required this.openUrl,
  });

  final HelpAnnouncement item;
  final Color accentColor;
  final AppHelpCenterLocalizations l10n;
  final Future<void> Function(Uri url) openUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final levelColor = _levelColor(theme, item.level, accentColor);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _MustReadBadge(
                  label: l10n.text('announcement.${item.level.name}'),
                  color: levelColor,
                ),
                if (item.isPinned)
                  _MustReadBadge(
                    label: l10n.text('pinned'),
                    color: levelColor,
                  ),
                Text(
                  formatHelpCenterDate(l10n.locale, item.publishedAt),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(item.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(item.message, style: theme.textTheme.bodyMedium),
            if (item.linkUrl != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => openUrl(item.linkUrl!),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(
                    item.linkTitle ?? l10n.text('viewDetails'),
                    style: TextStyle(color: levelColor),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatefulWidget {
  const _Footer({
    required this.accentColor,
    required this.confirm,
    required this.l10n,
  });

  final Color accentColor;
  final Future<void> Function() confirm;
  final AppHelpCenterLocalizations l10n;

  @override
  State<_Footer> createState() => _FooterState();
}

class _FooterState extends State<_Footer> {
  var _isConfirming = false;

  Future<void> _confirm() async {
    if (_isConfirming) return;
    setState(() => _isConfirming = true);
    try {
      await widget.confirm();
    } catch (_) {
      if (mounted) setState(() => _isConfirming = false);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            widget.l10n.text('mustRead.footerHint'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: widget.accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: _isConfirming ? null : _confirm,
              child: _isConfirming
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.l10n.text('mustRead.confirm')),
            ),
          ),
        ],
      ),
    );
  }
}

class _MustReadBadge extends StatelessWidget {
  const _MustReadBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

Color _levelColor(
  ThemeData theme,
  HelpAnnouncementLevel level,
  Color accentColor,
) {
  switch (level) {
    case HelpAnnouncementLevel.info:
      return accentColor;
    case HelpAnnouncementLevel.success:
      return Colors.green;
    case HelpAnnouncementLevel.warning:
      return Colors.orange;
    case HelpAnnouncementLevel.critical:
      return theme.colorScheme.error;
  }
}

/// Wrapper that shows the mandatory confirmation dialog on app startup.
///
/// Mount it inside `MaterialApp.home` (or the first screen) so `showDialog`
/// can find a Navigator:
///
/// ```dart
/// MaterialApp(
///   home: MustReadAnnouncementPrompt(
///     controller: controller,
///     child: MyHomePage(),
///   ),
/// )
/// ```
class MustReadAnnouncementPrompt extends StatefulWidget {
  /// Creates a prompt wrapper for the given controller.
  const MustReadAnnouncementPrompt({
    super.key,
    required this.controller,
    this.localeController,
    this.locale,
    this.copyOverrides = const {},
    this.openUrl,
    required this.child,
  });

  /// Controller shared with the help center page and entry button.
  final AppHelpCenterController controller;

  /// Optional language controller shared with other help center entries.
  final AppHelpCenterLocaleController? localeController;

  /// Optional locale override for the built-in prompt copy.
  final Locale? locale;

  /// Optional per-key copy overrides.
  final Map<String, String> copyOverrides;

  /// Optional override for opening announcement detail links.
  final Future<void> Function(Uri url)? openUrl;

  /// The screen wrapped by this prompt.
  final Widget child;

  @override
  State<MustReadAnnouncementPrompt> createState() =>
      _MustReadAnnouncementPromptState();
}

class _MustReadAnnouncementPromptState
    extends State<MustReadAnnouncementPrompt> {
  var _prepared = false;
  var _isShowing = false;

  @override
  void initState() {
    super.initState();
    widget.localeController?.load();
    _start();
  }

  Future<void> _start() async {
    if (_prepared) return;
    _prepared = true;
    // The prompt only needs announcements; refreshing FAQ, version history, and
    // training videos here would duplicate the page's own fetches.
    await widget.controller.load(
      remoteSources: const {HelpCenterRemoteSource.announcements},
    );
    final items = await widget.controller.prepareMustReadPromptIfNeeded();
    if (!mounted || items == null) return;
    _show(items);
  }

  Future<void> _show(List<HelpAnnouncement> items) async {
    if (_isShowing || !mounted || items.isEmpty) return;
    _isShowing = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        final localeController = widget.localeController;
        if (localeController == null) {
          return _dialogContent(context, items);
        }
        return AnimatedBuilder(
          animation: localeController,
          builder: (context, _) => _dialogContent(context, items),
        );
      },
    );
    _isShowing = false;
  }

  Widget _dialogContent(BuildContext context, List<HelpAnnouncement> items) {
    final navigator = Navigator.of(context);
    return PopScope(
      canPop: false,
      child: MustReadAnnouncementDialog(
        items: items,
        accentColor: widget.controller.config.accentColor ??
            Theme.of(context).colorScheme.primary,
        l10n: AppHelpCenterLocalizations(
          locale: resolveAppHelpCenterLocale(
            context,
            localeController: widget.localeController,
            fallbackLocale: widget.locale,
          ),
          overrides: widget.copyOverrides,
        ),
        openUrl: widget.openUrl ?? widget.controller.openUrl,
        confirm: () async {
          await widget.controller.acknowledgeMustReadAnnouncements(items);
          if (mounted && navigator.canPop()) {
            navigator.pop();
          }
          _isShowing = false;
          _presentRemainingIfNeeded();
        },
      ),
    );
  }

  Future<void> _presentRemainingIfNeeded() async {
    if (!widget.controller.hasPendingMustReadAnnouncements) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || _isShowing) return;
    final remaining = widget.controller.pendingMustReadAnnouncements;
    if (remaining.isEmpty) return;
    await _show(remaining);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
