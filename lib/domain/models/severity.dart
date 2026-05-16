enum Severity {
  critical(score: 9.0, colorValue: 0xFFB00020),
  high(score: 7.0, colorValue: 0xFFE65100),
  medium(score: 4.0, colorValue: 0xFFF9A825),
  low(score: 1.0, colorValue: 0xFF1976D2),
  info(score: 0.0, colorValue: 0xFF616161);

  const Severity({required this.score, required this.colorValue});
  final double score;
  final int colorValue;

  static Severity fromCvss(double v) {
    if (v >= 9.0) return Severity.critical;
    if (v >= 7.0) return Severity.high;
    if (v >= 4.0) return Severity.medium;
    if (v > 0.0) return Severity.low;
    return Severity.info;
  }
}
