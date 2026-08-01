import 'dart:convert';
import 'dart:io';

import 'package:secureapps/core/di.dart';
import 'package:secureapps/data/osv/osv_client.dart';
import 'package:secureapps/domain/models/scan_target.dart';
import 'package:secureapps/domain/models/vulnerability.dart';
import 'package:secureapps/domain/ports/scanner.dart';
import 'package:secureapps/orchestrator/scan_orchestrator.dart';
import 'package:secureapps/scanners/host_audit/host_audit_scanner.dart';

/// Secureapps MCP Server — JSON-RPC 2.0 over stdio.
///
/// Tools:
///   1. run_scan           — Full project scan
///   2. list_findings      — Filter & paginate findings from last scan
///   3. explain_issue      — Deep explanation of a rule ID
///   4. suggest_fix        — Code-level fix suggestion for a finding
///   5. check_dependency   — Check a single package for CVEs
///   6. check_host         — Audit the dev machine

// ---------- Global state ----------
Map<String, dynamic>? _lastScanResult;
List<Map<String, dynamic>> _lastFindings = [];

void main() async {
  stderr.writeln('[secureapps-mcp] Starting MCP Server v0.2.0');
  await configureDependencies();

  final orchestrator = getIt<ScanOrchestrator>();

  stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) async {
    if (line.trim().isEmpty) return;
    try {
      final req = jsonDecode(line) as Map<String, dynamic>;
      final method = req['method'] as String?;
      final id = req['id'];
      final params = req['params'] as Map<String, dynamic>? ?? {};

      switch (method) {
        case 'initialize':
          _respond(id, {
            'protocolVersion': '2024-11-05',
            'capabilities': {'tools': {}, 'resources': {}},
            'serverInfo': {
              'name': 'secureapps-mcp-server',
              'version': '0.2.0',
            },
          });

        case 'notifications/initialized':
          break; // no response needed

        case 'tools/list':
          _respond(id, {'tools': _toolDefinitions});

        case 'tools/call':
          await _dispatchTool(id, params, orchestrator);

        default:
          if (id != null) _error(id, -32601, 'Method not found: $method');
      }
    } catch (e, st) {
      stderr.writeln('[secureapps-mcp] Error: $e\n$st');
    }
  });
}

// ---------- Tool definitions ----------

final _toolDefinitions = [
  {
    'name': 'run_scan',
    'description':
        'Run a full security scan on a Flutter/Dart project. Runs all '
        'available scanners (SAST, SCA, MAST, host audit, UI/UX, license). '
        'Returns severity counts and all findings.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'path': {
          'type': 'string',
          'description': 'Absolute path to the Flutter project root.',
        },
      },
      'required': ['path'],
    },
  },
  {
    'name': 'list_findings',
    'description':
        'List findings from the last scan, with optional filters. '
        'Use after run_scan to explore results.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'severity': {
          'type': 'string',
          'description': 'Filter by severity: critical, high, medium, low, info.',
        },
        'category': {
          'type': 'string',
          'description': 'Filter by category: sca, sast, mast, uiux, runtime, host.',
        },
        'search': {
          'type': 'string',
          'description': 'Search string to match in title or description.',
        },
        'limit': {
          'type': 'integer',
          'description': 'Max findings to return (default 20).',
        },
        'offset': {
          'type': 'integer',
          'description': 'Pagination offset (default 0).',
        },
      },
    },
  },
  {
    'name': 'explain_issue',
    'description':
        'Get a detailed security explanation for a rule ID (e.g. VBY-AND-001, '
        'VBY-SEC-001, VBY-LIC-002). Returns the rule purpose, threat model, '
        'CWE mapping, and references.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'ruleId': {
          'type': 'string',
          'description': 'The rule ID to explain.',
        },
      },
      'required': ['ruleId'],
    },
  },
  {
    'name': 'suggest_fix',
    'description':
        'Given a finding ID from a scan, generate a concrete fix suggestion '
        'with code diff when applicable.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'findingId': {
          'type': 'string',
          'description': 'The finding ID from run_scan results.',
        },
      },
      'required': ['findingId'],
    },
  },
  {
    'name': 'check_dependency',
    'description':
        'Check a single pub.dev package for known vulnerabilities via OSV.dev. '
        'Useful for quick checks before adding a dependency.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'package': {
          'type': 'string',
          'description': 'Package name (e.g. "http", "dio").',
        },
        'version': {
          'type': 'string',
          'description': 'Package version to check (e.g. "1.2.3").',
        },
      },
      'required': ['package', 'version'],
    },
  },
  {
    'name': 'check_host',
    'description':
        'Audit the local development machine for security issues: Flutter SDK '
        'version, Dart SDK, ADB WiFi, environment variables leaking secrets.',
    'inputSchema': {
      'type': 'object',
      'properties': {},
    },
  },
];

