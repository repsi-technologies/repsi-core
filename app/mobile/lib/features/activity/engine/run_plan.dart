import 'activity_kind.dart';

/// What sort of run it is. Saved with the run and used in its name.
enum RunType {
  easy('Easy', 'Relaxed, you can talk'),
  long('Long', 'Further than usual'),
  fast('Fast', 'Hard effort');

  const RunType(this.label, this.hint);
  final String label;
  final String hint;
}

/// What the person chose before starting. Everything is optional: an empty plan is "just run".
class RunPlan {
  const RunPlan({this.goalMeters, this.type, this.shoeId, this.shoeName});

  final double? goalMeters;
  final RunType? type;
  final String? shoeId;
  final String? shoeName; // kept so the shoe is named without internet

  static RunPlan fromJson(Map<String, dynamic>? j) => j == null
      ? const RunPlan()
      : RunPlan(
          goalMeters: (j['goal'] as num?)?.toDouble(),
          type: RunType.values.asNameMap()[j['type']],
          shoeId: j['shoe'] as String?,
          shoeName: j['shoe_name'] as String?,
        );

  Map<String, Object?> toJson() => {
        if (goalMeters != null) 'goal': goalMeters,
        if (type != null) 'type': type!.name,
        if (shoeId != null) 'shoe': shoeId,
        if (shoeName != null) 'shoe_name': shoeName,
      };

  RunPlan withGoal(double? meters) => RunPlan(goalMeters: meters, type: type, shoeId: shoeId, shoeName: shoeName);
  RunPlan withType(RunType? t) => RunPlan(goalMeters: goalMeters, type: t, shoeId: shoeId, shoeName: shoeName);
  RunPlan withShoe(String? id, String? name) => RunPlan(goalMeters: goalMeters, type: type, shoeId: id, shoeName: name);

  /// Only what makes sense for [kind]: no distance goal without GPS, no run type on a ride.
  RunPlan forKind(ActivityKind kind) => RunPlan(
        goalMeters: kind.usesGps ? goalMeters : null,
        type: kind.isRun ? type : null,
        shoeId: kind.showsPace ? shoeId : null,
        shoeName: kind.showsPace ? shoeName : null,
      );
}
