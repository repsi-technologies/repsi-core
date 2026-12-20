import '../../../../core/providers/smooth_cache.dart';
import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_time.dart';
import '../../../../core/providers/api_provider.dart';

/// Gym CRM (`/crm/*`, app/api/app/api/v1/crm.py). Every call is scoped to the signed-in
/// workspace by the API; owners, admins, managers and staff are allowed.
class CrmApi {
  final ApiClient _api;
  CrmApi(this._api);

  /// GET /crm/dashboard
  Future<CrmDashboard> dashboard() async =>
      CrmDashboard.fromJson((await _api.get<Map<String, dynamic>>('/crm/dashboard')).data!);

  /// GET /crm/pipeline
  Future<List<PipelineStage>> pipeline() async {
    final res = await _api.get<List<dynamic>>('/crm/pipeline');
    return (res.data ?? const []).map((e) => PipelineStage.fromJson(_map(e))).toList();
  }

  /// GET /crm/leads?query=&status=&page=&page_size=
  Future<LeadPage> leads({String? query, String? status, int page = 1, int pageSize = 100}) async {
    final res = await _api.get<Map<String, dynamic>>('/crm/leads', queryParameters: {
      if (query != null && query.isNotEmpty) 'query': query,
      if (status != null && status.isNotEmpty) 'status': status,
      'page': page,
      'page_size': pageSize,
    });
    final data = res.data ?? const {};
    return LeadPage(
      items: ((data['items'] as List?) ?? const []).map((e) => Lead.fromJson(_map(e))).toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// POST /crm/leads (LeadCreate)
  Future<Lead> createLead(Map<String, dynamic> body) async =>
      Lead.fromJson((await _api.post<Map<String, dynamic>>('/crm/leads', data: body)).data!);

  /// DELETE /crm/leads/{id}
  Future<void> deleteLead(String id) => _api.delete<Map<String, dynamic>>('/crm/leads/$id');

  /// PATCH /crm/leads/{id}/status (LeadStatusUpdate: status, notes, lost_reason)
  Future<Lead> updateStatus(String id, String status, {String? notes, String? lostReason}) async =>
      Lead.fromJson((await _api.patch<Map<String, dynamic>>('/crm/leads/$id/status', data: {
        'status': status,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        if (lostReason != null && lostReason.isNotEmpty) 'lost_reason': lostReason,
      }))
          .data!);

  /// POST /crm/leads/{id}/convert (LeadConvertRequest). The server links an existing member with the
  /// same phone/email or provisions the member + account itself; the app never creates one.
  Future<ConvertResult> convert(String id, {String? password}) async {
    final res = await _api.post<Map<String, dynamic>>('/crm/leads/$id/convert', data: {
      if (password != null && password.isNotEmpty) 'password': password,
    });
    final d = res.data ?? const {};
    return ConvertResult(
      memberId: d['member_id']?.toString(),
      wasExisting: d['was_existing_member'] == true,
      message: d['message']?.toString() ?? 'Lead converted to member',
    );
  }

  /// GET /crm/follow-ups?status_filter=
  Future<List<FollowUp>> followUps({String? status}) async {
    final res = await _api.get<List<dynamic>>('/crm/follow-ups',
        queryParameters: {if (status != null && status.isNotEmpty) 'status_filter': status});
    return (res.data ?? const []).map((e) => FollowUp.fromJson(_map(e))).toList();
  }

  /// POST /crm/follow-ups (LeadFollowUpCreate)
  Future<void> createFollowUp({String? leadId, required String type, required DateTime scheduledAt, String? notes}) =>
      _api.post<Map<String, dynamic>>('/crm/follow-ups', data: {
        if (leadId != null) 'lead_id': leadId,
        'follow_up_type': type,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      });

  /// PATCH /crm/follow-ups/{id} (LeadFollowUpUpdate: status, notes)
  Future<void> updateFollowUp(String id, String status, {String? notes}) =>
      _api.patch<Map<String, dynamic>>('/crm/follow-ups/$id', data: {
        'status': status,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      });

  /// GET /crm/at-risk
  Future<List<AtRiskMember>> atRisk() async {
    final res = await _api.get<List<dynamic>>('/crm/at-risk');
    return (res.data ?? const []).map((e) => AtRiskMember.fromJson(_map(e))).toList();
  }
}

/// Instagram and Facebook ad leads (`/crm/instagram*`, app/api/app/api/v1/meta_leads.py).
extension CrmInstagramApi on CrmApi {
  /// GET /crm/instagram
  Future<InstagramStatus> instagram() async =>
      InstagramStatus.fromJson((await _api.get<Map<String, dynamic>>('/crm/instagram')).data!);

  /// POST /crm/instagram/connect: the Facebook sign-in page where the owner picks the gym's Page.
  Future<Uri> instagramConnectLink() async =>
      Uri.parse((await _api.post<Map<String, dynamic>>('/crm/instagram/connect')).data!['url'] as String);

  /// POST /crm/instagram/sync: fetches recent leads from every connected Page.
  Future<({int added, List<String> failed})> instagramSync() async {
    final d = (await _api.post<Map<String, dynamic>>('/crm/instagram/sync')).data ?? const {};
    return (added: _int(d['added']), failed: ((d['failed'] as List?) ?? const []).map((e) => '$e').toList());
  }

  /// DELETE /crm/instagram/{id}
  Future<void> instagramDisconnect(String id) => _api.delete<dynamic>('/crm/instagram/${Uri.encodeComponent(id)}');

  /// POST /crm/instagram/import: the CSV downloaded from Meta.
  Future<({int added, int alreadyAdded, int skipped})> importLeads(List<int> bytes, String filename) async {
    final d = (await _api.post<Map<String, dynamic>>('/crm/instagram/import',
                data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)})))
            .data ??
        const {};
    return (added: _int(d['added']), alreadyAdded: _int(d['already_added']), skipped: _int(d['skipped']));
  }
}

