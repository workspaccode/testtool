import 'dart:async';
import 'dart:io';

import 'package:glob/glob.dart';
import 'package:glob/list_local_fs.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';

/// Maps Android permission names to the Dart/Flutter API families that
/// typically require them. If a permission is declared but none of the
/// corresponding API families appear in Dart source, the permission is
/// likely unnecessary and widens the attack surface.
const _permissionApiMap = <String, List<String>>{
  'CAMERA': ['camera', 'CameraController', 'ImagePicker', 'CameraPlatform'],
  'ACCESS_FINE_LOCATION': [
    'geolocator',
    'location',
    'Geolocator',
    'Location()',
    'getCurrentPosition',
    'getLastKnownPosition',
  ],
  'ACCESS_COARSE_LOCATION': [
    'geolocator',
    'location',
    'Geolocator',
    'Location()',
  ],
  'RECORD_AUDIO': [
    'microphone',
    'AudioRecorder',
    'Record',
    'FlutterSoundRecorder',
    'audio_session',
  ],
  'READ_CONTACTS': ['contacts_service', 'ContactsService', 'FlutterContacts'],
  'WRITE_CONTACTS': ['contacts_service', 'ContactsService', 'FlutterContacts'],
  'READ_CALENDAR': ['device_calendar', 'DeviceCalendar'],
  'WRITE_CALENDAR': ['device_calendar', 'DeviceCalendar'],
  'READ_PHONE_STATE': ['telephony', 'TelephonyInfo'],
  'CALL_PHONE': ['url_launcher', 'launchUrl', 'tel:'],
  'SEND_SMS': ['sms', 'sendSMS', 'flutter_sms'],
  'READ_SMS': ['sms', 'SmsQuery', 'telephony'],
  'RECEIVE_SMS': ['sms', 'SmsReceiver', 'telephony'],
  'BLUETOOTH': ['flutter_blue', 'FlutterBluePlus', 'flutter_reactive_ble'],
  'BLUETOOTH_ADMIN': ['flutter_blue', 'FlutterBluePlus', 'flutter_reactive_ble'],
  'BLUETOOTH_CONNECT': ['flutter_blue', 'FlutterBluePlus', 'flutter_reactive_ble'],
  'BLUETOOTH_SCAN': ['flutter_blue', 'FlutterBluePlus', 'flutter_reactive_ble'],
  'ACCESS_WIFI_STATE': ['wifi_info_flutter', 'connectivity_plus', 'NetworkInfo'],
  'BODY_SENSORS': ['health', 'HealthFactory', 'sensors_plus'],
  'ACTIVITY_RECOGNITION': ['activity_recognition', 'pedometer'],
  'READ_EXTERNAL_STORAGE': [
    'file_picker',
    'image_picker',
    'FilePicker',
    'ImagePicker',
    'path_provider',
  ],
  'WRITE_EXTERNAL_STORAGE': [
    'file_picker',
    'path_provider',
    'getExternalStorageDirectory',
  ],
  'REQUEST_INSTALL_PACKAGES': ['install_plugin', 'InstallPlugin'],
  'SYSTEM_ALERT_WINDOW': ['overlay', 'SystemWindowOverlay'],
  'VIBRATE': ['vibration', 'HapticFeedback'],
  'USE_BIOMETRIC': [
    'local_auth',
    'LocalAuthentication',
    'BiometricPrompt',
  ],
  'USE_FINGERPRINT': ['local_auth', 'LocalAuthentication'],
};