// ---------- Tool dispatch ----------

Future<void> _dispatchTool(
  dynamic id,
  Map<String, dynamic> params,
  ScanOrchestrator orchestrator,
) async {
  final toolName = params['name'] as String?;
  final args = params['arguments'] as Map<String, dynamic>? ?? {};

  switch (toolName) {
    case 'run_scan':
      await _handleRunScan(id, args, orchestrator);
    case 'list_findings':
      _handleListFindings(id, args);
    case 'explain_issue':
      _handleExplainIssue(id, args);
    case 'suggest_fix':
      _handleSuggestFix(id, args);
    case 'check_dependency':
      await _handleCheckDependency(id, args);
    case 'check_host':
      await _handleCheckHost(id);
    default:
      _error(id, -32601, 'Tool not found: $toolName');
  }
}

// ---------- Tool handlers ----------

Future<void> _handleRunScan(
  dynamic id,
  Map<String, dynamic> args,
  ScanOrchestrator orchestrator,
) async {
  final path = args['path'] as String?;
  if (path == null || path.isEmpty) {
    _error(id, -32602, 'Missing required argument: path');
    return;
  }

  try {
    final target = SourceDirTarget(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      created: DateTime.now(),
      absolutePath: path,
    );
    final result = await orchestrator.run(target);

    _lastFindings = result.findings.map(_serializeFinding).toList();
    _lastScanResult = {
      'runId': result.runId,
      'totalFindings': result.findings.length,
      'counts': {
        'critical': result.counts.critical,
        'high': result.counts.high,
        'medium': result.counts.medium,
        'low': result.counts.low,
        'info': result.counts.info,
      },
      'scanners': result.outcomes
          .map((o) => {
                'name': o.scannerName,
                'status': o.status.name,
                'findings': o.findingsCount,
                'duration': '${o.duration.inMilliseconds}ms',
                if (o.errorMessage != null) 'error': o.errorMessage,
              })
          .toList(),
      'summary':
          '${result.counts.critical} critical, ${result.counts.high} high, '
          '${result.counts.medium} medium, ${result.counts.low} low, '
          '${result.counts.info} info — across ${result.outcomes.length} scanners.',
    };

    _text(id, jsonEncode(_lastScanResult));
  } catch (e) {
    _error(id, -32000, 'Scan failed: $e');
  }
}

void _handleListFindings(dynamic id, Map<String, dynamic> args) {
  if (_lastFindings.isEmpty) {
    _text(id, jsonEncode({
      'error': 'No scan results available. Run run_scan first.',
      'findings': [],
    }));
    return;
  }

  var results = List<Map<String, dynamic>>.from(_lastFindings);

  // Apply filters
  final severity = args['severity'] as String?;
  if (severity != null) {
    results = results.where((f) => f['severity'] == severity).toList();
  }

  final category = args['category'] as String?;
  if (category != null) {
    results = results.where((f) => f['category'] == category).toList();
  }

  final search = args['search'] as String?;
  if (search != null && search.isNotEmpty) {
    final q = search.toLowerCase();
    results = results.where((f) {
      final title = (f['title'] as String? ?? '').toLowerCase();
      final desc = (f['description'] as String? ?? '').toLowerCase();
      return title.contains(q) || desc.contains(q);
    }).toList();
  }

  final offset = (args['offset'] as int?) ?? 0;
  final limit = (args['limit'] as int?) ?? 20;
  final total = results.length;
  results = results.skip(offset).take(limit).toList();

  _text(id, jsonEncode({
    'total': total,
    'offset': offset,
    'limit': limit,
    'returned': results.length,
    'findings': results,
  }));
}

