import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String?> saveFile(
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
}) async {
  final dir = Platform.isAndroid || Platform.isIOS
      ? await getApplicationDocumentsDirectory()
      : (await getDownloadsDirectory()) ?? await getApplicationDocumentsDirectory();
  final safeName = fileName.replaceAll(RegExp(r'[\/:*?"<>|]'), '_');
  final file = File('${dir.path}${Platform.pathSeparator}$safeName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
