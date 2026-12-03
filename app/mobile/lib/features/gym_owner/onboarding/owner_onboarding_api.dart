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

  Future<String?> uploadLogo(List<int> bytes, String filename) => _call(() async {
        final res = await _client.post(
          '/organization/logo',
          data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)}),
        );
        return (res.data as Map?)?['logo_url']?.toString();
      });
}

final ownerOnboardingApiProvider = Provider<OwnerOnboardingApi>((ref) => OwnerOnboardingApi(ref.watch(apiClientProvider)));
