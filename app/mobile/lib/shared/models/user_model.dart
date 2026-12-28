import '../../app/config/app_config.dart';

enum UserRole {
  owner,
  admin,
  manager,
  trainer,
  staff,
  user,
  superAdmin;

  String get dbValue {
    switch (this) {
      case UserRole.superAdmin:
        return 'SUPER_ADMIN';
      case UserRole.owner:
        return 'OWNER';
      case UserRole.admin:
        return 'ADMIN';
      case UserRole.manager:
        return 'MANAGER';
      case UserRole.trainer:
        return 'TRAINER';
      case UserRole.staff:
        return 'STAFF';
      case UserRole.user:
        return 'USER';
    }
  }

  static UserRole fromString(String value) {
    final clean = value.replaceAll('_', '').toUpperCase();
    switch (clean) {
      case 'ADMIN':
        return UserRole.admin;
      case 'MANAGER':
        return UserRole.manager;
      case 'TRAINER':
        return UserRole.trainer;
      case 'STAFF':
        return UserRole.staff;
      case 'USER':
      case 'MEMBER':
        return UserRole.user;
      case 'SUPERADMIN':
        return UserRole.superAdmin;
      default:
        return UserRole.owner;
    }
  }
}

class UserModel {
  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final bool isSuperadmin;
  final bool isActive;
  final String role;
  final String? workspaceId;

  final String? avatarUrl;
  final String? gymName;
  final String? preferredLanguage;
  final String? fitnessMode;
  final bool emailVerified;
  final bool phoneVerified;

  /// Server says setup isn't finished: an owner whose gym hasn't launched, or a new account that
  /// hasn't picked personal fitness or a gym yet (`onboarding_required` on /auth/me).
  final bool onboardingRequired;

  /// The app already asked for this person's fitness goal (on any device).
  final bool goalPrompted;

  /// Short public ID (e.g. REP7K2M9Q) a gym uses to invite this person.
  final String? repId;

  /// What the business this session is in charges members in (ISO code), or null without one.
  final String? currency;

  /// `gym`, or `coaching` for a solo trainer's own space.
  final String workspaceKind;

  /// Tools the server refuses for this workspace right now: key, label, why and (for owners) reason.
  final List<Map<String, dynamic>> toolsOff;

  UserModel({
    required this.id,
    this.repId,
    required this.email,
    required this.fullName,
    this.phone,
    this.avatarUrl,
    this.gymName,
    required this.isSuperadmin,
    required this.isActive,
    this.role = 'OWNER',
    this.workspaceId,
    this.preferredLanguage,
    this.fitnessMode,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.onboardingRequired = false,
    this.goalPrompted = false,
    this.workspaceKind = 'gym',
    this.currency,
    this.toolsOff = const [],
  });

  bool get isIndependent =>
      (workspaceId == null || workspaceId!.isEmpty) && fitnessMode == 'independent';

  bool get hasGym =>
      (workspaceId != null && workspaceId!.isNotEmpty) ||
      (fitnessMode != 'independent' &&
          (role.toUpperCase() == 'USER' || role.toUpperCase() == 'MEMBER'));

  bool get isOwner => role.toUpperCase() == 'OWNER';

  /// Front-desk staff: the business's home, members and check-ins, without its money settings or tools.
  bool get isFrontDesk => role.toUpperCase() == 'STAFF';

  bool get inCoachingSpace => workspaceKind == 'coaching' && (workspaceId ?? '').isNotEmpty;

  /// A solo trainer in their own space.
  bool get isCoach => isOwner && inCoachingSpace;

  /// An owner whose gym exists but hasn't finished setup (business, hours, branch, launch).
  bool get needsGymSetup => isOwner && onboardingRequired;

  /// Signed in with no gym and no personal mode yet (e.g. a new Google account): the server marks
  /// these `onboarding_required`. [hasGym] can't tell: it counts any non-independent USER as a member.
  bool get needsModeChoice =>
      onboardingRequired &&
      (workspaceId == null || workspaceId!.isEmpty) &&
      fitnessMode != 'independent' &&
      !isSuperadmin &&
      role.toUpperCase() == 'USER';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      repId: json['rep_id']?.toString(),
      email: json['email']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? 'User',
      phone: json['phone']?.toString(),
      avatarUrl: AppConfig.resolveMediaUrl(json['avatar_url']?.toString()),
      gymName: json['gym_name']?.toString(),
      isSuperadmin: json['is_superadmin'] == true,
      isActive: json['is_active'] != false,
      role: json['role']?.toString() ?? 'OWNER',
      workspaceId: json['workspace_id']?.toString(),
      preferredLanguage: json['preferred_language']?.toString(),
      fitnessMode: json['fitness_mode']?.toString(),
      emailVerified: json['email_verified'] == true,
      phoneVerified: json['phone_verified'] == true,
      onboardingRequired: json['onboarding_required'] == true,
      goalPrompted: json['goal_prompted'] == true,
      workspaceKind: json['workspace_kind']?.toString() ?? 'gym',
      currency: json['currency']?.toString(),
      toolsOff: [for (final t in (json['tools_off'] as List?) ?? const []) if (t is Map) Map<String, dynamic>.from(t)],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'rep_id': repId,
      'phone': phone,
      'avatar_url': avatarUrl,
      'gym_name': gymName,
      'is_superadmin': isSuperadmin,
      'is_active': isActive,
      'role': role,
      'workspace_id': workspaceId,
      'preferred_language': preferredLanguage,
      'fitness_mode': fitnessMode,
      'email_verified': emailVerified,
      'phone_verified': phoneVerified,
      'onboarding_required': onboardingRequired,
      'goal_prompted': goalPrompted,
      'workspace_kind': workspaceKind,
      'currency': currency,
      'tools_off': toolsOff,
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phone,
    String? avatarUrl,
    bool clearAvatar = false,
    bool? isSuperadmin,
    bool? isActive,
    String? role,
    String? workspaceId,
    String? fitnessMode,
    bool? emailVerified,
    bool? phoneVerified,
    bool? goalPrompted,
  }) {
    return UserModel(
      id: id ?? this.id,
      repId: repId,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      gymName: gymName,
      isSuperadmin: isSuperadmin ?? this.isSuperadmin,
      isActive: isActive ?? this.isActive,
      role: role ?? this.role,
      workspaceId: workspaceId ?? this.workspaceId,
      preferredLanguage: preferredLanguage,
      fitnessMode: fitnessMode ?? this.fitnessMode,
      emailVerified: emailVerified ?? this.emailVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      onboardingRequired: onboardingRequired,
      goalPrompted: goalPrompted ?? this.goalPrompted,
      workspaceKind: workspaceKind,
      currency: currency,
      toolsOff: toolsOff,
    );
  }
}