void _handleExplainIssue(dynamic id, Map<String, dynamic> args) {
  final ruleId = args['ruleId'] as String?;
  if (ruleId == null || ruleId.isEmpty) {
    _error(id, -32602, 'Missing required argument: ruleId');
    return;
  }

  final explanation = _ruleExplanations[ruleId];
  if (explanation != null) {
    _text(id, jsonEncode(explanation));
  } else {
    // Check if we have a finding with this rule from last scan
    final match = _lastFindings.where((f) => f['ruleId'] == ruleId).toList();
    if (match.isNotEmpty) {
      _text(id, jsonEncode({
        'ruleId': ruleId,
        'title': match.first['title'],
        'description': match.first['description'],
        'remediation': match.first['remediation'],
        'severity': match.first['severity'],
        'category': match.first['category'],
        'note': 'This explanation is derived from the last scan finding. '
            'No curated explanation is available for this rule ID yet.',
      }));
    } else {
      _text(id, jsonEncode({
        'ruleId': ruleId,
        'explanation': 'No curated explanation available for rule "$ruleId". '
            'Try running a scan first so findings can be used as context.',
      }));
    }
  }
}

void _handleSuggestFix(dynamic id, Map<String, dynamic> args) {
  final findingId = args['findingId'] as String?;
  if (findingId == null || findingId.isEmpty) {
    _error(id, -32602, 'Missing required argument: findingId');
    return;
  }

  final match = _lastFindings.where((f) => f['id'] == findingId).toList();
  if (match.isEmpty) {
    _text(id, jsonEncode({
      'error': 'Finding "$findingId" not found in last scan results.',
      'hint': 'Run list_findings to see available finding IDs.',
    }));
    return;
  }

  final finding = match.first;
  final ruleId = finding['ruleId'] as String? ?? '';
  final fix = _generateFix(ruleId, finding);

  _text(id, jsonEncode({
    'findingId': findingId,
    'ruleId': ruleId,
    'file': finding['file'],
    'line': finding['line'],
    'suggestion': fix,
  }));
}

Future<void> _handleCheckDependency(dynamic id, Map<String, dynamic> args) async {
  final pkg = args['package'] as String?;
  final version = args['version'] as String?;
  if (pkg == null || version == null) {
    _error(id, -32602, 'Missing required arguments: package and version');
    return;
  }

  try {
    final osv = getIt<OsvClient>();
    final vulns = await osv.queryPackage(pkg, version);

    if (vulns.isEmpty) {
      _text(id, jsonEncode({
        'package': pkg,
        'version': version,
        'status': 'clean',
        'message': 'No known vulnerabilities found for $pkg@$version.',
        'vulnerabilities': [],
      }));
    } else {
      _text(id, jsonEncode({
        'package': pkg,
        'version': version,
        'status': 'vulnerable',
        'count': vulns.length,
        'vulnerabilities': vulns.map((v) => {
          'id': v.id,
          'summary': v.summary,
          'severity': v.severity.name,
          'cvss': v.cvssScore,
          'cve': v.cveId,
          'fixed': v.affected.isNotEmpty ? v.affected.first.firstFixedVersion : null,
          'references': v.references.map((r) => r.url).take(3).toList(),
        }).toList(),
      }));
    }
  } catch (e) {
    _error(id, -32000, 'OSV query failed: $e');
  }
}

