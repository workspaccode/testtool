import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/models/scan_result.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';
import 'pdf_theme.dart';

class PdfReportExporter {
  static Future<Uint8List> generate(ScanResult result) async {
    final doc = pw.Document(theme: PdfReportTheme.themeData());

    final findings = result.findings;
    final c = result.counts;
    final penalty = (c.critical * 25 + c.high * 15 + c.medium * 5 + c.low * 2);
    final score = (100 - penalty).clamp(0, 100);

    final status = score >= 80 ? 'SECURE' : score >= 50 ? 'WARNING' : 'CRITICAL';
    final scoreColor = PdfReportTheme.getScoreColor(score);

    // --- Page 1: Executive Summary ---
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'SecureApps Security Report',
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfReportTheme.purple900,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Run ID: ${result.runId} · Target: ${result.target.kind.name}',
                        style: const pw.TextStyle(fontSize: 10, color: PdfReportTheme.slate500),
                      ),
                    ],
                  ),
                  pw.Text(
                    result.startedAt.toIso8601String().split('T').first,
                    style: const pw.TextStyle(fontSize: 10, color: PdfReportTheme.slate500),
                  ),
                ],
              ),
              pw.Divider(color: PdfReportTheme.slate100, height: 24),

              // Score Badge Card
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: PdfReportTheme.slate50,
                  borderRadius: pw.BorderRadius.circular(12),
                  border: pw.Border.all(color: scoreColor, width: 1.5),
                ),
                child: pw.Row(
                  children: [
                    // Circular Badge
                    pw.Container(
                      width: 64,
                      height: 64,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        color: scoreColor,
                      ),
                      child: pw.Center(
                        child: pw.Text(
                          '$score',
                          style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 16),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            children: [
                              pw.Text(
                                'UNIFIED SECURITY HEALTH SCORE',
                                style: pw.TextStyle(
                                  fontSize: 12,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfReportTheme.slate900,
                                ),
                              ),
                              pw.SizedBox(width: 8),
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: pw.BoxDecoration(
                                  color: scoreColor,
                                  borderRadius: pw.BorderRadius.circular(4),
                                ),
                                child: pw.Text(
                                  status,
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 6),
                          pw.Text(
                            'Total Findings: ${findings.length} (Critical: ${c.critical}, High: ${c.high}, Medium: ${c.medium}, Low: ${c.low}, Info: ${c.info})',
                            style: const pw.TextStyle(fontSize: 10, color: PdfReportTheme.slate700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // Layer Breakdown (Horizontal Stat Bars)
              pw.Text(
                'LAYER SECURITY BREAKDOWN',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfReportTheme.purple900,
                ),
              ),
              pw.SizedBox(height: 8),
              _buildLayerBar(
                'SCA (Dependencies & Vulnerabilities)',
                findings.where((f) => f.category == ScanCategory.sca).length,
                findings.length,
                PdfReportTheme.purple700,
              ),
              _buildLayerBar(
                'SAST (Source Code Security)',
                findings.where((f) => f.category == ScanCategory.sast).length,
                findings.length,
                PdfReportTheme.purple500,
              ),
              _buildLayerBar(
                'MAST (Mobile App & Manifest)',
                findings.where((f) => f.category == ScanCategory.mast).length,
                findings.length,
                PdfReportTheme.lowColor,
              ),
              _buildLayerBar(
                'DAST (Dynamic Network & TLS Probing)',
                findings.where((f) => f.category == ScanCategory.dast).length,
                findings.length,
                PdfReportTheme.highColor,
              ),
              _buildLayerBar(
                'License & Compliance',
                findings.where((f) => f.category == ScanCategory.sca && f.ruleId.contains('LIC')).length,
                findings.length,
                PdfReportTheme.infoColor,
              ),
              pw.SizedBox(height: 20),

              // Top Critical Findings Table
              pw.Text(
                'TOP CRITICAL & HIGH FINDINGS',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfReportTheme.purple900,
                ),
              ),
              pw.SizedBox(height: 8),
              _buildTopFindingsTable(findings),
            ],
          );
        },
      ),
    );

    // --- Pages 2+: Full Scanner Outcomes & Detailed Findings ---
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfReportTheme.slate100)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'SecureApps Detailed Audit Log',
                style: const pw.TextStyle(fontSize: 9, color: PdfReportTheme.slate500),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 9, color: PdfReportTheme.slate500),
              ),
            ],
          ),
        ),
        build: (context) {
          final widgets = <pw.Widget>[
            pw.Text(
              'DETAILED FINDINGS BY SCANNER',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfReportTheme.purple900,
              ),
            ),
            pw.SizedBox(height: 12),
          ];

          for (final outcome in result.outcomes) {
            final scannerFindings = findings.where((f) => f.scannerName == outcome.scannerName).toList();
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: const pw.EdgeInsets.only(top: 10, bottom: 4),
                decoration: pw.BoxDecoration(
                  color: outcome.status == ScannerStatus.skipped ? PdfReportTheme.slate100 : PdfReportTheme.purple100,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${outcome.scannerName} — ${outcome.status.name.toUpperCase()} (${outcome.status == ScannerStatus.skipped ? (outcome.errorMessage ?? 'Tool unavailable') : '${scannerFindings.length} findings'})',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: outcome.status == ScannerStatus.skipped ? PdfReportTheme.slate700 : PdfReportTheme.purple900,
                      ),
                    ),
                    if (outcome.status == ScannerStatus.skipped)
                      pw.Text('CONDITIONAL', style: pw.TextStyle(fontSize: 8, color: PdfReportTheme.slate500)),
                  ],
                ),
              ),
            );

            if (outcome.status == ScannerStatus.skipped) {
              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  child: pw.Text(
                    'Skipped: ${outcome.errorMessage ?? 'External dependency not detected in environment.'}',
                    style: const pw.TextStyle(fontSize: 8, color: PdfReportTheme.slate500),
                  ),
                ),
              );
              continue;
            }

            if (scannerFindings.isEmpty) {
              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.only(left: 8, top: 2, bottom: 6),
                  child: pw.Text('No findings for this scanner.', style: const pw.TextStyle(fontSize: 9, color: PdfReportTheme.slate500)),
                ),
              );
            } else {
              for (final f in scannerFindings) {
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          width: 55,
                          child: pw.Text(
                            f.severity.name.toUpperCase(),
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfReportTheme.getSeverityColor(f.severity.name)),
                          ),
                        ),
                        pw.Container(
                          width: 75,
                          child: pw.Text(f.ruleId, style: const pw.TextStyle(fontSize: 8, color: PdfReportTheme.slate700)),
                        ),
                        pw.Expanded(
                          child: pw.Text(f.title, style: const pw.TextStyle(fontSize: 8, color: PdfReportTheme.slate900)),
                        ),
                      ],
                    ),
                  ),
                );
              }
            }
          }
          return widgets;
        },
      ),
    );

    // --- Final Page: Remediation Plan ---
    final priorityFixes = findings.where((f) => f.severity == Severity.critical || f.severity == Severity.high).toList();
    if (priorityFixes.isNotEmpty) {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (context) => pw.Text(
            'Remediation Roadmap',
            style: const pw.TextStyle(fontSize: 9, color: PdfReportTheme.slate500),
          ),
          build: (context) => [
            pw.Text(
              'ACTIONABLE REMEDIATION ROADMAP',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfReportTheme.purple900,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              'Priority action items for Critical and High severity findings:',
              style: const pw.TextStyle(fontSize: 10, color: PdfReportTheme.slate500),
            ),
            pw.SizedBox(height: 12),
            for (final f in priorityFixes) ...[
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfReportTheme.slate50,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(
                    color: PdfReportTheme.getSeverityColor(f.severity.name),
                    width: 1,
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Text(
                          '${f.ruleId} — ${f.title}',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfReportTheme.slate900,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      f.remediation ?? f.description,
                      style: const pw.TextStyle(fontSize: 9, color: PdfReportTheme.slate700),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),
            ],
          ],
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _buildLayerBar(String label, int count, int total, PdfColor color) {
    final fraction = total == 0 ? 0.05 : (count / total).clamp(0.05, 1.0);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfReportTheme.slate700)),
              pw.Text('$count findings', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfReportTheme.slate900)),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Container(
            height: 8,
            width: double.infinity,
            decoration: pw.BoxDecoration(
              color: PdfReportTheme.slate100,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Container(
                width: 450 * fraction,
                height: 8,
                decoration: pw.BoxDecoration(
                  color: color,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildTopFindingsTable(List<Vulnerability> findings) {
    final top = findings
        .where((f) => f.severity == Severity.critical || f.severity == Severity.high)
        .take(5)
        .toList();

    if (top.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: PdfReportTheme.slate50,
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Text(
          'No Critical or High severity findings detected in this run.',
          style: const pw.TextStyle(fontSize: 10, color: PdfReportTheme.secureColor),
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfReportTheme.slate100, width: 0.5),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfReportTheme.slate100),
          children: [
            _tableHeaderCell('Severity'),
            _tableHeaderCell('Rule ID'),
            _tableHeaderCell('Title'),
            _tableHeaderCell('Location'),
          ],
        ),
        for (final f in top)
          pw.TableRow(
            children: [
              _tableCell(f.severity.name.toUpperCase(), color: PdfReportTheme.getSeverityColor(f.severity.name), bold: true),
              _tableCell(f.ruleId),
              _tableCell(f.title),
              _tableCell(f.location?.filePath ?? f.affectedPackage ?? '-'),
            ],
          ),
      ],
    );
  }

  static pw.Widget _tableHeaderCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(text, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfReportTheme.slate900)),
      );

  static pw.Widget _tableCell(String text, {PdfColor? color, bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfReportTheme.slate700,
          ),
        ),
      );
}
