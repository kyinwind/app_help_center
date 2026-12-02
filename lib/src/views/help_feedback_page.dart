import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_help_center_config.dart';
import '../l10n/app_help_center_localizations.dart';
import '../models/app_help_center_locale.dart';
import '../models/help_feedback.dart';
import '../services/feedback_service.dart';
import '../services/help_link_launcher.dart';
import '../services/system_info_provider.dart';

/// Channels selected when the feedback form opens.
///
/// The QQ group is informational: it has no submit path, it only adds group
/// details to the page. Pre-selecting it next to a form channel would leave the
/// page with no input fields at all, so it is only pre-selected when it is the
/// sole available channel.
Set<HelpFeedbackChannel> defaultFeedbackChannels(HelpFeedbackConfig config) {
  final formChannels = config.availableChannels
      .where((channel) => channel != HelpFeedbackChannel.qqGroup)
      .toList(growable: false);
  if (formChannels.isEmpty) {
    return config.availableChannels.toSet();
  }
  return formChannels.toSet();
}

/// Built-in feedback form for configured feedback channels.
class HelpFeedbackPage extends StatefulWidget {
  /// Creates a feedback page for config.feedback.
  const HelpFeedbackPage({
    super.key,
    required this.config,
    this.feedbackService = const FeedbackService(),
    this.systemInfoProvider = const SystemInfoProvider(),
    this.localeController,
    this.imagePicker,
  });

  /// Help center configuration containing feedback settings.
  final AppHelpCenterConfig config;

  /// Service used to submit feedback.
  final FeedbackService feedbackService;

  /// Provider used to collect system information for feedback.
  final SystemInfoProvider systemInfoProvider;

  /// Optional language controller shared with other help center entries.
  final AppHelpCenterLocaleController? localeController;

  /// Optional ImagePicker injection (for testing).
  /// If null, uses the default ImagePicker.
  final ImagePicker? imagePicker;

  @override
  State<HelpFeedbackPage> createState() => _HelpFeedbackPageState();
}

class _HelpFeedbackPageState extends State<HelpFeedbackPage> {
  final _formKey = GlobalKey<FormState>();
  final _contentController = TextEditingController();
  final _contactController = TextEditingController();
  var _selectedChannels = <HelpFeedbackChannel>{};
  var _includeSystemInfo = true;
  var _isSubmitting = false;
  final _attachments = <Uint8List>[];
  final _attachmentFilenames = <String>[];
  final _imagePicker = ImagePicker();

  HelpFeedbackConfig get _feedback => widget.config.feedback!;

  @override
  void initState() {
    super.initState();
    _includeSystemInfo = _feedback.includeSystemInfo;
    _selectedChannels = defaultFeedbackChannels(_feedback);
    widget.localeController?.addListener(_handleLocaleChange);
    widget.localeController?.load();
  }