Future<void> _handleCheckHost(dynamic id) async {
  try {
    final scanner = HostAuditScanner();
    final events = await scanner
        .scan(ScanContext(
          target: SourceDirTarget(
            id: 'host',
            created: DateTime.now(),
            absolutePath: '.',
          ),
          workDir: '.',
        ))
        .toList();

    final findings = events
        .whereType<ScanFinding>()
        .map((e) => {
              'ruleId': e.finding.ruleId,
              'severity': e.finding.severity.name,
              'title': e.finding.title,
              'description': e.finding.description,
              'remediation': e.finding.remediation,
            })
        .toList();

    _text(id, jsonEncode({
      'totalFindings': findings.length,
      'findings': findings,
    }));
  } catch (e) {
    _error(id, -32000, 'Host audit failed: $e');
  }
}

// ---------- Serialization ----------

Map<String, dynamic> _serializeFinding(Vulnerability f) => {
      'id': f.id,
      'ruleId': f.ruleId,
      'severity': f.severity.name,
      'category': f.category.name,
      'scanner': f.scannerName,
      'title': f.title,
      'description': f.description,
      'remediation': f.remediation,
      'references': f.references,
      'file': f.location?.filePath,
      'line': f.location?.startLine,
      'cveId': f.cveId,
      'cweId': f.cweId,
      'cvss': f.cvssScore,
      'package': f.affectedPackage,
      'version': f.affectedVersion,
      'fixedVersion': f.fixedVersion,
    };

// ---------- Protocol helpers ----------

void _respond(dynamic id, Map<String, dynamic> result) {
  stdout.writeln(jsonEncode({
    'jsonrpc': '2.0',
    'id': id,
    'result': result,
  }));
}

void _text(dynamic id, String text) {
  _respond(id, {
    'content': [
      {'type': 'text', 'text': text}
    ],
  });
}

void _error(dynamic id, int code, String message) {
  stdout.writeln(jsonEncode({
    'jsonrpc': '2.0',
    'id': id,
    'error': {'code': code, 'message': message},
  }));
}

// ---------- Rule explanation database ----------

