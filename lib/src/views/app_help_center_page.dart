import 'package:flutter/material.dart';

import '../app_help_center_config.dart';
import '../app_help_center_controller.dart';
import '../l10n/app_help_center_localizations.dart';
import '../l10n/date_formatting.dart';
import '../models/app_help_center_locale.dart';
import '../models/help_announcement.dart';
import '../models/help_quick_link.dart';
import '../models/training_video.dart';
import '../models/version_history_item.dart';
import 'help_feedback_page.dart';
import 'review_prompt_dialog.dart';

/// Complete help center screen for announcements, versions, FAQ, and support.
class AppHelpCenterPage extends StatefulWidget {
  /// Creates a help center page from config.
  const AppHelpCenterPage({
    super.key,
    required this.config,
    this.controller,
    this.localeController,
    this.title,
    this.subtitle,
  });

  /// Configuration used to build and load help center content.
  final AppHelpCenterConfig config;

  /// Optional external controller for badges or shared state.
  final AppHelpCenterController? controller;

  /// Optional language controller shared with other help center entries.
  final AppHelpCenterLocaleController? localeController;

  /// Optional header title override.
  final String? title;

  /// Optional header subtitle override.
  final String? subtitle;

  @override
  State<AppHelpCenterPage> createState() => _AppHelpCenterPageState();
}

class _AppHelpCenterPageState extends State<AppHelpCenterPage> {
  late final AppHelpCenterController _controller;
  late final bool _ownsController;
  var _showAllAnnouncements = false;
  var _showAllVersions = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ?? AppHelpCenterController(config: widget.config);
    _controller.addListener(_handleControllerChange);
    widget.localeController?.addListener(_handleControllerChange);
    widget.localeController?.load();
    _controller.load(refreshRemote: widget.config.refreshRemoteOnOpen);