class InstagramPage {
  const InstagramPage({required this.id, required this.name, this.instagram, required this.needsReconnect, this.lastLeadAt});
  final String id;
  final String name;
  final String? instagram;
  final bool needsReconnect;
  final DateTime? lastLeadAt;

  factory InstagramPage.fromJson(Map<String, dynamic> j) => InstagramPage(
        id: j['id'].toString(),
        name: j['page_name']?.toString() ?? 'Facebook Page',
        instagram: (j['instagram_username']?.toString() ?? '').isEmpty ? null : j['instagram_username'].toString(),
        needsReconnect: j['status'] != 'active',
        lastLeadAt: parseApiDateTime(j['last_lead_at']),
      );
}

class InstagramStatus {
  const InstagramStatus({required this.canConnect, required this.canManage, required this.pages});
  final bool canConnect;
  final bool canManage;
  final List<InstagramPage> pages;

  factory InstagramStatus.fromJson(Map<String, dynamic> j) => InstagramStatus(
        canConnect: j['can_connect'] == true,
        canManage: j['can_manage'] == true,
        pages: ((j['pages'] as List?) ?? const []).map((e) => InstagramPage.fromJson(_map(e))).toList(),
      );
}

final crmInstagramProvider =
    FutureProvider.autoDispose<InstagramStatus>((ref) => (ref..smooth()).watch(crmApiProvider).instagram());

Map<String, dynamic> _map(Object? e) => Map<String, dynamic>.from(e as Map);
double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// Lead stages in pipeline order (LeadStatus in app/api/app/models/crm.py).
const leadStages = <(String, String)>[
  ('new', 'New'),
  ('contacted', 'Contacted'),
  ('visit_scheduled', 'Visit scheduled'),
  ('trial', 'Trial'),
  ('negotiation', 'Negotiation'),
  ('converted', 'Converted'),
  ('lost', 'Lost'),
];

String stageLabel(String status) =>
    leadStages.firstWhere((s) => s.$1 == status, orElse: () => (status, status.replaceAll('_', ' '))).$2;