final _ruleExplanations = <String, Map<String, dynamic>>{
  'VBY-AND-001': {
    'ruleId': 'VBY-AND-001',
    'title': 'android:debuggable=true in production manifest',
    'threat': 'Attackers can attach a debugger, dump heap memory, read SharedPreferences, '
        'and inject code at runtime. This is the #1 finding in Android penetration tests.',
    'cweId': 'CWE-489',
    'owasp': 'M7 — Insufficient Binary Protections',
    'severity': 'high',
    'remediation': 'Remove android:debuggable from release manifest. Flutter sets this '
        'automatically for release builds; verify the merged manifest in build/.',
    'references': [
      'https://developer.android.com/privacy-and-security/risks/android-debuggable',
    ],
  },
  'VBY-AND-002': {
    'ruleId': 'VBY-AND-002',
    'title': 'android:allowBackup=true',
    'threat': 'adb backup extracts all app data including tokens and databases.',
    'cweId': 'CWE-200',
    'severity': 'medium',
    'remediation': 'Set allowBackup=false and define backup_rules.xml.',
  },
  'VBY-AND-003': {
    'ruleId': 'VBY-AND-003',
    'title': 'Cleartext traffic allowed',
    'threat': 'HTTP traffic is visible to network-level attackers (MITM).',
    'cweId': 'CWE-319',
    'severity': 'medium',
  },
  'VBY-SEC-001': {
    'ruleId': 'VBY-SEC-001',
    'title': 'Hardcoded secret in source code',
    'threat': 'API keys, tokens, and passwords in source code leak via Git history, '
        'CI logs, decompiled APKs, and crash report payloads.',
    'cweId': 'CWE-798',
    'owasp': 'M1 — Improper Credential Usage',
    'severity': 'high',
    'remediation': 'Move to environment variables (--dart-define), '
        'flutter_secure_storage, or a backend token exchange.',
  },
  'VBY-STG-001': {
    'ruleId': 'VBY-STG-001',
    'title': 'Secret stored in SharedPreferences',
    'threat': 'SharedPreferences is plaintext XML on Android, readable via adb backup '
        'or on rooted devices. iOS NSUserDefaults is similarly not encrypted.',
    'cweId': 'CWE-312',
    'severity': 'high',
    'remediation': 'Use flutter_secure_storage (Android Keystore / iOS Keychain).',
  },
  'VBY-SEC-010': {
    'ruleId': 'VBY-SEC-010',
    'title': 'Debug logging in production code',
    'threat': 'print/debugPrint output appears in logcat (Android) and Console (iOS), '
        'potentially leaking tokens, user data, or internal state to any app with '
        'READ_LOGS permission or connected USB.',
    'cweId': 'CWE-532',
    'severity': 'low',
    'remediation': 'Use a logging framework with level filtering. Wrap debug calls '
        'in kDebugMode or assert().',
  },
  'VBY-SEC-011': {
    'ruleId': 'VBY-SEC-011',
    'title': 'Environment variable for secret in client code',
    'threat': 'Dart\'s String.fromEnvironment compiles the value into the binary. '
        'It is extractable by decompiling. Platform.environment doesn\'t work on '
        'mobile devices at all.',
    'cweId': 'CWE-798',
    'severity': 'medium',
  },
  'VBY-LIC-001': {
    'ruleId': 'VBY-LIC-001',
    'title': 'Unknown license for dependency',
    'threat': 'Packages with unidentifiable licenses may contain restrictive terms.',
    'severity': 'info',
    'remediation': 'Check the package LICENSE on pub.dev manually.',
  },
  'VBY-LIC-002': {
    'ruleId': 'VBY-LIC-002',
    'title': 'Restrictive license detected',
    'threat': 'GPL/AGPL-licensed dependencies may require open-sourcing your app.',
    'severity': 'medium',
    'remediation': 'Replace with a permissively-licensed alternative or comply with the license terms.',
  },
  'VBY-PERM-001': {
    'ruleId': 'VBY-PERM-001',
    'title': 'Unused Android permission declared',
    'threat': 'Unnecessary permissions increase the app\'s attack surface and may '
        'trigger Play Store policy warnings or user distrust.',
    'cweId': 'CWE-250',
    'severity': 'medium',
    'remediation': 'Remove the <uses-permission> tag from AndroidManifest.xml.',
  },
  'VBY-PERM-002': {
    'ruleId': 'VBY-PERM-002',
    'title': 'Weak Info.plist usage description',
    'threat': 'Apple rejects apps with empty or generic permission descriptions.',
    'severity': 'low',
    'remediation': 'Write a meaningful, user-friendly explanation for the permission.',
  },
  'VBY-RASP-001': {
    'ruleId': 'VBY-RASP-001',
    'title': 'Missing RASP / Root & Jailbreak Protection',
    'threat': 'Compromised devices (rooted/jailbroken) or attached debuggers (Frida) can hook runtime APIs and extract memory secrets.',
    'severity': 'info',
    'remediation': 'Add `freerasp` or `safe_device` to monitor threat callbacks at app startup.',
    'references': ['https://pub.dev/packages/freerasp', 'https://pub.dev/packages/safe_device'],
  },
  'VBY-SEC-012': {
    'ruleId': 'VBY-SEC-012',
    'title': 'No Screen Privacy / Screenshot Protection',
    'threat': 'Sensitive app screens (banking, tokens) leak via OS background app switcher previews or unauthorized screenshots.',
    'severity': 'info',
    'remediation': 'Use `package:secure_application` to obscure UI on backgrounding.',
    'references': ['https://pub.dev/packages/secure_application'],
  },
  'VBY-BUILD-001': {
    'ruleId': 'VBY-BUILD-001',
    'title': 'Missing Code Obfuscation in Build Config',
    'threat': 'Unobfuscated binaries allow reverse-engineers to reconstruct class names, method signatures, and API paths.',
    'severity': 'medium',
    'remediation': 'Pass --obfuscate --split-debug-info=/<symbols> to release build commands.',
    'references': ['https://docs.flutter.dev/deployment/obfuscate'],
  },
  'VBY-SEC-013': {
    'ruleId': 'VBY-SEC-013',
    'title': 'SSL/TLS Bad Certificate Callback Bypass',
    'threat': 'Returning true in badCertificateCallback accepts invalid/malicious SSL certs, opening HTTPS traffic to MITM interception.',
    'severity': 'critical',
    'remediation': 'Remove badCertificateCallback or return false in release builds.',
    'references': ['https://cwe.mitre.org/data/definitions/295.html'],
  },
  'VBY-DAST-001': {
    'ruleId': 'VBY-DAST-001',
    'title': 'Server-Side TLS & Transport Security Configuration Probe',
    'threat': 'Live network probe discovered target API endpoint accepting weak TLS handshakes or missing transport security controls.',
    'severity': 'high',
    'remediation': 'Enforce TLS 1.3 and pin backend certificates in the Flutter network client.',
  },
  'VBY-DAST-002': {
    'ruleId': 'VBY-DAST-002',
    'title': 'Unencrypted HTTP Endpoint in Active Use',
    'threat': 'Live DAST probe confirmed active network traffic is transmitted over unencrypted HTTP.',
    'severity': 'high',
    'remediation': 'Migrate all backend communication to HTTPS.',
  },
  'VBY-DAST-003': {
    'ruleId': 'VBY-DAST-003',
    'title': 'Missing HSTS (Strict-Transport-Security) Header',
    'threat': 'Live DAST probe confirmed server response headers miss HSTS enforcement.',
    'severity': 'low',
    'remediation': 'Add Strict-Transport-Security: max-age=31536000 header on the backend server.',
  },
};