    // Listen for review prompt state changes
    final manager = _controller.reviewPromptManager;
    if (manager != null) {
      manager.addListener(_handleReviewPromptChange);
    }
  }

  @override
  void didUpdateWidget(AppHelpCenterPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.localeController != widget.localeController) {
      oldWidget.localeController?.removeListener(_handleControllerChange);
      widget.localeController?.addListener(_handleControllerChange);
      widget.localeController?.load();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChange);
    widget.localeController?.removeListener(_handleControllerChange);
    final manager = _controller.reviewPromptManager;
    if (manager != null) {
      manager.removeListener(_handleReviewPromptChange);
      if (_ownsController) {
        manager.dispose();
      }
    }
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _handleReviewPromptChange() {
    if (!mounted) return;
    final manager = _controller.reviewPromptManager;
    if (manager == null || !manager.shouldShowPrompt) return;

    final l10n = AppHelpCenterLocalizations(
      locale: resolveAppHelpCenterLocale(
        context,
        localeController: widget.localeController,
        fallbackLocale: widget.config.locale,
      ),
      overrides: widget.config.copyOverrides,
    );
    showReviewPromptDialog(context, manager, l10n);
  }

  void _handleControllerChange() {
    if (mounted) {
      setState(() {});
    }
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

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? l10n.text('title')),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _controller.load(
            refreshRemote: true,
            forceRemoteRefresh: true,
          ),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _HeaderCard(
                      title: widget.title ?? l10n.text('title'),
                      subtitle: widget.subtitle ?? l10n.text('subtitle'),
                      controller: _controller,
                      l10n: l10n,
                    ),
                    if (_controller.isLoading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    const SizedBox(height: 22),
                    _AnnouncementsSection(
                      controller: _controller,
                      l10n: l10n,
                      showAll: _showAllAnnouncements,
                      onToggleShowAll: () {
                        setState(() {
                          _showAllAnnouncements = !_showAllAnnouncements;
                        });
                      },
                    ),
                    _QuickLinksSection(
                      controller: _controller,
                      l10n: l10n,
                      localeController: widget.localeController,
                    ),
                    _TrainingVideosSection(
                      controller: _controller,
                      l10n: l10n,
                    ),
                    _VersionHistorySection(
                      controller: _controller,
                      l10n: l10n,
                      showAll: _showAllVersions,
                      onToggleShowAll: () {
                        setState(() {
                          _showAllVersions = !_showAllVersions;
                        });
                      },
                    ),
                    _FaqSection(controller: _controller, l10n: l10n),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.title,
    required this.subtitle,
    required this.controller,
    required this.l10n,
  });

  final String title;
  final String subtitle;
  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = controller.config.accentColor ?? theme.colorScheme.primary;
    final actions = <Widget>[
      if (controller.config.supportUrl != null ||
          controller.config.onOpenSupport != null)
        _ActionButton(
          icon: Icons.support_agent,
          label: l10n.text('support'),
          onPressed: controller.openSupport,
        ),
      if (controller.hasUnreadContent)
        _ActionButton(
          icon: Icons.check_circle_outline,
          label: l10n.text('markAllRead'),
          onPressed: controller.markAllAsRead,
        ),
    ];

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 640;
            final titleBlock = Row(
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
                    Icons.help_outline,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(subtitle, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            );

            final actionBlock =
                Wrap(spacing: 10, runSpacing: 10, children: actions);

            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  titleBlock,
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    actionBlock,
                  ],
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: titleBlock),
                if (actions.isNotEmpty) ...[
                  const SizedBox(width: 18),
                  Flexible(child: actionBlock),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AnnouncementsSection extends StatelessWidget {
  const _AnnouncementsSection({
    required this.controller,
    required this.l10n,
    required this.showAll,
    required this.onToggleShowAll,
  });

  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  @override
  Widget build(BuildContext context) {
    final announcements = controller.announcements;
    if (announcements.isEmpty) {
      return const SizedBox.shrink();
    }

    final visible = showAll || announcements.length == 1
        ? announcements
        : [_featuredAnnouncement(announcements)];

    return _Section(
      title: l10n.text('announcements'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in visible) ...[
            _AnnouncementCard(
              item: item,
              isUnread: controller.isAnnouncementUnread(item),
              controller: controller,
              l10n: l10n,
              summaryText: !showAll && announcements.length > 1
                  ? _announcementSummaryText(announcements)
                  : null,
            ),
            const SizedBox(height: 10),
          ],
          if (announcements.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onToggleShowAll,
                icon: Icon(showAll ? Icons.expand_less : Icons.expand_more),
                label: Text(
                  showAll
                      ? l10n.text('collapseAnnouncements')
                      : l10n.text('viewAllAnnouncements'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  HelpAnnouncement _featuredAnnouncement(List<HelpAnnouncement> items) {
    final unread = items.where(controller.isAnnouncementUnread).toList();
    if (unread.isNotEmpty) {
      return unread.first;
    }
    return items.first;
  }

  String _announcementSummaryText(List<HelpAnnouncement> items) {
    final unreadCount = items.where(controller.isAnnouncementUnread).length;
    if (unreadCount > 0) {
      return l10n.format('unreadAnnouncementCount', unreadCount);
    }
    return l10n.format('announcementCount', items.length);
  }
}

class _AnnouncementCard extends StatefulWidget {
  const _AnnouncementCard({
    required this.item,
    required this.isUnread,
    required this.controller,
    required this.l10n,
    this.summaryText,
  });

  final HelpAnnouncement item;
  final bool isUnread;
  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;
  final String? summaryText;

  @override
  State<_AnnouncementCard> createState() => _AnnouncementCardState();
}

class _AnnouncementCardState extends State<_AnnouncementCard> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent =
        widget.controller.config.accentColor ?? theme.colorScheme.primary;
    final levelColor = _levelColor(theme, widget.item.level, accent);
    final unreadColor =
        widget.controller.config.unreadColor ?? theme.colorScheme.error;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color:
              widget.isUnread ? unreadColor : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() {
                  _expanded = !_expanded;
                });
                widget.controller.markAnnouncementRead(widget.item);
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_levelIcon(widget.item.level), color: levelColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (widget.item.isPinned)
                              _Badge(
                                label: widget.l10n.text('pinned'),
                                color: levelColor,
                              ),
                            _Badge(
                              label: widget.l10n.text(
                                  'announcement.${widget.item.level.name}'),
                              color: levelColor,
                            ),
                            if (widget.isUnread)
                              _Badge(
                                label: widget.l10n.text('new'),
                                color: unreadColor,
                              ),
                            if (widget.summaryText != null)
                              _Badge(
                                label: widget.summaryText!,
                                color: theme.colorScheme.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(widget.item.title,
                                style: theme.textTheme.titleSmall),
                            Text(
                              formatHelpCenterDate(
                                widget.l10n.locale,
                                widget.item.publishedAt,
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.item.message,
                          maxLines: _expanded ? null : 2,
                          overflow: _expanded ? null : TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
            if (_expanded && widget.item.linkUrl != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _ActionButton(
                  icon: Icons.open_in_new,
                  label:
                      widget.item.linkTitle ?? widget.l10n.text('viewDetails'),
                  onPressed: () async {
                    await widget.controller.markAnnouncementRead(widget.item);
                    await widget.controller.openUrl(widget.item.linkUrl!);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrainingVideosSection extends StatefulWidget {
  const _TrainingVideosSection({
    required this.controller,
    required this.l10n,
  });

  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;

  @override
  State<_TrainingVideosSection> createState() => _TrainingVideosSectionState();
}

class _TrainingVideosSectionState extends State<_TrainingVideosSection> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.controller.trainingVideos;
    if (items.isEmpty) return const SizedBox.shrink();

    return _Section(
      title: widget.l10n.text('trainingVideos'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final collapsedCount = _collapsedItemCount(
            context,
            items,
            constraints.maxWidth,
          );
          final hasOverflow = collapsedCount < items.length;
          final visible = _expanded
              ? items
              : items.take(collapsedCount).toList(growable: false);
          final theme = Theme.of(context);
          final accent =
              widget.controller.config.accentColor ?? theme.colorScheme.primary;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!_expanded) ...[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.ondemand_video_outlined,
                            color: accent,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final item in visible)
                              _TrainingVideoChip(
                                item: item,
                                controller: widget.controller,
                                hint: widget.l10n.text('openTrainingVideoHint'),
                              ),
                            if (!_expanded && hasOverflow)
                              TextButton.icon(
                                onPressed: () =>
                                    setState(() => _expanded = true),
                                icon: const Icon(Icons.expand_more, size: 18),
                                label: Text(widget.l10n.format(
                                  'viewAllTrainingVideos',
                                  items.length,
                                )),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_expanded && hasOverflow)
                TextButton.icon(
                  onPressed: () => setState(() => _expanded = false),
                  icon: const Icon(Icons.expand_less),
                  label: Text(widget.l10n.text('collapseTrainingVideos')),
                ),
            ],
          );
        },
      ),
    );
  }

  int _collapsedItemCount(
    BuildContext context,
    List<TrainingVideo> items,
    double width,
  ) {
    // Reserve room for the leading icon and the localized expand action.
    final available = (width - 190).clamp(80.0, width);
    final style = Theme.of(context).textTheme.labelLarge;
    var used = 0.0;
    var count = 0;
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(text: item.title, style: style),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout(maxWidth: available);
      final itemWidth = (painter.width + 32).clamp(72.0, available);
      final next = itemWidth + (count == 0 ? 0 : 8);
      if (count > 0 && used + next > available) break;
      used += next;
      count++;
    }
    return count.clamp(1, items.length);
  }
}

class _TrainingVideoChip extends StatelessWidget {
  const _TrainingVideoChip({
    required this.item,
    required this.controller,
    required this.hint,
  });

  final TrainingVideo item;
  final AppHelpCenterController controller;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.title,
      hint: hint,
      child: ActionChip(
        avatar: const Icon(Icons.play_arrow_rounded, size: 18),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        onPressed: () => controller.openUrl(item.url),
      ),
    );
  }
}

class _QuickLinksSection extends StatelessWidget {
  const _QuickLinksSection({
    required this.controller,
    required this.l10n,
    this.localeController,
  });

  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;
  final AppHelpCenterLocaleController? localeController;

  @override
  Widget build(BuildContext context) {
    final links = controller.quickLinks;
    if (links.isEmpty) {
      return const SizedBox.shrink();
    }

    return _Section(
      title: l10n.text('quickLinks'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 720 ? 3 : 1;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 86,
            ),
            itemCount: links.length,
            itemBuilder: (context, index) {
              final link = links[index];
              return _QuickLinkCard(
                link: link,
                title: _quickLinkTitle(link),
                controller: controller,
                onOpenFeedback: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HelpFeedbackPage(
                        config: controller.config,
                        feedbackService: controller.feedbackService,
                        localeController: localeController,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  String _quickLinkTitle(HelpQuickLink link) {
    if (link.title.isNotEmpty) {
      return link.title;
    }
    switch (link.actionType) {
      case HelpQuickLinkActionType.feedback:
        return l10n.text('feedback');
      case HelpQuickLinkActionType.rating:
        return l10n.text('rating');
      case HelpQuickLinkActionType.support:
        return l10n.text('support');
      case HelpQuickLinkActionType.url:
        return link.title;
    }
  }
}

class _QuickLinkCard extends StatelessWidget {
  const _QuickLinkCard({
    required this.link,
    required this.title,
    required this.controller,
    required this.onOpenFeedback,
  });

  final HelpQuickLink link;
  final String title;
  final AppHelpCenterController controller;
  final VoidCallback onOpenFeedback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          if (link.actionType == HelpQuickLinkActionType.feedback &&
              controller.hasFeedback) {
            controller.checkReviewPrompt('feedback');
            onOpenFeedback();
            return;
          }
          controller.openQuickLink(link);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(link.icon, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (link.subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        link.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionHistorySection extends StatelessWidget {
  const _VersionHistorySection({
    required this.controller,
    required this.l10n,
    required this.showAll,
    required this.onToggleShowAll,
  });

  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  @override
  Widget build(BuildContext context) {
    final items = controller.versionHistory;
    return _Section(
      title: l10n.text('versionHistory'),
      child: items.isEmpty
          ? _EmptyState(
              icon: Icons.history,
              title: l10n.text('noVersionHistory'),
              message: l10n.text('noVersionHistoryMessage'),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in _visibleItems(items)) ...[
                  _VersionHistoryCard(
                    item: item,
                    isUnread: controller.isVersionUnread(item),
                    controller: controller,
                    l10n: l10n,
                  ),
                  const SizedBox(height: 10),
                ],
                if (items.length > 1)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: onToggleShowAll,
                      icon:
                          Icon(showAll ? Icons.expand_less : Icons.expand_more),
                      label: Text(
                        showAll
                            ? l10n.text('collapseVersions')
                            : l10n.text('viewAllVersions'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  List<VersionHistoryItem> _visibleItems(List<VersionHistoryItem> items) {
    if (showAll ||
        items.length == 1 ||
        !controller.config.showOnlyLatestVersionByDefault) {
      return items;
    }
    final unread = items.where(controller.isVersionUnread).toList();
    if (unread.isNotEmpty) {
      return [unread.first];
    }
    return [items.first];
  }
}

class _VersionHistoryCard extends StatelessWidget {
  const _VersionHistoryCard({
    required this.item,
    required this.isUnread,
    required this.controller,
    required this.l10n,
  });

  final VersionHistoryItem item;
  final bool isUnread;
  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unreadColor =
        controller.config.unreadColor ?? theme.colorScheme.error;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isUnread ? unreadColor : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (isUnread) _UnreadDot(color: unreadColor),
                Text(item.versionName, style: theme.textTheme.titleMedium),
                if (isUnread)
                  _Badge(label: l10n.text('new'), color: unreadColor),
                Text(
                  formatHelpCenterDate(l10n.locale, item.publishedAt),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(item.changes),
            if (item.videoTitle != null) ...[
              const SizedBox(height: 12),
              Text(item.videoTitle!, style: theme.textTheme.labelLarge),
            ],
            if (item.videoLinks.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final link in item.videoLinks)
                    _ActionButton(
                      icon: Icons.ondemand_video_outlined,
                      label: link.title,
                      onPressed: () async {
                        await controller.markVersionRead(item);
                        await controller.openUrl(link.url);
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FaqSection extends StatelessWidget {
  const _FaqSection({
    required this.controller,
    required this.l10n,
  });

  final AppHelpCenterController controller;
  final AppHelpCenterLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final faqItems = controller.faqItems;
    if (faqItems.isEmpty) {
      return const SizedBox.shrink();
    }

    return _Section(
      title: l10n.text('faq'),
      child: Card(
        elevation: 0,
        child: Column(
          children: [
            for (final entry in faqItems.asMap().entries) ...[
              ExpansionTile(
                title: Text(entry.value.question),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(entry.value.answer),
                  ),
                ],
              ),
              if (entry.key < faqItems.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: () {
        onPressed();
      },
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
  });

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

class _UnreadDot extends StatelessWidget {
  const _UnreadDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 32, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

IconData _levelIcon(HelpAnnouncementLevel level) {
  switch (level) {
    case HelpAnnouncementLevel.info:
      return Icons.campaign_outlined;
    case HelpAnnouncementLevel.success:
      return Icons.check_circle_outline;
    case HelpAnnouncementLevel.warning:
      return Icons.warning_amber_outlined;
    case HelpAnnouncementLevel.critical:
      return Icons.error_outline;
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
