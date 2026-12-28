import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';

/// The server's record of a gym owner's setup (`GET /onboarding/state`). Progress lives on the
/// server, so setup resumes on any device and survives a refresh or a sign-out.
class OwnerOnboardingState {
  final bool hasWorkspace;
  final String? workspaceSlug;
  final bool completed;
  final Map<String, bool> steps;
  final Map<String, dynamic> profile;
  final Map<String, dynamic> user;

  const OwnerOnboardingState({
    required this.hasWorkspace,
    required this.workspaceSlug,
    required this.completed,
    required this.steps,
    required this.profile,
    required this.user,
  });

  bool get businessDone => steps['business'] == true;
  bool get preferencesDone => steps['preferences'] == true;
  bool get phoneVerified => user['phone_verified'] == true;
  bool get emailVerified => user['email_verified'] == true;
  String get email => user['email']?.toString() ?? '';

  /// Signed in with a real mobile number, and an email (if any) that has been confirmed.
  bool get contactVerified => phoneVerified && (email.isEmpty || emailVerified);
  List<String> get features => [for (final f in (profile['managed_features'] as List? ?? const [])) f.toString()];
  int? get trainersNeeded => (profile['trainers_needed'] as num?)?.toInt();

  factory OwnerOnboardingState.fromJson(Map<String, dynamic> json) => OwnerOnboardingState(
        hasWorkspace: json['has_workspace'] == true,
        workspaceSlug: json['workspace_slug']?.toString(),
        completed: json['onboarding_completed'] == true,
        steps: {
          for (final e in Map<String, dynamic>.from(json['steps'] as Map? ?? const {}).entries) e.key: e.value == true,
        },
        profile: Map<String, dynamic>.from(json['profile'] as Map? ?? const {}),
        user: Map<String, dynamic>.from(json['user'] as Map? ?? const {}),
      );
}

/// Gym-owner setup, on the same endpoints the web onboarding used (`/onboarding/*`).
class OwnerOnboardingApi {
  final ApiClient _client;
  OwnerOnboardingApi(this._client);

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<OwnerOnboardingState> state() => _call(() async {
        final res = await _client.get('/onboarding/state');
        return OwnerOnboardingState.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  /// Creates the gym on first save (workspace, owner membership, main branch, trial) and updates
  /// it afterwards. Returns the new session scoped to that gym, which the caller must adopt.
  Future<({OwnerOnboardingState state, Map<String, dynamic> session})> saveBusiness(Map<String, dynamic> body) =>
      _call(() async {
        final res = await _client.put('/onboarding/business', data: body);
        final data = Map<String, dynamic>.from(res.data as Map);
        return (
          state: OwnerOnboardingState.fromJson(Map<String, dynamic>.from(data['state'] as Map)),
          session: Map<String, dynamic>.from(data['session'] as Map),
        );
      });

  Future<OwnerOnboardingState> savePreferences(Map<String, dynamic> body) => _call(() async {
        final res = await _client.put('/onboarding/preferences', data: body);
        return OwnerOnboardingState.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> advance(String step) => _call(() => _client.post('/onboarding/advance', data: {'step': step}));

  /// Launches the gym. Returns the new session (role and onboarding flags refreshed).
  Future<Map<String, dynamic>> complete() => _call(() async {
        final res = await _client.post('/onboarding/complete', data: {'chosen_plan': null});
        final data = Map<String, dynamic>.from(res.data as Map);
        return Map<String, dynamic>.from(data['session'] as Map);
      });

  /// Saves the features the owner wants and how many trainers the gym needs (0 = none).
  Future<OwnerOnboardingState> saveSetup(List<String> features, int trainersNeeded) => _call(() async {
        final res = await _client.put('/onboarding/setup', data: {'managed_features': features, 'trainers_needed': trainersNeeded});
        return OwnerOnboardingState.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  /// Invites someone as a trainer by the Repsi ID on their profile. Returns their name when known.
  Future<String?> inviteTrainer(String repId) => _call(() async {
        final res = await _client.post('/invitations/invite-by-rep-id', data: {'rep_id': repId, 'role': 'trainer'});
        final data = res.data;
        return data is Map ? data['user_name']?.toString() : null;
      });

  /// Sends a WhatsApp code to [phone] so it can be linked to the signed-in account.
  Future<void> requestPhoneOtp(String phone, String country) =>
      _call(() => _client.post('/auth/me/phone/request-otp', data: {'phone': phone, 'country': country}));

  Future<void> verifyPhone(String phone, String code, String country) =>
      _call(() => _client.post('/auth/me/phone/verify', data: {'phone': phone, 'country': country, 'code': code}));

  Future<void> requestEmailOtp() => _call(() => _client.post('/auth/me/email/request-otp'));

  Future<void> verifyEmail(String code) => _call(() => _client.post('/auth/me/email/verify', data: {'code': code}));

  Future<List<Map<String, dynamic>>> plans() => _call(() async {
        final res = await _client.get('/memberships/plans');
        return [for (final p in (res.data as List? ?? const [])) Map<String, dynamic>.from(p as Map)];
      });

  Future<void> createPlan(String name, int months, double price) => _call(
      () => _client.post('/memberships/plans', data: {'name': name, 'duration_months': months, 'price': price}));

  /// Hides a plan from new sign-ups; plans are never hard-deleted so history keeps its label.
  Future<void> archivePlan(String id) => _call(() => _client.put('/memberships/plans/$id', data: {'is_active': false}));

  Future<Map<String, dynamic>> paymentSettings() => _call(() async {
        final res = await _client.get('/payments/settings');
        return Map<String, dynamic>.from(res.data as Map? ?? const {});
      });

  Future<void> savePaymentSettings(Map<String, dynamic> body) => _call(() => _client.put('/payments/settings', data: body));

  Future<void> uploadPaymentQr(List<int> bytes, String filename) => _call(() => _client.post(
        '/payments/settings/qr-code',
        data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)}),
      ));

  Future<String?> uploadLogo(List<int> bytes, String filename) => _call(() async {
        final res = await _client.post(
          '/organization/logo',
          data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)}),
        );
        return (res.data as Map?)?['logo_url']?.toString();
      });
}

final ownerOnboardingApiProvider = Provider<OwnerOnboardingApi>((ref) => OwnerOnboardingApi(ref.watch(apiClientProvider)));
