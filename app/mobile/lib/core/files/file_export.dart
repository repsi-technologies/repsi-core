import 'dart:convert';
import 'dart:typed_data';

import 'file_export_io.dart' if (dart.library.js_interop) 'file_export_web.dart' as impl;

/// Hands a generated file (CSV export, receipt PDF) to the user: a browser download on the
/// web, a file in Downloads (desktop) or app documents (phones) elsewhere.
/// Returns the saved path on native platforms, null on the web.
Future<String?> saveFile(
  Uint8List bytes, {
  required String fileName,
  String mimeType = 'application/octet-stream',
}) =>
    impl.saveFile(bytes, fileName: fileName, mimeType: mimeType);

/// RFC 4180 CSV with a UTF-8 BOM, so Excel opens Tamil/Hindi names correctly.
Uint8List encodeCsv(List<String> header, Iterable<List<Object?>> rows) {
  String cell(Object? value) {
    var text = value?.toString() ?? '';
    // Spreadsheet formula injection: a cell starting with = + - @ runs as a formula in Excel.
    if (text.isNotEmpty && '=+-@\t\r'.contains(text[0])) text = "'$text";
    final quote = text.contains(RegExp(r'[",\r\n]'));
    return quote ? '"${text.replaceAll('"', '""')}"' : text;
  }

  final buffer = StringBuffer('﻿')..write(header.map(cell).join(','));
  for (final row in rows) {
    buffer
      ..write('\r\n')
      ..write(row.map(cell).join(','));
  }
  return Uint8List.fromList(utf8.encode(buffer.toString()));
}

Future<String?> saveCsv(
  String fileName,
  List<String> header,
  Iterable<List<Object?>> rows,
) =>
    saveFile(encodeCsv(header, rows), fileName: fileName, mimeType: 'text/csv');
