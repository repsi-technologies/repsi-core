import '../../../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_time.dart';
import '../../../../core/providers/api_provider.dart';

/// Member broadcasts, message templates and delivery logs
/// (app/api/app/api/v1/communications.py; needs the `communications.manage` permission and, for
/// preview/send/dispatch, the `member_broadcasts` plan feature). Delivery status always comes from
/// the server: a channel whose provider isn't configured shows as skipped, never as sent.
class BroadcastsApi {
  final ApiClient _api;
  BroadcastsApi(this._api);

  /// GET /broadcasts?page=&page_size=
  Future<BroadcastPage> list({int page = 1, int pageSize = 20}) async {
    final res = await _api.get<Map<String, dynamic>>('/broadcasts', queryParameters: {'page': page, 'page_size': pageSize});
    final d = res.data ?? const {};
    return BroadcastPage(
      items: ((d['items'] as List?) ?? const []).map((e) => Broadcast.fromJson(_map(e))).toList(),
      total: (d['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// GET /broadcasts/{id}
  Future<Broadcast> get(String id) async =>
      Broadcast.fromJson((await _api.get<Map<String, dynamic>>('/broadcasts/$id')).data!);

  /// POST /broadcasts/preview (Audience: segment, days)
  Future<AudiencePreview> preview(Map<String, dynamic> audience) async =>
      AudiencePreview.fromJson((await _api.post<Map<String, dynamic>>('/broadcasts/preview', data: audience)).data!);

  /// POST /broadcasts (BroadcastCreate: title, message, channels, audience, template_id)
  Future<Broadcast> send({
    required String title,
    required String message,
    required List<String> channels,
    required Map<String, dynamic> audience,
    String? templateId,
  }) async =>
      Broadcast.fromJson((await _api.post<Map<String, dynamic>>('/broadcasts', data: {
        'title': title,
        'message': message,
        'channels': channels,
        'audience': audience,
        'template_id': templateId,
      }))
          .data!);

  /// POST /broadcasts/{id}/dispatch: sends deliveries that are still queued.
  Future<Broadcast> retry(String id) async =>
      Broadcast.fromJson((await _api.post<Map<String, dynamic>>('/broadcasts/$id/dispatch')).data!);

  /// GET /broadcasts/{id}/deliveries?status=&page=&page_size=
  Future<DeliveryPage> deliveries(String id, {String? status, int page = 1}) async {
    final res = await _api.get<Map<String, dynamic>>('/broadcasts/$id/deliveries', queryParameters: {
      'page': page,
      'page_size': 50,
      if (status != null) 'status': status,
    });
    final d = res.data ?? const {};
    return DeliveryPage(
      items: ((d['items'] as List?) ?? const []).map((e) => Delivery.fromJson(_map(e))).toList(),
      total: (d['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// GET /message-templates?include_inactive=
  Future<List<MessageTemplate>> templates({bool includeInactive = false}) async {
    final res = await _api.get<List<dynamic>>('/message-templates', queryParameters: {'include_inactive': includeInactive});
    return (res.data ?? const []).map((e) => MessageTemplate.fromJson(_map(e))).toList();
  }

  /// POST /message-templates (TemplateCreate)
  Future<MessageTemplate> createTemplate(Map<String, dynamic> body) async =>
      MessageTemplate.fromJson((await _api.post<Map<String, dynamic>>('/message-templates', data: body)).data!);

  /// PATCH /message-templates/{id} (TemplateUpdate; channel and category can't change)
  Future<MessageTemplate> updateTemplate(String id, Map<String, dynamic> body) async =>
      MessageTemplate.fromJson((await _api.patch<Map<String, dynamic>>('/message-templates/$id', data: body)).data!);
}

Map<String, dynamic> _map(Object? e) => Map<String, dynamic>.from(e as Map);

Map<String, int> _counts(Object? v) => {
      for (final e in ((v as Map?) ?? const {}).entries) e.key.toString(): (e.value as num?)?.toInt() ?? 0,
    };

/// Audience segments (app/api/app/services/communication.py SEGMENTS). "selected_members" needs a
/// member picker and is left to the web dashboard.
const broadcastSegments = <(String, String)>[
  ('all_members', 'All active members'),
  ('active_membership', 'Members with an active membership'),
  ('expiring_soon', 'Memberships ending soon'),
  ('expired', 'Expired memberships'),
  ('new_members', 'Recently joined members'),
  ('trainers', 'Trainers'),
  ('staff', 'Staff (admins, managers, front desk)'),
];
const daySegments = {'expiring_soon', 'new_members'};

String segmentLabel(String key) => key == 'selected_members'
    ? 'Selected members'
    : broadcastSegments.firstWhere((s) => s.$1 == key, orElse: () => (key, key.replaceAll('_', ' '))).$2;

const broadcastChannels = <(String, String)>[
  ('in_app', 'In-app'),
  ('email', 'Email'),
  ('whatsapp', 'WhatsApp'),
];

String channelLabel(String c) => broadcastChannels.firstWhere((x) => x.$1 == c, orElse: () => (c, c)).$2;

/// Delivery statuses written by the server (web: DELIVERY_STATUS_LABELS).
const deliveryStatusLabels = {
  'queued': 'Queued',
  'sent': 'Sent',
  'failed': 'Failed',
  'skipped_not_configured': 'Provider not configured',
  'skipped_opt_out': 'Opted out',
  'skipped_no_contact': 'No contact details',
  'skipped_no_consent': 'No WhatsApp consent',
};

String deliveryStatusLabel(String s) => deliveryStatusLabels[s] ?? s.replaceAll('_', ' ');

const templateCategories = ['announcement', 'reminder', 'receipt', 'welcome'];
const templateLanguages = <(String, String)>[
  ('en', 'English'),
  ('hi', 'Hindi'),
  ('ta', 'Tamil'),
  ('ml', 'Malayalam'),
  ('kn', 'Kannada'),
  ('te', 'Telugu'),
];

class Broadcast {
  final String id;
  final String title;
  final String message;
  final List<String> channels;
  final String segment;
  final int? days;
  final String status;
  final int recipientCount;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final Map<String, int> summary;
  final Map<String, Map<String, int>> byChannel;

  const Broadcast({
    required this.id,
    required this.title,
    required this.message,
    required this.channels,
    required this.segment,
    this.days,
    required this.status,
    required this.recipientCount,
    this.createdAt,
    this.completedAt,
    required this.summary,
    required this.byChannel,
  });

  int get queued => summary['queued'] ?? 0;
  int get sent => summary['sent'] ?? 0;
  int get failed => summary['failed'] ?? 0;
  int get skipped => summary.entries.where((e) => e.key.startsWith('skipped')).fold(0, (a, e) => a + e.value);

  factory Broadcast.fromJson(Map<String, dynamic> j) {
    final audience = (j['audience'] as Map?) ?? const {};
    return Broadcast(
      id: j['id'].toString(),
      title: j['title']?.toString() ?? '',
      message: j['message']?.toString() ?? '',
      channels: ((j['channels'] as List?) ?? const []).map((e) => e.toString()).toList(),
      segment: audience['segment']?.toString() ?? '',
      days: (audience['days'] as num?)?.toInt(),
      status: j['status']?.toString() ?? '',
      recipientCount: (j['recipient_count'] as num?)?.toInt() ?? 0,
      createdAt: parseApiDateTime(j['created_at']),
      completedAt: parseApiDateTime(j['completed_at']),
      summary: _counts(j['summary']),
      byChannel: {
        for (final e in ((j['by_channel'] as Map?) ?? const {}).entries) e.key.toString(): _counts(e.value),
      },
    );
  }
}

class BroadcastPage {
  final List<Broadcast> items;
  final int total;
  const BroadcastPage({required this.items, required this.total});
}

class AudiencePreview {
  final int recipientCount;
  final List<String> sample;
  final int withAppAccount;
  final int withEmail;
  final int withPhone;
  const AudiencePreview({
    required this.recipientCount,
    required this.sample,
    required this.withAppAccount,
    required this.withEmail,
    required this.withPhone,
  });

  factory AudiencePreview.fromJson(Map<String, dynamic> j) => AudiencePreview(
        recipientCount: (j['recipient_count'] as num?)?.toInt() ?? 0,
        sample: ((j['sample'] as List?) ?? const []).map((e) => e.toString()).toList(),
        withAppAccount: (j['with_app_account'] as num?)?.toInt() ?? 0,
        withEmail: (j['with_email'] as num?)?.toInt() ?? 0,
        withPhone: (j['with_phone'] as num?)?.toInt() ?? 0,
      );
}

class Delivery {
  final String id;
  final String channel;
  final String? recipientName;
  final String? destination;
  final String status;
  final String? provider;
  final String? error;
  final int attempts;
  final DateTime? createdAt;
  final DateTime? sentAt;

  const Delivery({
    required this.id,
    required this.channel,
    this.recipientName,
    this.destination,
    required this.status,
    this.provider,
    this.error,
    required this.attempts,
    this.createdAt,
    this.sentAt,
  });

  factory Delivery.fromJson(Map<String, dynamic> j) => Delivery(
        id: j['id'].toString(),
        channel: j['channel']?.toString() ?? '',
        recipientName: j['recipient_name'] as String?,
        destination: j['destination'] as String?,
        status: j['status']?.toString() ?? '',
        provider: j['provider'] as String?,
        error: j['error'] as String?,
        attempts: (j['attempts'] as num?)?.toInt() ?? 0,
        createdAt: parseApiDateTime(j['created_at']),
        sentAt: parseApiDateTime(j['sent_at']),
      );
}

class DeliveryPage {
  final List<Delivery> items;
  final int total;
  const DeliveryPage({required this.items, required this.total});
}

class MessageTemplate {
  final String id;
  final String name;
  final String channel;
  final String category;
  final String? subject;
  final String body;
  final String? providerTemplateName;
  final String language;
  final bool isActive;

  const MessageTemplate({
    required this.id,
    required this.name,
    required this.channel,
    required this.category,
    this.subject,
    required this.body,
    this.providerTemplateName,
    required this.language,
    required this.isActive,
  });

  factory MessageTemplate.fromJson(Map<String, dynamic> j) => MessageTemplate(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        channel: j['channel']?.toString() ?? 'in_app',
        category: j['category']?.toString() ?? 'announcement',
        subject: j['subject'] as String?,
        body: j['body']?.toString() ?? '',
        providerTemplateName: j['provider_template_name'] as String?,
        language: j['language']?.toString() ?? 'en',
        isActive: j['is_active'] as bool? ?? true,
      );
}

final broadcastsApiProvider = Provider<BroadcastsApi>((ref) => BroadcastsApi(ref.watch(apiClientProvider)));

final broadcastsProvider = FutureProvider.autoDispose<BroadcastPage>((ref) => (ref..smooth()).watch(broadcastsApiProvider).list(pageSize: 50));
final broadcastProvider =
    FutureProvider.autoDispose.family<Broadcast, String>((ref, id) => (ref..smooth()).watch(broadcastsApiProvider).get(id));
final broadcastDeliveriesProvider = FutureProvider.autoDispose.family<DeliveryPage, ({String id, String? status})>(
    (ref, q) => (ref..smooth()).watch(broadcastsApiProvider).deliveries(q.id, status: q.status));
final messageTemplatesProvider = FutureProvider.autoDispose.family<List<MessageTemplate>, bool>(
    (ref, includeInactive) => (ref..smooth()).watch(broadcastsApiProvider).templates(includeInactive: includeInactive));
