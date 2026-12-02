import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_help_center_config.dart';
import '../models/help_announcement.dart';

/// Remote announcement items plus the ids whose `mustRead` flag was
/// explicitly provided by the remote source.
///
/// A remote JSON that omits `mustRead` must not clear a locally configured
/// `mustRead: true` for the same id, so the controller needs to know whether
/// each value was explicit.
typedef AnnouncementFetchResult = ({
  List<HelpAnnouncement> items,
  Map<String, bool> mustReadOverrides,
});

/// Fetches and parses remote help center announcements.
class AnnouncementService {
  /// Creates an announcement service with an optional HTTP client.
  const AnnouncementService({http.Client? client}) : _client = client;

  final http.Client? _client;

  /// Fetches announcements using config.remoteAnnouncementsUrl.
  ///
  /// Kept for compatibility: custom services may override this method and
  /// the controller still receives their items through [fetchWithFlags].
  Future<List<HelpAnnouncement>> fetch(AppHelpCenterConfig config) async {
    final url = config.remoteAnnouncementsUrl;
    if (url == null) {
      return const [];
    }

    final client = _client ?? http.Client();
    try {
      final response = await client.get(url);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(
          'Remote announcement request failed: ${response.statusCode}',
        );
      }

      final decoded = jsonDecode(response.body);
      final parser = config.remoteAnnouncementsParser;
      if (parser != null) {
        // A custom parser has no raw-flag metadata, so its mustRead value is
        // treated as explicit per the documented contract.
        return parser(decoded)
            .map((item) => item.copyWith(mustReadWasExplicit: true))
            .toList(growable: false);
      }

      return parseAnnouncements(decoded);
    } finally {
      if (_client == null) {
        client.close();
      }
    }
  }

  /// Fetches announcements together with their explicit `mustRead` flags.
  ///
  /// The default implementation delegates to [fetch] so existing subclasses
  /// that only override [fetch] keep working.
  Future<AnnouncementFetchResult> fetchWithFlags(
    AppHelpCenterConfig config,
  ) async {
    final items = await fetch(config);
    return (
      items: items,
      mustReadOverrides: {
        for (final item in items)
          if (item.mustReadWasExplicit) item.id: item.mustRead,
      },
    );
  }

  /// Parses SwiftHelpCenter-compatible announcement JSON.
  static List<HelpAnnouncement> parseAnnouncements(Object? decoded) {
    if (decoded is List<dynamic>) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(HelpAnnouncement.fromJson)
          .toList();
    }

    if (decoded is Map<String, dynamic>) {
      final items = decoded['announcements'];
      if (items is List<dynamic>) {
        return items
            .whereType<Map<String, dynamic>>()
            .map(HelpAnnouncement.fromJson)
            .toList();
      }
    }

    return const [];
  }

  /// Parses announcement JSON and extracts explicitly present `mustRead`.
  static AnnouncementFetchResult parseAnnouncementsWithFlags(Object? decoded) {
    final items = parseAnnouncements(decoded);
    final overrides = <String, bool>{};

    void collect(Map<String, dynamic> map) {
      final value = map['mustRead'] ?? map['must_read'];
      if (value is! bool) return;
      final id = map['id'];
      if (id is String) overrides[id] = value;
    }

    if (decoded is List<dynamic>) {
      for (final item in decoded) {
        if (item is Map<String, dynamic>) collect(item);
      }
    } else if (decoded is Map<String, dynamic>) {
      final rawItems = decoded['announcements'];
      if (rawItems is List<dynamic>) {
        for (final item in rawItems) {
          if (item is Map<String, dynamic>) collect(item);
        }
      }
    }

    return (items: items, mustReadOverrides: overrides);
  }
}
