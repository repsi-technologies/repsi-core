import '../../app/config/app_config.dart';

class ChartDataPointModel {
  final String label;
  final double value;

  const ChartDataPointModel({
    required this.label,
    required this.value,
  });

  factory ChartDataPointModel.fromJson(Map<String, dynamic> json) {
    return ChartDataPointModel(
      label: json['label']?.toString() ?? '',
      value: (json['value'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'label': label,
      'value': value,
    };
  }
}

/// Active members counted by gender, age and plan.
class MemberBreakdown {
  final int total, male, female, other, notSet, senior, personalTraining;
  final List<ChartDataPointModel> byPlan;

  const MemberBreakdown({
    this.total = 0,
    this.male = 0,
    this.female = 0,
    this.other = 0,
    this.notSet = 0,
    this.senior = 0,
    this.personalTraining = 0,
    this.byPlan = const [],
  });

  factory MemberBreakdown.fromJson(Object? json) {
    if (json is! Map) return const MemberBreakdown();
    int n(String k) => (json[k] as num?)?.toInt() ?? 0;
    return MemberBreakdown(
      total: n('total'),
      male: n('male'),
      female: n('female'),
      other: n('other'),
      notSet: n('not_set'),
      senior: n('senior'),
      personalTraining: n('personal_training'),
      byPlan: [
        for (final p in (json['by_plan'] as List? ?? const []).whereType<Map<String, dynamic>>())
          ChartDataPointModel.fromJson(p),
      ],
    );
  }
}

class BirthdayPerson {
  final String memberId, name;
  final String? phone, avatarUrl;

  const BirthdayPerson({required this.memberId, required this.name, this.phone, this.avatarUrl});

  factory BirthdayPerson.fromJson(Map<String, dynamic> j) => BirthdayPerson(
        memberId: '${j['member_id']}',
        name: '${j['name'] ?? ''}',
        phone: j['phone']?.toString(),
        avatarUrl: AppConfig.resolveMediaUrl(j['avatar_url']?.toString()),
      );
}

/// A member whose plan ends within a week.
class PlanEnding {
  final String memberId, name;
  final String? planName, avatarUrl;
  final DateTime endDate;

  const PlanEnding({required this.memberId, required this.name, this.planName, this.avatarUrl, required this.endDate});

  factory PlanEnding.fromJson(Map<String, dynamic> j) => PlanEnding(
        memberId: '${j['member_id']}',
        name: '${j['name'] ?? ''}',
        planName: j['plan_name']?.toString(),
        avatarUrl: AppConfig.resolveMediaUrl(j['avatar_url']?.toString()),
        endDate: DateTime.tryParse('${j['end_date']}') ?? DateTime.now(),
      );
}

class DashboardMetricsModel {
  final int activeMembers;
  final double monthlyRevenue;
  final int todayAttendance;
  final int expiringMemberships;
  final double revenueGrowthPct;
  final String attendancePeakHour;
  final int recentCheckinsCount;
  final List<ChartDataPointModel> revenueChart;
  final List<ChartDataPointModel> attendanceChart;
  final int pendingJoinRequests;
  final int insideNow;
  final int newMembersThisMonth;
  final int checkinsThisWeek;
  final int checkinsLastWeek;
  final MemberBreakdown breakdown;
  final List<BirthdayPerson> birthdaysToday;

  /// Check-ins today by hour; the label is the hour, 0 to 23.
  final List<ChartDataPointModel> checkinsByHour;
  final List<PlanEnding> plansEnding;

  const DashboardMetricsModel({
    required this.activeMembers,
    required this.monthlyRevenue,
    required this.todayAttendance,
    required this.expiringMemberships,
    this.revenueGrowthPct = 0.0,
    this.attendancePeakHour = '6:00 PM',
    this.recentCheckinsCount = 0,
    this.revenueChart = const [],
    this.attendanceChart = const [],
    this.pendingJoinRequests = 0,
    this.insideNow = 0,
    this.newMembersThisMonth = 0,
    this.checkinsThisWeek = 0,
    this.checkinsLastWeek = 0,
    this.breakdown = const MemberBreakdown(),
    this.birthdaysToday = const [],
    this.checkinsByHour = const [],
    this.plansEnding = const [],
  });

  /// Week-over-week change in check-ins, or null when last week had none.
  double? get checkinsTrendPct =>
      checkinsLastWeek > 0 ? (checkinsThisWeek - checkinsLastWeek) * 100 / checkinsLastWeek : null;

  factory DashboardMetricsModel.fromJson(Map<String, dynamic> json) {
    final revList = (json['revenue_chart'] as List<dynamic>?)
            ?.map((e) => ChartDataPointModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final attList = (json['attendance_chart'] as List<dynamic>?)
            ?.map((e) => ChartDataPointModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return DashboardMetricsModel(
      activeMembers: (json['active_members'] as num?)?.toInt() ?? 0,
      monthlyRevenue: (json['monthly_revenue'] as num?)?.toDouble() ?? 0.0,
      todayAttendance: (json['today_attendance'] as num?)?.toInt() ?? 0,
      expiringMemberships: (json['expiring_memberships'] as num?)?.toInt() ?? 0,
      revenueGrowthPct: (json['revenue_growth_pct'] as num?)?.toDouble() ?? 0.0,
      attendancePeakHour: json['attendance_peak_hour'] as String? ?? '6:00 PM',
      recentCheckinsCount: (json['recent_checkins_count'] as num?)?.toInt() ?? 0,
      revenueChart: revList,
      attendanceChart: attList,
      pendingJoinRequests: (json['pending_join_requests'] as num?)?.toInt() ?? 0,
      insideNow: (json['inside_now'] as num?)?.toInt() ?? 0,
      newMembersThisMonth: (json['new_members_this_month'] as num?)?.toInt() ?? 0,
      checkinsThisWeek: (json['checkins_this_week'] as num?)?.toInt() ?? 0,
      checkinsLastWeek: (json['checkins_last_week'] as num?)?.toInt() ?? 0,
      breakdown: MemberBreakdown.fromJson(json['member_breakdown']),
      checkinsByHour: [for (final h in (json['checkins_by_hour'] as List? ?? const []).whereType<Map<String, dynamic>>()) ChartDataPointModel.fromJson(h)],
      plansEnding: [for (final m in (json['plans_ending'] as List? ?? const []).whereType<Map<String, dynamic>>()) PlanEnding.fromJson(m)],
      birthdaysToday: [
        for (final b in (json['birthdays_today'] as List? ?? const []).whereType<Map<String, dynamic>>())
          BirthdayPerson.fromJson(b),
      ],
    );
  }

  factory DashboardMetricsModel.empty() {
    return const DashboardMetricsModel(
      activeMembers: 0,
      monthlyRevenue: 0.0,
      todayAttendance: 0,
      expiringMemberships: 0,
      revenueGrowthPct: 0.0,
      attendancePeakHour: 'N/A',
      recentCheckinsCount: 0,
      revenueChart: [],
      attendanceChart: [],
    );
  }
}
