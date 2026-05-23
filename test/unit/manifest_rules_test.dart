import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/scanners/mast_apktool/manifest_rules.dart';

void main() {
  group('ManifestRules â€” apktool XML form', () {
    test('debuggable=true â†’ high finding', () {
      const xml = '''
<application android:debuggable="true">
  <activity android:name=".Main"/>
</application>''';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-001'), true);
    });

    test('allowBackup=true â†’ medium', () {
      const xml = '<application android:allowBackup="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-002'), true);
    });

    test('usesCleartextTraffic=true â†’ medium', () {
      const xml = '<application android:usesCleartextTraffic="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-003'), true);
    });

    test('exported=true on activity â†’ flagged', () {
      const xml = '<activity android:exported="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-004'), true);
    });

    test('no networkSecurityConfig â†’ low info', () {
      const xml = '<application android:label="x"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-005'), true);
    });

    test('clean manifest with all hardening â†’ only VBY-AND-005 absent if config present', () {
      const xml = '<application android:debuggable="false" '
          'android:allowBackup="false" '
          'android:usesCleartextTraffic="false" '
          'android:networkSecurityConfig="@xml/nsc" '
          'android:fullBackupContent="@xml/no_backup"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-005'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-001'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-002'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-003'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-008'), false);
    });

    test('exported provider â†’ VBY-AND-006 high', () {
      const xml = '<provider android:name=".P" android:exported="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-006'), true);
    });

    test('custom taskAffinity â†’ VBY-AND-007', () {
      const xml = '<activity android:taskAffinity="com.foo"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-007'), true);
    });

    test('protectionLevel=normal custom permission â†’ VBY-AND-009', () {
      const xml = '<permission android:name="X" android:protectionLevel="normal"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-009'), true);
    });

    test('dangerous permissions â†’ VBY-AND-010', () {
      const xml =
          '<uses-permission android:name="android.permission.READ_SMS"/>'
          '<uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-010'), true);
    });
  });
}
