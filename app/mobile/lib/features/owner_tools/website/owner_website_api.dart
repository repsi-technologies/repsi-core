import '../../../core/providers/smooth_cache.dart';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';

/// Gym website builder endpoints (app/api/app/api/v1/websites.py, schemas/website.py).
/// `/websites/my-website*` need the `website.manage` permission and are scoped to the active workspace.
class OwnerWebsiteApi {
  OwnerWebsiteApi(this._api);
  final ApiClient _api;

  /// GET /websites/my-website: created with defaults on first visit.
  Future<GymWebsite> load() async =>
      GymWebsite.fromJson((await _api.get<Map<String, dynamic>>('/websites/my-website')).data!);

  /// PATCH /websites/my-website (WebsiteUpdate): only the fields given change.
  Future<GymWebsite> update(Map<String, dynamic> fields) async =>
      GymWebsite.fromJson((await _api.patch<Map<String, dynamic>>('/websites/my-website', data: fields)).data!);

  /// PATCH /websites/my-website {subdomain}: the server re-validates and also moves the workspace slug.
  Future<GymWebsite> changeAddress(String slug) => update({'subdomain': slug.trim().toLowerCase()});

  /// POST /websites/my-website/publish | /unpublish
  Future<GymWebsite> setPublished(bool publish) async => GymWebsite.fromJson((await _api
          .post<Map<String, dynamic>>('/websites/my-website/${publish ? 'publish' : 'unpublish'}'))
      .data!);

  /// GET /websites/check-slug/{slug}: public, returns {slug, available, reason}.
  Future<({bool available, String reason})> checkSlug(String slug) async {
    final clean = slug.trim().toLowerCase();
    final res = await _api.get<Map<String, dynamic>>('/websites/check-slug/${Uri.encodeComponent(clean)}');
    return (available: res.data?['available'] == true, reason: res.data?['reason']?.toString() ?? '');
  }
}

String? _s(Object? v) {
  final s = v?.toString();
  return s == null || s.isEmpty ? null : s;
}

/// One page section as stored in `sections_config` (JSON written by the web builder).
/// Unknown keys are kept in [raw] so saving from the phone never drops what the web editor set.
class WebsiteSection {
  WebsiteSection(this.raw);
  final Map<String, dynamic> raw;

  String get id => raw['id']?.toString() ?? '';
  String get type => raw['type']?.toString() ?? 'custom';
  String get title => raw['title']?.toString() ?? type;
  bool get enabled => raw['enabled'] != false;
  set enabled(bool v) => raw['enabled'] = v;

  Map<String, dynamic> get content {
    final c = raw['content'];
    if (c is Map<String, dynamic>) return c;
    final m = c is Map ? Map<String, dynamic>.from(c) : <String, dynamic>{};
    raw['content'] = m;
    return m;
  }

  WebsiteSection copy() => WebsiteSection(jsonDecode(jsonEncode(raw)) as Map<String, dynamic>);
}

class GymWebsite {
  GymWebsite({
    required this.workspaceId,
    required this.subdomain,
    this.customDomain,
    required this.templateId,
    required this.isPublished,
    this.publishedAt,
    this.blocked = false,
    this.blockedReason,
    required this.title,
    this.tagline,
    required this.primaryColor,
    this.aboutText,
    this.phone,
    this.email,
    this.address,
    this.openingHours,
    this.sectionsConfig,
    this.seoTitle,
    this.seoDescription,
    required this.viewsCount,
    required this.leadsCount,
    required this.assistantEnabled,
    this.assistantName,
    this.assistantWelcome,
    this.assistantWhatsapp,
  });

  final String workspaceId;
  final String subdomain;
  final String? customDomain;
  final String templateId;
  final bool isPublished;
  final DateTime? publishedAt;

  /// Repsi turned this website off; the owner can't publish until it is restored.
  final bool blocked;
  final String? blockedReason;
  final String title;
  final String? tagline;
  final String primaryColor;
  final String? aboutText;
  final String? phone;
  final String? email;
  final String? address;
  final String? openingHours;
  final String? sectionsConfig;
  final String? seoTitle;
  final String? seoDescription;
  final int viewsCount;
  final int leadsCount;
  final bool assistantEnabled;
  final String? assistantName;
  final String? assistantWelcome;
  final String? assistantWhatsapp;

  /// Public address, as the web builder links it.
  Uri get publicUrl => Uri.parse('https://repsi.app/$subdomain');

  List<WebsiteSection>? get sections {
    final raw = sectionsConfig;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded.whereType<Map>().map((m) => WebsiteSection(Map<String, dynamic>.from(m))).toList();
    } catch (_) {
      return null;
    }
  }

  factory GymWebsite.fromJson(Map<String, dynamic> j) => GymWebsite(
        workspaceId: j['workspace_id']?.toString() ?? '',
        subdomain: j['subdomain']?.toString() ?? '',
        customDomain: _s(j['custom_domain']),
        templateId: _s(j['template_id']) ?? 'modern-fitness',
        isPublished: j['is_published'] == true,
        publishedAt: DateTime.tryParse(j['published_at']?.toString() ?? ''),
        blocked: j['blocked_at'] != null,
        blockedReason: _s(j['blocked_reason']),
        title: j['title']?.toString() ?? '',
        tagline: _s(j['tagline']),
        primaryColor: _s(j['primary_color']) ?? '#E25822',
        aboutText: _s(j['about_text']),
        phone: _s(j['phone']),
        email: _s(j['email']),
        address: _s(j['address']),
        openingHours: _s(j['opening_hours']),
        sectionsConfig: _s(j['sections_config']),
        seoTitle: _s(j['seo_title']),
        seoDescription: _s(j['seo_description']),
        viewsCount: (j['views_count'] as num?)?.toInt() ?? 0,
        leadsCount: (j['leads_count'] as num?)?.toInt() ?? 0,
        assistantEnabled: j['assistant_enabled'] != false,
        assistantName: _s(j['assistant_name']),
        assistantWelcome: _s(j['assistant_welcome']),
        assistantWhatsapp: _s(j['assistant_whatsapp']),
      );
}

final ownerWebsiteApiProvider = Provider<OwnerWebsiteApi>((ref) => OwnerWebsiteApi(ref.watch(apiClientProvider)));

final ownerWebsiteProvider = FutureProvider.autoDispose<GymWebsite>((ref) => (ref..smooth()).watch(ownerWebsiteApiProvider).load());
