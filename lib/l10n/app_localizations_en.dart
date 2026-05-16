// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get homeTitle => 'Scan a Flutter project';

  @override
  String get homeSubtitle =>
      'Choose a scan target or drag & drop a file/folder below.';

  @override
  String get dropZoneLabel => 'Drop here';

  @override
  String get dropZoneHint => 'Drag & drop a folder, APK, IPA, or AAB file here';

  @override
  String get pickFolder => 'Pick folder';

  @override
  String get pickApk => 'Pick APK / IPA';

  @override
  String get pickGit => 'Git URL';

  @override
  String get pickDevice => 'Live device';
}
