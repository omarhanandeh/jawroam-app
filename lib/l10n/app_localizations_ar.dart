// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'جوروم';

  @override
  String get currencyJod => 'د.أ';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'متبقي $count يوم على انتهاء الباقة',
      few: 'متبقي $count أيام على انتهاء الباقة',
      two: 'متبقي يومين على انتهاء الباقة',
      one: 'متبقي يوم واحد على انتهاء الباقة',
      zero: 'انتهت مدة الباقة',
    );
    return '$_temp0';
  }

  @override
  String get dataUnlimited => 'غير محدودة';
}