  @override
  void didUpdateWidget(HelpFeedbackPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.localeController != widget.localeController) {
      oldWidget.localeController?.removeListener(_handleLocaleChange);
      widget.localeController?.addListener(_handleLocaleChange);
      widget.localeController?.load();
    }
  }

  void _handleLocaleChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.localeController?.removeListener(_handleLocaleChange);
    _contentController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppHelpCenterLocalizations(
      locale: resolveAppHelpCenterLocale(
        context,
        localeController: widget.localeController,
        fallbackLocale: widget.config.locale,
      ),
      overrides: widget.config.copyOverrides,
    );
    final showQqGroup = _selectedChannels.contains(HelpFeedbackChannel.qqGroup);
    final showForm = _selectedChannels
        .any((channel) => channel != HelpFeedbackChannel.qqGroup);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('feedbackTitle'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Feedback header (mirrors SwiftHelpCenter's FeedbackView.header)
                    _FeedbackHeader(config: widget.config, l10n: l10n),
                    // Feedback action buttons: Rate + Tech Support
                    // (mirrors SwiftHelpCenter's FeedbackView.feedbackActions)
                    _FeedbackActions(config: widget.config, l10n: l10n),
                    const SizedBox(height: 18),
                    if (_feedback.allowChannelSelection &&
                        _feedback.availableChannels.length > 1) ...[
                      Text(
                        l10n.text('feedbackChannels'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final channel in _feedback.availableChannels)
                            FilterChip(
                              label: Text(_channelLabel(l10n, channel)),
                              selected: _selectedChannels.contains(channel),
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedChannels.add(channel);
                                    return;
                                  }
                                  if (channel == HelpFeedbackChannel.qqGroup) {
                                    final hasOtherChannel = _selectedChannels
                                        .any((item) => item != channel);
                                    if (hasOtherChannel) {
                                      _selectedChannels.remove(channel);
                                    }
                                    return;
                                  }
                                  // Keep at least one form channel selected so
                                  // deselecting the last one cannot hide the
                                  // whole form.
                                  final hasOtherFormChannel =
                                      _selectedChannels.any(
                                    (item) =>
                                        item != channel &&
                                        item != HelpFeedbackChannel.qqGroup,
                                  );
                                  if (hasOtherFormChannel) {
                                    _selectedChannels.remove(channel);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (showForm) ...[
                      TextFormField(
                        controller: _contentController,
                        minLines: 6,
                        maxLines: 12,
                        textInputAction: TextInputAction.newline,
                        maxLength: 1700,
                        buildCounter: (context,
                            {required currentLength,
                            required isFocused,
                            maxLength}) {
                          return Text(
                            l10n.format('feedbackCharCount', currentLength),
                            style: Theme.of(context).textTheme.bodySmall,
                          );
                        },
                        decoration: InputDecoration(
                          labelText: l10n.text('feedbackContent'),
                          hintText: l10n.text('feedbackContentHint'),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return l10n.text('feedbackRequired');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _contactController,
                        decoration: InputDecoration(
                          labelText: l10n.text('feedbackContact'),
                          hintText: l10n.text('feedbackContactHint'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Persistent hint so users know a missing contact means no
                      // reply. Mirrors SwiftHelpCenter's FeedbackView.contactHint.
                      Text(
                        l10n.text('feedbackContactNote'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 12),
                      // Screenshot picker (only when Discord is selected and allowed)
                      if (_feedback.allowScreenshots &&
                          _selectedChannels
                              .contains(HelpFeedbackChannel.discordWebhook))
                        _ScreenshotPicker(
                          attachments: _attachments,
                          attachmentFilenames: _attachmentFilenames,
                          maxCount: _feedback.maxScreenshots,
                          l10n: l10n,
                          onAdd: _addScreenshot,
                          onRemove: _removeScreenshot,
                        ),
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.text('feedbackIncludeSystemInfo')),
                        value: _includeSystemInfo,
                        onChanged: (value) {
                          setState(() {
                            _includeSystemInfo = value;
                          });
                        },
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _isSubmitting ? null : () => _submit(l10n),
                        icon: _isSubmitting
                            ? const SizedBox.square(
                                dimension: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send_outlined),
                        label: Text(l10n.text('feedbackSubmit')),
                      ),
                    ],
                    // The QQ group is informational, so it is shown in
                    // addition to the form instead of replacing it.
                    if (showQqGroup) ...[
                      if (showForm) const SizedBox(height: 18),
                      _QqGroupInfo(
                        config: _feedback.qqGroup!,
                        l10n: l10n,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit(AppHelpCenterLocalizations l10n) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final systemInfo = _includeSystemInfo
          ? widget.systemInfoProvider.collect(
              appName: widget.config.appName,
              // Follow the language actually used by the UI, not the static
              // config fallback.
              locale: l10n.locale,
              appVersion: _feedback.appVersion,
              buildNumber: _feedback.buildNumber,
            )
          : null;

      final payload = HelpFeedbackPayload(
        content: _contentController.text,
        contact: _contactController.text,
        systemInfo: systemInfo,
        channels: _selectedChannels.toList(),
        attachments: _attachments,
        attachmentFilenames: _attachmentFilenames,
      );

      await widget.feedbackService.submit(config: _feedback, payload: payload);

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.text('feedbackSuccess'))),
      );
      Navigator.of(context).maybePop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n.text('feedbackFailure')}: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _channelLabel(
    AppHelpCenterLocalizations l10n,
    HelpFeedbackChannel channel,
  ) {
    return l10n.text('feedback.${channel.name}');
  }

  Future<void> _addScreenshot() async {
    final picker = widget.imagePicker ?? _imagePicker;
    final maxCount = _feedback.maxScreenshots;
    if (_attachments.length >= maxCount) return;

    final xFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );

    if (xFile == null) return;

    final bytes = await xFile.readAsBytes();
    final filename = xFile.name;

    setState(() {
      _attachments.add(bytes);
      _attachmentFilenames.add(filename);
    });
  }

  void _removeScreenshot(int index) {
    setState(() {
      _attachments.removeAt(index);
      _attachmentFilenames.removeAt(index);
    });
  }
}

// ---------------------------------------------------------------------------
// QQ Group (informational channel, mirrors SwiftHelpCenter's FeedbackView)
// ---------------------------------------------------------------------------

class _QqGroupInfo extends StatelessWidget {
  const _QqGroupInfo({
    required this.config,
    required this.l10n,
  });

  final HelpQqGroupConfig config;
  final AppHelpCenterLocalizations l10n;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: config.groupNumber));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.text('feedback.qqGroup.copySuccess'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qrCodeImage = config.qrCodeImage;

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(config.description, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 14),
            Text(
              l10n.text('feedback.qqGroup.number'),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    config.groupNumber,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _copy(context),
                  icon: const Icon(Icons.copy_all_outlined, size: 16),
                  label: Text(l10n.text('feedback.qqGroup.copy')),
                ),
              ],
            ),
            if (qrCodeImage != null) ...[
              const SizedBox(height: 14),
              Semantics(
                label: l10n.text('feedback.qqGroup.qrCode'),
                child: Image(
                  image: qrCodeImage,
                  width: 180,
                  height: 180,
                  fit: BoxFit.contain,
                  // Nearest-neighbour keeps the QR modules crisp when the
                  // source asset is smaller than 180px.
                  filterQuality: FilterQuality.none,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.broken_image, size: 48),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.text('feedback.qqGroup.scanHint'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Feedback Header (mirrors SwiftHelpCenter's FeedbackView.feedbackHeader)
// ---------------------------------------------------------------------------

class _FeedbackHeader extends StatelessWidget {
  const _FeedbackHeader({
    required this.config,
    required this.l10n,
  });

  /// Help center configuration containing feedback settings.
  final AppHelpCenterConfig config;
  final AppHelpCenterLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = config.accentColor ?? theme.colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: accent.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.bubble_chart_outlined,
            color: accent,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.text('feedbackTitle'),
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                l10n.text('feedbackFollowUp'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Feedback Action Buttons (mirrors SwiftHelpCenter's FeedbackView.feedbackActions)
// ---------------------------------------------------------------------------

class _FeedbackActions extends StatelessWidget {
  const _FeedbackActions({
    required this.config,
    required this.l10n,
  });

  /// Help center configuration containing feedback settings.
  final AppHelpCenterConfig config;
  final AppHelpCenterLocalizations l10n;
  final HelpLinkLauncher linkLauncher = const HelpLinkLauncher();

  @override
  Widget build(BuildContext context) {
    final hasRating = config.ratingUrl != null || config.onOpenRating != null;
    final hasSupport =
        config.supportUrl != null || config.onOpenSupport != null;

    if (!hasRating && !hasSupport) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (hasRating)
          FilledButton.tonalIcon(
            onPressed: () => _openRating(),
            icon: const Icon(Icons.star_outline),
            label: Text(l10n.text('feedbackRate')),
          ),
        if (hasSupport)
          OutlinedButton.icon(
            onPressed: () => _openSupport(),
            icon: const Icon(Icons.support_agent),
            label: Text(l10n.text('feedbackTechSupport')),
          ),
      ],
    );
  }

  Future<void> _openRating() async {
    final callback = config.onOpenRating;
    if (callback != null) {
      await callback();
      return;
    }
    final url = config.ratingUrl;
    if (url != null) {
      await linkLauncher.open(url);
    }
  }

  Future<void> _openSupport() async {
    final callback = config.onOpenSupport;
    if (callback != null) {
      await callback();
      return;
    }
    final url = config.supportUrl;
    if (url != null) {
      await linkLauncher.open(url);
    }
  }
}

// ---------------------------------------------------------------------------
// Screenshot Picker (mirrors SwiftHelpCenter's ScreenshotPickerView)
// ---------------------------------------------------------------------------

class _ScreenshotPicker extends StatelessWidget {
  const _ScreenshotPicker({
    required this.attachments,
    required this.attachmentFilenames,
    required this.maxCount,
    required this.l10n,
    required this.onAdd,
    required this.onRemove,
  });

  final List<Uint8List> attachments;
  final List<String> attachmentFilenames;
  final int maxCount;
  final AppHelpCenterLocalizations l10n;
  final VoidCallback onAdd;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.text('screenshotAdd'), style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SizedBox(
          height: 80,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              // Add button
              if (attachments.length < maxCount)
                GestureDetector(
                  onTap: onAdd,
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: Icon(
                      Icons.add,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              for (int i = 0; i < attachments.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: theme.colorScheme.outlineVariant),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.memory(
                          attachments[i],
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Center(child: Icon(Icons.broken_image)),
                        ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: IconButton.filledTonal(
                          onPressed: () => onRemove(i),
                          icon: const Icon(Icons.close, size: 14),
                          style: IconButton.styleFrom(
                            minimumSize: const Size(24, 24),
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (attachments.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.text('screenshotMax'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
