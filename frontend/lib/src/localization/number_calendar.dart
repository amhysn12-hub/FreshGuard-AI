import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

Widget numberCalendar(BuildContext context, Widget? child) =>
    Localizations.override(
      context: context,
      delegates: const [_ArabicCalendar()],
      child: child!,
    );

class _ArabicCalendar extends LocalizationsDelegate<MaterialLocalizations> {
  const _ArabicCalendar();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';
  @override
  bool shouldReload(_ArabicCalendar old) => false;
  @override
  Future<MaterialLocalizations> load(Locale locale) {
    DateFormat format(String pattern) =>
        DateFormat(pattern, 'ar')..useNativeDigits = false;
    return SynchronousFuture(
      MaterialLocalizationAr(
        localeName: 'ar',
        fullYearFormat: format('yyyy'),
        compactDateFormat: format('dd/MM/yyyy'),
        shortDateFormat: format('d MMM yyyy'),
        mediumDateFormat: format('EEE، d MMM'),
        longDateFormat: format('d MMMM yyyy'),
        yearMonthFormat: format('MMMM yyyy'),
        shortMonthDayFormat: format('d MMM'),
        decimalFormat: NumberFormat.decimalPattern('en'),
        twoDigitZeroPaddedFormat: NumberFormat('00', 'en'),
      ),
    );
  }
}
