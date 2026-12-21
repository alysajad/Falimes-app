import '../data/models.dart';
import 'csv_export_stub.dart'
    if (dart.library.js_interop) 'csv_export_web.dart'
    as platform;

String csvCell(Object? value) {
  var text = value?.toString() ?? '';
  if (RegExp(r'^[\s]*[=+@\-\t\r]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}

String toCsv(List<JsonRow> rows) {
  if (rows.isEmpty) return '';
  final columns = rows
      .expand((r) => r.keys)
      .where((k) => k != 'property_id')
      .toSet()
      .toList();
  return '\uFEFF${[columns.map(csvCell).join(','), ...rows.map((r) => columns.map((k) => csvCell(displayField(k, r[k]))).join(','))].join('\r\n')}';
}

Future<String> exportCsv(String name, List<JsonRow> rows) =>
    platform.saveCsv(name, toCsv(rows));
