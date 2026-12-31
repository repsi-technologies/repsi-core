import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/providers/smooth_cache.dart';
import '../data/personal_repository.dart';

/// The six-pack goal: verdict, this week, weekly plan and photo list.
final physiqueProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  ref.smooth();
  return ref.watch(personalRepositoryProvider).fetchPhysique();
});

/// A progress photo, kept in memory only while it is on screen and never written to the phone.
final progressPhotoProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, id) => ref.watch(personalRepositoryProvider).fetchProgressPhoto(id),
);

typedef ProgressPhotoPicker = Future<Uint8List?> Function(ImageSource source);

final progressPhotoPickerProvider = Provider<ProgressPhotoPicker>((_) => (source) async {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 88);
      return file?.readAsBytes();
    });

const runLabels = {'easy': 'Easy run', 'tempo': 'Tempo run', 'intervals': 'Intervals', 'long': 'Long run'};
const liftLabels = {'push': 'Push', 'pull': 'Pull', 'legs': 'Legs', 'upper': 'Upper body', 'lower': 'Lower body', 'full': 'Full body'};

/// "Easy run · Legs · Core", or "Rest day".
String describeDay(Map<String, dynamic> d) {
  final parts = [
    if (d['run'] != null) runLabels[d['run']]!,
    if (d['lift'] != null) liftLabels[d['lift']]!,
    if (d['core'] == true) 'Core',
  ];
  return parts.isEmpty ? 'Rest day' : parts.join(' · ');
}
