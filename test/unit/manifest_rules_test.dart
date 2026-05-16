import 'package:flutter_test/flutter_test.dart';
import 'package:vibeyard/scanners/mast_apktool/manifest_rules.dart';

void main() {
  group('ManifestRules — apktool XML form', () {
    test('debuggable=true → high finding', () {
      const xml = '''
<application android:debuggable="true">
  <activity android:name=".Main"/>
</application>''';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-001'), true);
    });

    test('allowBackup=true → medium', () {
      const xml = '<application android:allowBackup="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-002'), true);
    });

    test('usesCleartextTraffic=true → medium', () {
      const xml = '<application android:usesCleartextTraffic="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-003'), true);
    });

    test('exported=true on activity → flagged', () {
      const xml = '<activity android:exported="true"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-004'), true);
    });

    test('no networkSecurityConfig → low info', () {
      const xml = '<application android:label="x"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-005'), true);
    });

    test('clean manifest with all hardening → only VBY-AND-005 absent if config present', () {
      const xml = '<application android:debuggable="false" '
          'android:allowBackup="false" '
          'android:usesCleartextTraffic="false" '
          'android:networkSecurityConfig="@xml/nsc"/>';
      final f = ManifestRules.check(xml, toolUsed: 'apktool');
      expect(f.any((x) => x.ruleId == 'VBY-AND-005'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-001'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-002'), false);
      expect(f.any((x) => x.ruleId == 'VBY-AND-003'), false);
    });
  });
}
