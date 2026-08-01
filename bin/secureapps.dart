import 'dart:convert';
import 'dart:io';

import 'package:secureapps/core/di.dart';
import 'package:secureapps/domain/models/scan_target.dart';
import 'package:secureapps/domain/models/vulnerability.dart';
import 'package:secureapps/orchestrator/scan_orchestrator.dart';
import 'package:secureapps/reporting/exporters/html_exporter.dart';
import 'package:secureapps/reporting/exporters/json_exporter.dart';
import 'package:secureapps/reporting/exporters/pdf_exporter.dart';
import 'package:secureapps/reporting/exporters/sarif_exporter.dart';
import 'package:secureapps/cli/cli_agent.dart';

void main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    _printHelp();
    return;
  }

  // CI/CD Scan Mode: e.g. dart run bin/secureapps.dart scan --target=. --fail-below=70 --format=sarif --out=results.sarif
  if (args.isNotEmpty && (args.first == 'scan' || args.any((a) => a.startsWith('--fail-below')))) {
    await _runCiScan(args);
    return;
  }

  final agent = CliAgent();
  try {
    await agent.initialize();

    if (args.isNotEmpty) {
      await agent.askOnce(args.join(' '));
    } else {
      await agent.interactive();
    }
  } finally {
    agent.dispose();
  }
}

void _printHelp() {
  // ignore: avoid_print
  print('''
SecureApps CLI — Local Security Scanner & AI Assistant

Usage:
  dart run bin/secureapps.dart scan [options]         Run CI/CD automated scan
  dart run bin/secureapps.dart                         Start interactive AI chat
  dart run bin/secureapps.dart <query>                 Ask single query
  dart run bin/secureapps.dart --help                  Show help

CI/CD Scan Options:
  --target=<path>        Path to Flutter project root (default: .)
  --fail-below=<score>   Exit code 1 if Security Score is below threshold (0-100)
  --format=<format>      Export format: json | html | sarif | pdf (default: none)
  --out=<path>           Output file path for exported report

Examples:
  dart run bin/secureapps.dart scan --target=. --fail-below=70
  dart run bin/secureapps.dart scan --target=. --format=sarif --out=results.sarif
  dart run bin/secureapps.dart scan --target=. --format=html --out=report.html
''');
}

Future<void> _runCiScan(List<String> args) async {
  // ignore: avoid_print
  print('[secureapps-ci] Initializing scanners...');
  await configureDependencies();

  String targetPath = '.';
  int failThreshold = 0;
  String? format;
  String? outPath;

  for (final arg in args) {
    if (arg.startsWith('--target=')) {
      targetPath = arg.substring('--target='.length);
    } else if (arg.startsWith('--fail-below=')) {
      failThreshold = int.tryParse(arg.substring('--fail-below='.length)) ?? 0;
    } else if (arg.startsWith('--format=')) {
      format = arg.substring('--format='.length).toLowerCase();
    } else if (arg.startsWith('--out=')) {
      outPath = arg.substring('--out='.length);
    }
  }

  final targetDir = Directory(targetPath);
  if (!targetDir.existsSync()) {
    stderr.writeln('[secureapps-ci] Error: Target path "$targetPath" does not exist.');
    exit(1);
  }

  final target = SourceDirTarget(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    created: DateTime.now(),
    absolutePath: targetDir.absolute.path,
  );

  final orchestrator = getIt<ScanOrchestrator>();

  // ignore: avoid_print
  print('[secureapps-ci] Scanning ${targetDir.absolute.path}...');
  final result = await orchestrator.run(target);

  final c = result.counts;
  final penalty = (c.critical * 25 + c.high * 15 + c.medium * 5 + c.low * 2);
  final score = (100 - penalty).clamp(0, 100);

  final scaCount = result.findings.where((f) => f.category == ScanCategory.sca).length;
  final sastCount = result.findings.where((f) => f.category == ScanCategory.sast).length;
  final mastCount = result.findings.where((f) => f.category == ScanCategory.mast).length;

  // Export report file if --format and --out are specified
  if (format != null && outPath != null) {
    final outFile = File(outPath);
    // ignore: avoid_print
    print('[secureapps-ci] Exporting report as $format to ${outFile.path}...');
    switch (format) {
      case 'json':
        await outFile.writeAsString(jsonEncode(JsonExporter.export(result)));
      case 'html':
        await outFile.writeAsString(HtmlExporter.export(result));
      case 'sarif':
        await outFile.writeAsString(jsonEncode(SarifExporter.export(result)));
      case 'pdf':
        final pdfBytes = await PdfReportExporter.generate(result);
        await outFile.writeAsBytes(pdfBytes);
      default:
        stderr.writeln('[secureapps-ci] Warning: Unsupported export format "$format". Supported: json, html, sarif, pdf');
    }
  }

  // ignore: avoid_print
  print('''
====================================================
               SECUREAPPS SCAN REPORT               
====================================================
Target: ${targetDir.absolute.path}
Run ID: ${result.runId}

UNIFIED SECURITY SCORE: $score / 100 [${score >= 80 ? 'SECURE' : score >= 50 ? 'WARNING' : 'CRITICAL'}]

Breakdown:
  Critical: ${c.critical}
  High:     ${c.high}
  Medium:   ${c.medium}
  Low:      ${c.low}
  Info:     ${c.info}

Category Findings:
  SCA (Dependencies & Licenses): $scaCount
  SAST (Source Code Security):  $sastCount
  MAST (Mobile App & Manifest): $mastCount
====================================================
''');

  if (failThreshold > 0 && score < failThreshold) {
    stderr.writeln('[secureapps-ci] FAILED: Security score ($score) is below threshold ($failThreshold).');
    exit(1);
  } else {
    // ignore: avoid_print
    print('[secureapps-ci] PASSED: Security scan completed successfully.');
    exit(0);
  }
}