const leadSources = ['Walk-in', 'Website', 'Instagram', 'Facebook', 'Referral', 'WhatsApp'];
const leadPriorities = ['low', 'medium', 'high', 'urgent'];
const followUpTypes = <(String, String)>[
  ('call', 'Call'),
  ('whatsapp', 'WhatsApp'),
  ('email', 'Email'),
  ('visit', 'Visit'),
  ('trial', 'Trial'),
  ('renewal', 'Renewal'),
  ('other', 'Other'),
];

String followUpTypeLabel(String t) =>
    followUpTypes.firstWhere((f) => f.$1 == t, orElse: () => (t, t)).$2;

class Lead {
  final String id;
  final String firstName;
  final String lastName;
  final String phone;
  final String? email;
  final String source;
  final String status;
  final String priority;
  final String? interestedPlan;
  final double expectedValue;
  final DateTime? nextFollowUpAt;
  final String? convertedMemberId;
  final String? lostReason;
  final String? notes;
  final DateTime? createdAt;

  const Lead({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phone,
    this.email,
    required this.source,
    required this.status,
    required this.priority,
    this.interestedPlan,
    required this.expectedValue,
    this.nextFollowUpAt,
    this.convertedMemberId,
    this.lostReason,
    this.notes,
    this.createdAt,
  });

  String get name {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty || n == '-' ? phone : n;
  }

  bool get isConverted => status == 'converted' || convertedMemberId != null;
  bool get isOpen => !isConverted && status != 'lost';

  factory Lead.fromJson(Map<String, dynamic> j) => Lead(
        id: j['id'].toString(),
        firstName: j['first_name']?.toString() ?? '',
        lastName: j['last_name']?.toString() ?? '',
        phone: j['phone']?.toString() ?? '',
        email: (j['email'] as String?)?.trim().isEmpty ?? true ? null : j['email'] as String,
        source: j['source']?.toString() ?? 'Walk-in',
        status: j['status']?.toString() ?? 'new',
        priority: j['priority']?.toString() ?? 'medium',
        interestedPlan: j['interested_plan'] as String?,
        expectedValue: _num(j['expected_value']),
        nextFollowUpAt: parseApiDateTime(j['next_follow_up_at']),
        convertedMemberId: j['converted_member_id'] as String?,
        lostReason: j['lost_reason'] as String?,
        notes: j['notes'] as String?,
        createdAt: parseApiDateTime(j['created_at']),
      );
}

class LeadPage {
  final List<Lead> items;
  final int total;
  const LeadPage({required this.items, required this.total});
}

class PipelineStage {
  final String stage;
  final String title;
  final int count;
  final double totalValue;
  final List<Lead> leads;
  const PipelineStage({required this.stage, required this.title, required this.count, required this.totalValue, required this.leads});

  factory PipelineStage.fromJson(Map<String, dynamic> j) => PipelineStage(
        stage: j['stage']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        count: _int(j['count']),
        totalValue: _num(j['total_value']),
        leads: ((j['leads'] as List?) ?? const []).map((e) => Lead.fromJson(_map(e))).toList(),
      );
}

class CrmDashboard {
  final int totalLeads;
  final int newLeads;
  final int trials;
  final int convertedLeads;
  final double conversionRatePct;
  final int followUpsDueToday;
  final int overdueFollowUps;
  final int upcomingFollowUps;
  final int renewalsDue;
  final int inactiveMembers;
  final double pipelineValue;

  const CrmDashboard({
    required this.totalLeads,
    required this.newLeads,
    required this.trials,
    required this.convertedLeads,
    required this.conversionRatePct,
    required this.followUpsDueToday,
    required this.overdueFollowUps,
    required this.upcomingFollowUps,
    required this.renewalsDue,
    required this.inactiveMembers,
    required this.pipelineValue,
  });

