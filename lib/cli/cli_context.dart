import 'dart:io';

class CliContext {
  static String gather() {
    final buf = StringBuffer();
    final dir = Directory.current;

    buf.writeln('Project: ${dir.path}');

    // Package name
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync()) {
      final content = pubspec.readAsStringSync();
      final nameMatch = RegExp(r'^name:\s*(.+)$', multiLine: true).firstMatch(content);
      if (nameMatch != null) buf.writeln('Package: ${nameMatch.group(1)}');

      final sdkMatch = RegExp(r'^sdk:\s*(\^.+)$', multiLine: true).firstMatch(content);
      if (sdkMatch != null) buf.writeln('SDK: ${sdkMatch.group(1)}');
    }

    // Dependencies
    final lock = File('${dir.path}/pubspec.lock');
    if (lock.existsSync()) {
      final content = lock.readAsStringSync();
      final deps = RegExp(r'^\s{2}(\w[\w-]*):', multiLine: true).allMatches(content);
      final count = deps.length;
      if (count > 0) buf.writeln('Dependencies: $count packages');
    }

    // Source files
    final libDir = Directory('${dir.path}/lib');
    if (libDir.existsSync()) {
      final files = libDir.listSync(recursive: true).whereType<File>().toList();
      buf.writeln('Source files: ${files.length}');

      // Dart/Flutter files
      final dartFiles = files.where((f) => f.path.endsWith('.dart')).toList();
      buf.writeln('Dart files: ${dartFiles.length}');
    }

    // Git
    final gitDir = Directory('${dir.path}/.git');
    if (gitDir.existsSync()) {
      try {
        final result = Process.runSync('git', ['log', '--oneline', '-5'],
            workingDirectory: dir.path);
        if (result.exitCode == 0) {
          buf.writeln('Recent commits:');
          for (final line in (result.stdout as String).split('\n').where((l) => l.isNotEmpty)) {
            buf.writeln('  $line');
          }
        }
      } catch (_) {}
    }

    // Test files
    final testDir = Directory('${dir.path}/test');
    if (testDir.existsSync()) {
      final testFiles = testDir.listSync(recursive: true).whereType<File>().toList();
      final dartTests = testFiles.where((f) => f.path.endsWith('.dart')).toList();
      buf.writeln('Test files: ${dartTests.length}');

      // Count test cases
      int tests = 0;
      for (final f in dartTests) {
        tests += RegExp(r"(?:test|group)\s*\(").allMatches(f.readAsStringSync()).length;
      }
      if (tests > 0) buf.writeln('Test cases: ~$tests');
    }

    return buf.toString().trim();
  }
}
