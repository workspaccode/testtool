import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BT-001 — Bluetooth usage without verifying device bond state or pairing
/// confirmation. Mainly relevant for flutter_blue_plus / flutter_blue.
class BluetoothSecurityRule extends DartLintRule {
  @override
  String get id => 'VBY-BT-001';
  @override
  String get title => 'Insecure Bluetooth usage';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'Connecting to a discovered BLE device without checking bond state, requiring pairing, or validating service UUIDs lets an attacker spoof a peripheral and exfiltrate data, push firmware, or pivot via GATT writes.';
  @override
  String? get remediation =>
      'Before `device.connect()`, verify the device is bonded (`device.bondState == BondState.bonded`). Filter scan results by ServiceUUID or known MAC prefix. Reject characteristics with `properties.write` unless explicitly expected.';
  @override
  String? get cweId => 'CWE-940';
  @override
  List<String> get references => const [
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m4-insufficient-input-output-validation',
        'https://developer.android.com/develop/connectivity/bluetooth/ble/security',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    final hasBleImport = source.contains('flutter_blue') ||
        source.contains('flutter_reactive_ble') ||
        source.contains('package:flutter_bluetooth_serial');
    if (!hasBleImport) return;
    final mentionsBond = source.contains('bondState') ||
        source.contains('BondState') ||
        source.contains('pairingRequest');
    unit.accept(_BleVisitor(this, lineInfo, filePath, source, sink, mentionsBond));
  }
}

class _BleVisitor extends RecursiveAstVisitor<void> {
  _BleVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink, this.mentionsBond);
  final BluetoothSecurityRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;
  final bool mentionsBond;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if ((name == 'connect' || name == 'connectGatt') && !mentionsBond) {
      _emit(node,
          'connect() called without bond verification anywhere in file. Verify pairing before connecting.');
    }
    if (name == 'startScan') {
      final hasFilter = node.argumentList.arguments.any(
        (a) => a is NamedExpression &&
            (a.name.label.name == 'withServices' || a.name.label.name == 'serviceUuids' || a.name.label.name == 'macAddresses'),
      );
      if (!hasFilter) {
        _emit(node,
            'startScan() called with no service UUID / MAC filter — wide scan exposes user device list and drains battery.');
      }
    }
    super.visitMethodInvocation(node);
  }

  void _emit(MethodInvocation node, String msg) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: rule.title,
      description: msg,
      severity: rule.severity,
      filePath: filePath,
      startLine: start.line,
      startColumn: start.column,
      endLine: end.line,
      endColumn: end.column,
      snippet: lineInfo.snippet(source, node.offset, node.end),
      remediation: rule.remediation,
      cweId: rule.cweId,
      references: rule.references,
    ));
  }
}
