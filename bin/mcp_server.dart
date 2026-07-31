import 'dart:convert';
import 'dart:io';

import 'package:secureapps/core/di.dart';
import 'package:secureapps/domain/models/scan_target.dart';
import 'package:secureapps/domain/ports/scanner.dart';
import 'package:secureapps/orchestrator/scan_orchestrator.dart';
import 'package:secureapps/scanners/host_audit/host_audit_scanner.dart';

void main() async {
  stderr.writeln('Starting Secureapps MCP Server...');
  await configureDependencies();

  final orchestrator = getIt<ScanOrchestrator>();

  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((line) async {
    if (line.trim().isEmpty) return;
    try {
      final req = jsonDecode(line) as Map<String, dynamic>;
      final method = req['method'] as String?;
      final id = req['id'];
      final params = req['params'] as Map<String, dynamic>? ?? {};

      if (method == 'initialize') {
        _sendResponse(id, {
          'protocolVersion': '2024-11-05',
          'capabilities': {
            'tools': {},
            'resources': {},
          },
          'serverInfo': {
            'name': 'secureapps-mcp-server',
            'version': '0.1.0',
          },
        });
      } else if (method == 'tools/list') {
        _sendResponse(id, {
          'tools': [
            {
              'name': 'scan_project',
              'description': 'Scans a Flutter/Dart project folder or APK file for security vulnerabilities, CVEs, and code quality issues.',
              'inputSchema': {
                'type': 'object',
                'properties': {
                  'path': {
                    'type': 'string',
                    'description': 'Absolute path to the Flutter project folder or APK file.',
                  },
                },
                'required': ['path'],
              },
            },
            {
              'name': 'check_host_security',
              'description': 'Audits the local development host machine (Flutter SDK, Dart SDK, ADB WiFi status, env vars).',
              'inputSchema': {
                'type': 'object',
                'properties': {},
              },
            },
            {
              'name': 'explain_vulnerability',
              'description': 'Explains a specific security rule or vulnerability ID and provides remediation advice.',
              'inputSchema': {
                'type': 'object',
                'properties': {
                  'ruleId': {
                    'type': 'string',
                    'description': 'Rule ID such as VBY-AND-001, HOST-FL-001, or CVE ID.',
                  },
                },
                'required': ['ruleId'],
              },
            },
          ],
        });
      } else if (method == 'tools/call') {
        final toolName = params['name'] as String?;
        final args = params['arguments'] as Map<String, dynamic>? ?? {};

        if (toolName == 'scan_project') {
          final targetPath = args['path'] as String?;
          if (targetPath == null || targetPath.isEmpty) {
            _sendError(id, -32602, 'Path argument is required');
            return;
          }
          final target = SourceDirTarget(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            created: DateTime.now(),
            absolutePath: targetPath,
          );
          final result = await orchestrator.run(target);
          final findingsList = result.findings.map((f) => {
            'id': f.id,
            'ruleId': f.ruleId,
            'severity': f.severity.name,
            'category': f.category.name,
            'title': f.title,
            'description': f.description,
            'remediation': f.remediation,
            'file': f.location?.filePath,
            'line': f.location?.startLine,
          }).toList();

          _sendResponse(id, {
            'content': [
              {
                'type': 'text',
                'text': jsonEncode({
                  'runId': result.runId,
                  'totalFindings': result.findings.length,
                  'counts': {
                    'critical': result.counts.critical,
                    'high': result.counts.high,
                    'medium': result.counts.medium,
                    'low': result.counts.low,
                    'info': result.counts.info,
                  },
                  'findings': findingsList,
                }),
              },
            ],
          });
        } else if (toolName == 'check_host_security') {
          final scanner = HostAuditScanner();
          final events = await scanner.scan(ScanContext(
            target: SourceDirTarget(
              id: 'host',
              created: DateTime.now(),
              absolutePath: '.',
            ),
            workDir: '.',
          )).toList();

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

          _sendResponse(id, {
            'content': [
              {
                'type': 'text',
                'text': jsonEncode({'hostFindings': findings}),
              },
            ],
          });
        } else if (toolName == 'explain_vulnerability') {
          final ruleId = args['ruleId'] as String?;
          _sendResponse(id, {
            'content': [
              {
                'type': 'text',
                'text': jsonEncode({
                  'ruleId': ruleId,
                  'explanation': 'Rule $ruleId security check reference.',
                  'advice': 'Ensure all dependencies are updated and debug configurations disabled in production builds.',
                }),
              },
            ],
          });
        } else {
          _sendError(id, -32601, 'Tool not found: $toolName');
        }
      } else {
        if (id != null) {
          _sendError(id, -32601, 'Method not found: $method');
        }
      }
    } catch (e, st) {
      stderr.writeln('MCP Error: $e\n$st');
    }
  });
}

void _sendResponse(dynamic id, Map<String, dynamic> result) {
  final res = {
    'jsonrpc': '2.0',
    'id': id,
    'result': result,
  };
  stdout.writeln(jsonEncode(res));
}

void _sendError(dynamic id, int code, String message) {
  final res = {
    'jsonrpc': '2.0',
    'id': id,
    'error': {
      'code': code,
      'message': message,
    },
  };
  stdout.writeln(jsonEncode(res));
}
