// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get homeTitle => 'فحص مشروع Flutter';

  @override
  String get homeSubtitle =>
      'اسحب مجلد المشروع، ملف APK/IPA، الصق رابط Git، أو وصّل جهازًا.';

  @override
  String get dropZoneLabel => 'أفلت هنا';

  @override
  String get dropZoneHint => 'مجلد، APK، IPA، أو AAB';

  @override
  String get pickFolder => 'اختر مجلد';

  @override
  String get pickApk => 'اختر APK / IPA';

  @override
  String get pickGit => 'رابط Git';

  @override
  String get pickDevice => 'جهاز متصل';
}
