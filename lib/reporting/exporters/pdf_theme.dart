import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PdfReportTheme {
  // Primary brand palette matching SecureappsColors
  static const PdfColor purple900 = PdfColor.fromInt(0xFF1E1B4B);
  static const PdfColor purple700 = PdfColor.fromInt(0xFF6B21A8);
  static const PdfColor purple500 = PdfColor.fromInt(0xFFA855F7);
  static const PdfColor purple100 = PdfColor.fromInt(0xFFF3E8FF);

  static const PdfColor slate900 = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor slate700 = PdfColor.fromInt(0xFF334155);
  static const PdfColor slate500 = PdfColor.fromInt(0xFF64748B);
  static const PdfColor slate100 = PdfColor.fromInt(0xFFF1F5F9);
  static const PdfColor slate50 = PdfColor.fromInt(0xFFF8FAFC);

  // Severity colors
  static const PdfColor criticalColor = PdfColor.fromInt(0xFFDC2626); // Red
  static const PdfColor highColor = PdfColor.fromInt(0xFFEA580C);     // Orange
  static const PdfColor mediumColor = PdfColor.fromInt(0xFFD97706);   // Amber
  static const PdfColor lowColor = PdfColor.fromInt(0xFF2563EB);      // Blue
  static const PdfColor infoColor = PdfColor.fromInt(0xFF64748B);     // Slate

  static const PdfColor secureColor = PdfColor.fromInt(0xFF16A34A);   // Green
  static const PdfColor warningColor = PdfColor.fromInt(0xFFD97706);  // Amber

  static pw.ThemeData themeData() => pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        italic: pw.Font.helveticaOblique(),
      );

  static PdfColor getSeverityColor(String severity) => switch (severity.toLowerCase()) {
        'critical' => criticalColor,
        'high' => highColor,
        'medium' => mediumColor,
        'low' => lowColor,
        _ => infoColor,
      };

  static PdfColor getScoreColor(int score) {
    if (score >= 80) return secureColor;
    if (score >= 50) return warningColor;
    return criticalColor;
  }
}