  factory CrmDashboard.fromJson(Map<String, dynamic> j) => CrmDashboard(
        totalLeads: _int(j['total_leads']),
        newLeads: _int(j['new_leads']),
        trials: _int(j['trials']),
        convertedLeads: _int(j['converted_leads']),
        conversionRatePct: _num(j['conversion_rate_pct']),
        followUpsDueToday: _int(j['follow_ups_due_today']),
        overdueFollowUps: _int(j['overdue_follow_ups']),
        upcomingFollowUps: _int(j['upcoming_follow_ups']),
        renewalsDue: _int(j['renewals_due_count']),
        inactiveMembers: _int(j['inactive_members_count']),
        pipelineValue: _num(j['estimated_pipeline_value']),
      );
}

class FollowUp {
  final String id;
  final String? leadId;
  final String leadName;
  final String? leadPhone;
  final String type;
  final DateTime? scheduledAt;
  final String status;
  final String? notes;
  final DateTime? completedAt;

  const FollowUp({
    required this.id,
    this.leadId,
    required this.leadName,
    this.leadPhone,
    required this.type,
    this.scheduledAt,
    required this.status,
    this.notes,
    this.completedAt,
  });

  bool get isOverdue => status == 'pending' && scheduledAt != null && scheduledAt!.isBefore(DateTime.now());

  factory FollowUp.fromJson(Map<String, dynamic> j) => FollowUp(
        id: j['id'].toString(),
        leadId: j['lead_id'] as String?,
        leadName: (j['lead_name'] as String?)?.trim().isNotEmpty == true ? j['lead_name'] as String : 'Lead',
        leadPhone: j['lead_phone'] as String?,
        type: j['follow_up_type']?.toString() ?? 'call',
        scheduledAt: parseApiDateTime(j['scheduled_at']),
        status: j['status']?.toString() ?? 'pending',
        notes: j['notes'] as String?,
        completedAt: parseApiDateTime(j['completed_at']),
      );
}

class AtRiskMember {
  final String memberId;
  final String name;
  final String phone;
  final String email;
  final int daysInactive;
  final String? lastVisit;
  final String riskLevel;
  final String? currentPlan;

  const AtRiskMember({
    required this.memberId,
    required this.name,
    required this.phone,
    required this.email,
    required this.daysInactive,
    this.lastVisit,
    required this.riskLevel,
    this.currentPlan,
  });

  factory AtRiskMember.fromJson(Map<String, dynamic> j) => AtRiskMember(
        memberId: j['member_id'].toString(),
        name: j['member_name']?.toString() ?? '',
        phone: j['phone']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        daysInactive: _int(j['days_inactive']),
        lastVisit: j['last_visit'] as String?,
        riskLevel: j['risk_level']?.toString() ?? '',
        currentPlan: j['current_plan'] as String?,
      );
}

class ConvertResult {
  final String? memberId;
  final bool wasExisting;
  final String message;
  const ConvertResult({this.memberId, required this.wasExisting, required this.message});
}

final crmApiProvider = Provider<CrmApi>((ref) => CrmApi(ref.watch(apiClientProvider)));

final crmDashboardProvider = FutureProvider.autoDispose<CrmDashboard>((ref) => (ref..smooth()).watch(crmApiProvider).dashboard());
final crmPipelineProvider = FutureProvider.autoDispose<List<PipelineStage>>((ref) => (ref..smooth()).watch(crmApiProvider).pipeline());
final crmLeadsProvider = FutureProvider.autoDispose.family<LeadPage, ({String query, String? status})>(
    (ref, q) => (ref..smooth()).watch(crmApiProvider).leads(query: q.query, status: q.status));
final crmFollowUpsProvider =
    FutureProvider.autoDispose.family<List<FollowUp>, String>((ref, status) => (ref..smooth()).watch(crmApiProvider).followUps(status: status));
final crmAtRiskProvider = FutureProvider.autoDispose<List<AtRiskMember>>((ref) => (ref..smooth()).watch(crmApiProvider).atRisk());

/// Open leads to attach a follow-up to (converted leads are refused by the API).
final crmOpenLeadsProvider = FutureProvider.autoDispose<List<Lead>>((ref) async {
  ref.smooth();
  final page = await ref.watch(crmApiProvider).leads(pageSize: 100);
  return page.items.where((l) => !l.isConverted).toList();
});