// ---------- Fix suggestion generator ----------

Map<String, dynamic> _generateFix(String ruleId, Map<String, dynamic> finding) {
  switch (ruleId) {
    case 'VBY-SEC-001':
      return {
        'type': 'code_change',
        'description': 'Move the hardcoded secret to --dart-define or flutter_secure_storage.',
        'before': finding['evidence'] ?? 'const apiKey = "sk_live_...";',
        'after': '''
// In your build command:
// flutter build --dart-define=API_KEY=sk_live_xxx

const apiKey = String.fromEnvironment('API_KEY');

// Or better, use flutter_secure_storage:
// final storage = FlutterSecureStorage();
// final apiKey = await storage.read(key: 'api_key');
''',
      };

    case 'VBY-STG-001':
      final titleStr = finding['title']?.toString() ?? '';
      final key = titleStr.contains('key:')
          ? RegExp(r'key:\s*"([^"]+)"').firstMatch(titleStr)?.group(1) ?? 'secret'
          : 'secret';
      return {
        'type': 'code_change',
        'description': 'Replace SharedPreferences with flutter_secure_storage.',
        'before': 'await prefs.setString("$key", value);',
        'after': '''
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final storage = FlutterSecureStorage();
await storage.write(key: '$key', value: value);
''',
      };

    case 'VBY-AND-001':
      return {
        'type': 'manifest_change',
        'description': 'Remove debuggable flag from release manifest.',
        'file': 'android/app/src/main/AndroidManifest.xml',
        'action': 'Remove android:debuggable="true" from the <application> tag.',
      };

    case 'VBY-AND-002':
      return {
        'type': 'manifest_change',
        'description': 'Disable adb backup.',
        'file': 'android/app/src/main/AndroidManifest.xml',
        'action': 'Set android:allowBackup="false" in the <application> tag.',
      };

    case 'VBY-PERM-001':
      return {
        'type': 'manifest_change',
        'description': 'Remove unused permission.',
        'file': 'android/app/src/main/AndroidManifest.xml',
        'action': 'Remove the <uses-permission> tag for this permission.',
      };

    case 'VBY-SEC-010':
      return {
        'type': 'code_change',
        'description': 'Wrap debug logging in kDebugMode check or replace with a logging framework.',
        'before': "print('Debug: \$data');",
        'after': '''
import 'package:flutter/foundation.dart';

if (kDebugMode) {
  debugPrint('Debug: \$data');
}
''',
      };

    case 'VBY-SEC-011':
      return {
        'type': 'code_change',
        'description': 'Do not read secret key directly from client environment variables.',
        'before': "final apiKey = Platform.environment['API_KEY'];",
        'after': '''
// Fetch short-lived tokens from your secure backend API instead:
final token = await authRepository.getAccessToken();

// Or for build-time public keys, use obfuscated build configs:
// flutter build apk --obfuscate --split-debug-info=symbols/
const publicKey = String.fromEnvironment('PUBLIC_KEY');
''',
      };

    case 'VBY-RASP-001':
      return {
        'type': 'pubspec_and_code',
        'description': 'Add freerasp to pubspec.yaml and initialize threat callbacks prior to Talsec start.',
        'pubspec': '''
dependencies:
  freerasp: ^6.0.0
''',
        'after': '''
import 'package:flutter/foundation.dart';
import 'package:freerasp/freerasp.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Note: signingCertHashes MUST be the Base64 SHA-256 hash of your release signing certificate
  final config = TalsecConfig(
    androidConfig: AndroidConfig(
      packageName: 'com.example.app',
      signingCertHashes: ['YOUR_RELEASE_SHA256_BASE64_HASH'],
    ),
    watcherMail: 'security@example.com',
    isProd: kReleaseMode, // Use false in dev, true in release
  );

  final callback = ThreatCallback(
    onAppTampered: () => exit(0),
    onDebug: () {
      // Note: onDebug timing can vary slightly depending on OS debug bridges
      logSecurityEvent('Debugger or Frida attached');
    },
    onHooks: () => exit(0),
    onUntrustedInstallationSource: () => exit(0),
  );

  // CRITICAL: Always attach listener BEFORE starting Talsec to catch early events
  Talsec.instance.attachListener(callback);
  await Talsec.instance.start(config);

  runApp(const MyApp());
}
''',
      };

    case 'VBY-SEC-012':
      return {
        'type': 'code_change',
        'description': 'Wrap root widget with SecureApplication to block screenshots and blur background switcher.',
        'pubspec': '''
dependencies:
  secure_application: ^4.1.0
''',
        'after': '''
import 'package:secure_application/secure_application.dart';

Widget build(BuildContext context) {
  return SecureApplication(
    nativeRemoveObserverOnBackground: true,
    autoUnLockOnAppStart: true,
    child: SecureGate(
      blurr: 20,
      opacity: 0.6,
      lockedBuilder: (context, controller) => const Center(child: Text('App Locked')),
      child: MaterialApp(home: const HomeScreen()),
    ),
  );
}
''',
      };

    case 'VBY-PERM-002':
      return {
        'type': 'plist_change',
        'description': 'Add clear user-facing usage description to Info.plist.',
        'file': 'ios/Runner/Info.plist',
        'after': '''
<key>NSCameraUsageDescription</key>
<string>We need access to your camera to scan QR codes for secure verification.</string>
''',
      };

    case 'VBY-BUILD-001':
      return {
        'type': 'build_command',
        'description': 'Add obfuscation flags to release build command and store symbols in a secure location.',
        'command': 'flutter build apk --release --obfuscate --split-debug-info=symbols/v1.0.0',
      };

    case 'VBY-SEC-013':
      return {
        'type': 'code_change',
        'description': 'CRITICAL FIX: Remove unconditional true in badCertificateCallback. Only bypass for local dev hosts in debug mode.',
        'before': 'client.badCertificateCallback = (cert, host, port) => true;',
        'after': '''
import 'package:flutter/foundation.dart';

// Strictly allow self-signed certificates ONLY for local dev hosts during debugging:
client.badCertificateCallback = (cert, host, port) {
  if (kDebugMode && (host == 'localhost' || host == '127.0.0.1')) {
    return true;
  }
  return false; // Always enforce strict TLS verification in production & staging
};
''',
      };

    default:
      return {
        'type': 'generic',
        'description': finding['remediation'] ?? 'Review the finding and apply the recommended fix.',
        'references': finding['references'] ?? [],
      };
  }
}
