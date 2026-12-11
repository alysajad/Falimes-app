import 'package:flutter/services.dart';

Future<String> saveCsv(String name, String csv) async {
  await Clipboard.setData(ClipboardData(text: csv));
  return 'CSV copied. Paste it into a spreadsheet or text file.';
}
