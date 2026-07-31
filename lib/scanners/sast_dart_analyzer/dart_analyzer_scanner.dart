import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:glob/glob.dart';
import 'package:glob/list_local_fs.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import 'rule_base.dart';
import 'rules/backend_url_security.dart';
import 'rules/bluetooth_security.dart';
import 'rules/command_injection.dart';
import 'rules/debug_logging.dart';
import 'rules/env_secret.dart';
import 'rules/hardcoded_secrets.dart';
import 'rules/insecure_http.dart';
import 'rules/insecure_random.dart';
import 'rules/insecure_storage.dart';
import 'rules/missing_cert_pinning.dart';
import 'rules/missing_const.dart';
import 'rules/path_traversal.dart';
import 'rules/bad_certificate_bypass.dart';
import 'rules/obfuscation_check.dart';
import 'rules/rasp_audit.dart';
import 'rules/screen_privacy.dart';
import 'rules/sql_injection.dart';
import 'rules/state_management_misuse.dart';
import 'rules/trust_all_certs.dart';
import 'rules/unsafe_deeplink.dart';
import 'rules/weak_crypto.dart';
import 'rules/webview_javascript.dart';
import 'rules/widget_duplication.dart';
import 'rules/wifi_security.dart';
import 'rules/bloc_emit.dart';
import 'rules/bloc_close.dart';
import 'rules/bloc_builder_missing_bloc.dart';
import 'rules/bloc_empty_listener.dart';
import 'rules/bloc_consumer_guard.dart';
import 'rules/prefer_consumer_widget.dart';
import 'rules/prefer_context_select.dart';
import 'rules/cross_file_widget_duplication.dart';
import 'rules/prefer_listview_separated.dart';

class DartAnalyzerScanner implements Scanner {
  DartAnalyzerScanner({List<DartLintRule>? rules})
      : _rules = rules ??
            <DartLintRule>[
              HardcodedSecretsRule(),
              InsecureHttpRule(),
              WebViewJavaScriptRule(),
              InsecureRandomRule(),
              SqlInjectionRule(),
              CommandInjectionRule(),
              PathTraversalRule(),
              WeakCryptoRule(),
              TrustAllCertsRule(),
              UnsafeDeepLinkRule(),
              InsecureStorageRule(),
              MissingCertPinningRule(),
              BluetoothSecurityRule(),
              WifiSecurityRule(),
              BackendUrlSecurityRule(),
              MissingConstRule(),
              WidgetDuplicationRule(),
              StateManagementMisuseRule(),
              DebugLoggingRule(),
              EnvSecretRule(),
              RaspAuditRule(),
              ScreenPrivacyRule(),
              ObfuscationCheckRule(),
              BadCertificateBypassRule(),
              BlocEmitRule(),
              BlocCloseRule(),
              BlocBuilderMissingBlocRule(),
              BlocEmptyListenerRule(),
              BlocConsumerGuardRule(),
              PreferConsumerWidgetRule(),
              PreferContextSelectRule(),
              CrossFileWidgetDuplicationRule(),
              PreferListViewSeparatedRule(),
            ];

  final List<DartLintRule> _rules;
  static const _name = 'sast_dart_analyzer';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'SAST — Dart analyzer (built-in rules)',
        category: ScanCategory.sast,
        supportedTargets: {TargetKind.sourceDir},
        estimatedDuration: Duration(seconds: 10),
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
      yield ScanProgress(0.05, phase: 'Enumerating Dart files');

      final dartFiles = _findDartFiles(root);
      yield ScanLog('Found ${dartFiles.length} Dart files');

      var count = 0;
      for (var i = 0; i < dartFiles.length; i++) {
        final file = dartFiles[i];
        try {
          String source;
          try {
            source = await File(file).readAsString();
          } on FormatException {
            // Fall back to latin1 for files that aren't valid UTF-8.
            source = await File(file).readAsString(encoding: latin1);
          }
          final result = parseString(content: source, throwIfDiagnostics: false);
          final unit = result.unit;
          final lineInfo = LineInfo.fromSource(source);
          final sink = RuleSink();
          for (final rule in _rules) {
            try {
              rule.check(unit, lineInfo, file, source, sink);
            } catch (e) {
              yield ScanLog('Rule ${rule.id} failed on $file: $e', level: LogLevel.warn);
            }
          }
          for (final f in sink.findings) {
            count++;
            yield ScanFinding(_toVulnerability(f, root));
          }
        } catch (e) {
          yield ScanLog('Parse failed for $file: $e', level: LogLevel.warn);
        }
        if (i % 10 == 0 || i == dartFiles.length - 1) {
          yield ScanProgress(0.05 + 0.95 * ((i + 1) / dartFiles.length),
              phase: 'Analyzed ${p.basename(file)}');
        }
      }

      // After processing all files, run finalization checks for cross-file rules
      final globalSink = RuleSink();
      for (final rule in _rules) {
        try {
          rule.finalize(globalSink);
        } catch (e) {
          yield ScanLog('Rule ${rule.id} finalize failed: $e', level: LogLevel.warn);
        }
      }
      for (final f in globalSink.findings) {
        count++;
        yield ScanFinding(_toVulnerability(f, root));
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

  List<String> _findDartFiles(String root) {
    final libDir = Directory(p.join(root, 'lib'));
    if (!libDir.existsSync()) return const [];
    final glob = Glob('**.dart');
    return glob
        .listSync(root: libDir.path)
        .whereType<File>()
        .map((f) => f.path)
        .where((path) =>
            !path.endsWith('.g.dart') &&
            !path.endsWith('.freezed.dart') &&
            !path.endsWith('.config.dart') &&
            !path.endsWith('.gen.dart') &&
            !path.endsWith('.gm.dart') &&
            !path.endsWith('.mocks.dart'))
        .toList()
      ..sort();
  }

  Vulnerability _toVulnerability(RuleFinding f, String root) {
    final rel = p.relative(f.filePath, from: root);
    return Vulnerability(
      id: '${f.ruleId}::$rel:${f.startLine}:${f.startColumn}',
      ruleId: f.ruleId,
      severity: f.severity,
      category: ScanCategory.sast,
      scannerName: _name,
      title: f.title,
      description: f.description,
      remediation: f.remediation,
      references: f.references,
      cweId: f.cweId,
      location: Location(
        filePath: rel,
        startLine: f.startLine,
        endLine: f.endLine,
        startColumn: f.startColumn,
        endColumn: f.endColumn,
      ),
      evidence: f.snippet != null ? Evidence(snippet: f.snippet) : null,
      detectedAt: DateTime.now(),
    );
  }
}

