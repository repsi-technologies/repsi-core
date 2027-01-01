import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/smooth_cache.dart';
import '../../personal/data/personal_repository.dart';

/// A pair of shoes and how far it has gone.
class Shoe {
  const Shoe({required this.id, required this.name, required this.totalKm, this.runs = 0, this.archived = false});

  factory Shoe.fromJson(Map<String, dynamic> j) => Shoe(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? 'Shoes',
        totalKm: (j['total_km'] as num?)?.toDouble() ?? 0,
        runs: (j['runs'] as num?)?.toInt() ?? 0,
        archived: j['is_archived'] == true,
      );

  final String id;
  final String name;
  final double totalKm;
  final int runs;
  final bool archived;

  /// Most running shoes lose their cushioning somewhere after this.
  bool get worn => totalKm >= 700;
}

final shoesProvider = FutureProvider.autoDispose<List<Shoe>>((ref) async {
  ref.smooth();
  return [for (final j in await ref.watch(personalRepositoryProvider).fetchShoes()) Shoe.fromJson(j)];
});
