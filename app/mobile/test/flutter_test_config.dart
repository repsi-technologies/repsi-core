import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's own fonts, so tests measure text as people see it. Without this every letter is a
/// wide square and long labels look as if they overflow.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const families = {
    'Gabarito': ['Gabarito-SemiBold', 'Gabarito-Bold'],
    'Figtree': ['Figtree-Regular', 'Figtree-Medium', 'Figtree-SemiBold', 'Figtree-Bold', 'Figtree-ExtraBold'],
    'RepsiSymbols': ['IBMPlexSans-Regular', 'IBMPlexSans-SemiBold', 'IBMPlexSans-Bold'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(File('assets/fonts/$file.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await loader.load();
  }
  await testMain();
}
