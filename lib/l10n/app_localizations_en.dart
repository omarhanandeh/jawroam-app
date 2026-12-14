// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Jawroam';

  @override
  String get currencyJod => 'JOD';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left on your plan',
      one: '1 day left on your plan',
      zero: 'Plan expired',
    );
    return '$_temp0';
  }

  @override
  String get dataUnlimited => 'Unlimited';
}
