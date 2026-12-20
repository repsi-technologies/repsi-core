import '../../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';

/// A gym trainer as the owner sees it (`TrainerResponse` in app/api/app/schemas/trainer.py).
class OwnerTrainer {
  final String id;
  final String name;
  final String phone;
  final String? email;
  final String? specialization;
  final String? bio;
  final double hourlyRate;
  final String status; // INVITED, ACTIVE, INACTIVE, SUSPENDED
  final bool isActive;
  final int clientsCount;
  final int todaySessions;

  const OwnerTrainer({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.specialization,
    this.bio,
    this.hourlyRate = 0,
    this.status = 'ACTIVE',
    this.isActive = true,
    this.clientsCount = 0,
    this.todaySessions = 0,
  });

  factory OwnerTrainer.fromJson(Map<String, dynamic> j) => OwnerTrainer(
        id: j['id'].toString(),
        name: (j['name'] as String?)?.trim().isNotEmpty == true ? (j['name'] as String).trim() : 'Trainer',
        phone: (j['phone'] as String?) ?? '',
        email: j['email'] as String?,
        specialization: j['specialization'] as String?,
        bio: j['bio'] as String?,
        hourlyRate: (j['hourly_rate'] as num?)?.toDouble() ?? 0,
        // Enum values arrive as "ACTIVE"; older payloads used "TrainerStatus.ACTIVE".
        status: (j['status']?.toString() ?? 'ACTIVE').split('.').last.toUpperCase(),
        isActive: j['is_active'] != false,
        clientsCount: (j['assigned_clients_count'] as num?)?.toInt() ?? 0,
        todaySessions: (j['today_sessions_count'] as num?)?.toInt() ?? 0,
      );
}

/// Owner-side trainer management. Same endpoints as the web dashboard (`repsiApi.*Trainer*`):
/// app/api/app/api/v1/trainers.py.
class OwnerTrainersApi {
  final ApiClient _api;
  OwnerTrainersApi(this._api);

  /// GET /trainers (removed trainers are excluded by the server).
  Future<List<OwnerTrainer>> list() async {
    final res = await _api.get<List<dynamic>>('/trainers');
    return (res.data ?? const [])
        .map((e) => OwnerTrainer.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// POST /trainers (`TrainerCreate`).
  Future<void> create({
    required String name,
    required String phone,
    String? email,
    String? specialization,
    double hourlyRate = 0,
    String? bio,
  }) =>
      _api.post<Map<String, dynamic>>('/trainers', data: {
        'name': name,
        'phone': phone,
        if (email != null && email.isNotEmpty) 'email': email,
        if (specialization != null && specialization.isNotEmpty) 'specialization': specialization,
        'hourly_rate': hourlyRate,
        if (bio != null && bio.isNotEmpty) 'bio': bio,
      });

  /// PATCH /trainers/{id} (`TrainerUpdate`, only the keys sent are changed).
  Future<void> update(String id, Map<String, dynamic> changes) =>
      _api.patch<Map<String, dynamic>>('/trainers/$id', data: changes);

  /// DELETE /trainers/{id}: soft delete (status REMOVED) and ends their client assignments.
  Future<void> remove(String id) => _api.delete<dynamic>('/trainers/$id');

  /// POST /trainer-client/assign (`TrainerClientAssignRequest`).
  Future<void> assignClient({required String trainerId, required String memberId, String? notes}) =>
      _api.post<Map<String, dynamic>>('/trainer-client/assign', data: {
        'trainer_id': trainerId,
        'client_id': memberId,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      });
}

final ownerTrainersApiProvider = Provider<OwnerTrainersApi>((ref) => OwnerTrainersApi(ref.watch(apiClientProvider)));

final ownerTrainersProvider =
    FutureProvider.autoDispose<List<OwnerTrainer>>((ref) => (ref..smooth()).watch(ownerTrainersApiProvider).list());