class PermissionCrossRefScanner implements Scanner {
  static const _name = 'mast_permission_crossref';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'MAST — Permission cross-reference',
        category: ScanCategory.mast,
        supportedTargets: {TargetKind.sourceDir},
        estimatedDuration: Duration(seconds: 6),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async =>
      const AvailabilityCheck(available: true);

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    try {
      final root = (ctx.target as SourceDirTarget).absolutePath;

      // 1. Read AndroidManifest.xml
      yield ScanProgress(0.05, phase: 'Reading AndroidManifest.xml');
      final manifestPath = p.join(root, 'android', 'app', 'src', 'main', 'AndroidManifest.xml');
      if (!await File(manifestPath).exists()) {
        yield const ScanLog('No AndroidManifest.xml — skipping permission cross-ref',
            level: LogLevel.warn);
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.skipped,
          duration: DateTime.now().difference(started),
          errorMessage: 'AndroidManifest.xml missing',
        ));
        return;
      }

      final manifestContent = await File(manifestPath).readAsString();

      // 2. Extract declared permissions
      final declaredPerms = _extractPermissions(manifestContent);
      yield ScanLog('Found ${declaredPerms.length} declared permissions');

      if (declaredPerms.isEmpty) {
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.success,
          duration: DateTime.now().difference(started),
        ));
        return;
      }

      // 3. Collect all Dart source code
      yield ScanProgress(0.2, phase: 'Reading Dart source files');
      final dartSource = await _collectDartSource(root);
      yield ScanLog('Collected ${dartSource.length} chars from lib/ Dart files');
      yield ScanProgress(0.5, phase: 'Cross-referencing permissions');

      // 4. Check each permission against Dart source
      var count = 0;
      for (final perm in declaredPerms) {
        final shortName = perm.replaceAll('android.permission.', '');
        final apis = _permissionApiMap[shortName];

        if (apis == null) continue; // We don't track this permission

        final used = apis.any((api) => dartSource.contains(api));
        if (!used) {
          count++;
          yield ScanFinding(Vulnerability(
            id: 'PERM-UNUSED::$shortName',
            ruleId: 'VBY-PERM-001',
            severity: Severity.medium,
            category: ScanCategory.mast,
            scannerName: _name,
            title: 'Unused permission: $shortName',
            description:
                'The permission `$perm` is declared in AndroidManifest.xml but '
                'no corresponding Flutter/Dart API usage was found in lib/. '
                'Unnecessary permissions widen the attack surface and may '
                'trigger Play Store policy warnings.',
            remediation:
                'Remove `<uses-permission android:name="$perm"/>` from '
                'AndroidManifest.xml unless it is used by native Java/Kotlin '
                'code or a plugin that doesn\'t appear in Dart source.',
            references: [
              'https://developer.android.com/guide/topics/permissions/overview',
              'https://owasp.org/www-project-mobile-top-10/2023-risks/m1-improper-credential-usage',
            ],
            cweId: 'CWE-250',
            location: Location(
              filePath: 'android/app/src/main/AndroidManifest.xml',
            ),
            detectedAt: DateTime.now(),
          ));
        }
      }

      // 5. Also check for iOS Info.plist permission strings
      yield ScanProgress(0.8, phase: 'Checking Info.plist');
      final plistPath = p.join(root, 'ios', 'Runner', 'Info.plist');
      if (await File(plistPath).exists()) {
        final plistContent = await File(plistPath).readAsString();
        final iosFindings = _checkInfoPlist(plistContent, dartSource);
        for (final f in iosFindings) {
          count++;
          yield ScanFinding(f);
        }
      }

      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.success,
        duration: DateTime.now().difference(started),
        findingsCount: count,
      ));
    } catch (e, st) {
      yield ScanFailed(e, st);
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.failed,
        duration: DateTime.now().difference(started),
        errorMessage: e.toString(),
      ));
    }
  }

  /// Extract permission names from AndroidManifest.xml.
  Set<String> _extractPermissions(String manifest) {
    final re = RegExp(r'<uses-permission\s[^>]*android:name\s*=\s*"([^"]+)"');
    return re.allMatches(manifest).map((m) => m.group(1)!).toSet();
  }

  /// Read all Dart source from lib/ into a single string for searching.
  Future<String> _collectDartSource(String root) async {
    final libDir = Directory(p.join(root, 'lib'));
    if (!await libDir.exists()) return '';

    final buffer = StringBuffer();
    final glob = Glob('**.dart');
    for (final entity in glob.listSync(root: libDir.path)) {
      if (entity is File) {
        try {
          buffer.writeln(await (entity as File).readAsString());
        } catch (_) {}
      }
    }
    return buffer.toString();
  }

  /// Check Info.plist for missing usage description strings.
  List<Vulnerability> _checkInfoPlist(String plist, String dartSource) {
    final findings = <Vulnerability>[];

    const plistChecks = <String, ({String desc, String api})>{
      'NSCameraUsageDescription': (
        desc: 'Camera usage description',
        api: 'camera',
      ),
      'NSMicrophoneUsageDescription': (
        desc: 'Microphone usage description',
        api: 'audio',
      ),
      'NSLocationWhenInUseUsageDescription': (
        desc: 'Location when-in-use description',
        api: 'location',
      ),
      'NSLocationAlwaysUsageDescription': (
        desc: 'Location always description',
        api: 'location',
      ),
      'NSPhotoLibraryUsageDescription': (
        desc: 'Photo library usage description',
        api: 'image_picker',
      ),
      'NSContactsUsageDescription': (
        desc: 'Contacts usage description',
        api: 'contacts',
      ),
      'NSCalendarsUsageDescription': (
        desc: 'Calendars usage description',
        api: 'calendar',
      ),
      'NSFaceIDUsageDescription': (
        desc: 'Face ID usage description',
        api: 'local_auth',
      ),
    };

    for (final entry in plistChecks.entries) {
      final key = entry.key;
      final check = entry.value;

      if (plist.contains(key)) {
        // Permission declared — check if the value is empty or generic
        final valueRe = RegExp('<key>$key</key>\\s*<string>([^<]*)</string>');
        final match = valueRe.firstMatch(plist);
        if (match != null) {
          final value = match.group(1)?.trim() ?? '';
          if (value.isEmpty || value.length < 10) {
            findings.add(Vulnerability(
              id: 'PLIST-EMPTY::$key',
              ruleId: 'VBY-PERM-002',
              severity: Severity.low,
              category: ScanCategory.mast,
              scannerName: _name,
              title: 'Weak ${check.desc} in Info.plist',
              description:
                  'The `$key` value is empty or too short ("$value"). '
                  'Apple requires meaningful descriptions explaining why '
                  'the permission is needed. Apps with generic descriptions '
                  'get rejected during App Store review.',
              remediation:
                  'Provide a user-friendly explanation like "We need access '
                  'to your camera to scan QR codes for secure login."',
              references: [
                'https://developer.apple.com/documentation/uikit/protecting_the_user_s_privacy',
              ],
              location: Location(filePath: 'ios/Runner/Info.plist'),
              detectedAt: DateTime.now(),
            ));
          }
        }
      }
    }

    return findings;
  }
}
