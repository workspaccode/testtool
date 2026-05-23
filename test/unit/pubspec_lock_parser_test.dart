import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/scanners/sca_pubspec/pubspec_lock_parser.dart';

void main() {
  group('PubspecLockParser', () {
    test('parses hosted packages and ignores sdk', () {
      const yaml = '''
packages:
  http:
    dependency: "direct main"
    description:
      name: http
      url: "https://pub.dev"
    source: hosted
    version: "0.13.0"
  flutter:
    dependency: "direct main"
    description: flutter
    source: sdk
    version: "0.0.0"
sdks:
  dart: ">=3.0.0 <4.0.0"
''';
      final pkgs = PubspecLockParser.parseString(yaml);
      expect(pkgs.length, 2);
      final hosted = pkgs.where((p) => p.isHosted).toList();
      expect(hosted.length, 1);
      expect(hosted.first.name, 'http');
      expect(hosted.first.version, '0.13.0');
    });

    test('sorts packages alphabetically', () {
      const yaml = '''
packages:
  zebra:
    dependency: "direct main"
    description: { name: zebra, url: "https://pub.dev" }
    source: hosted
    version: "1.0.0"
  alpha:
    dependency: "direct main"
    description: { name: alpha, url: "https://pub.dev" }
    source: hosted
    version: "1.0.0"
''';
      final pkgs = PubspecLockParser.parseString(yaml);
      expect(pkgs.map((p) => p.name).toList(), ['alpha', 'zebra']);
    });

    test('empty lock returns empty list', () {
      const yaml = 'packages: {}';
      expect(PubspecLockParser.parseString(yaml), isEmpty);
    });
  });
}
