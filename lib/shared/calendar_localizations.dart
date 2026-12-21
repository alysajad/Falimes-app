import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/calendar.dart';
import '../data/models.dart';

/// Match the hostel's date format in Material's calendar headers and typed mode.
class HostelLocalizations extends DefaultMaterialLocalizations {
  const HostelLocalizations();
  @override
  String get dateHelpText => 'DD/MM/YYYY';
  @override
  String formatCompactDate(DateTime date) => dateLabel(dateInput(date));
  @override
  String formatShortDate(DateTime date) => formatCompactDate(date);
  @override
  String formatMediumDate(DateTime date) => formatCompactDate(date);
  @override
  String formatFullDate(DateTime date) => formatCompactDate(date);
  @override
  String formatShortMonthDay(DateTime date) => formatCompactDate(date);
  @override
  DateTime? parseCompactDate(String? inputString) {
    final d = parseDisplayDay(inputString);
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }
}

class HostelCalendarDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const HostelCalendarDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const HostelLocalizations());
  @override
  bool shouldReload(HostelCalendarDelegate old) => false;
}
