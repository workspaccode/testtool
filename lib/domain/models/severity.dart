enum Severity {
  critical(score: 9.0, colorValue: 0xFFF85149),
  high(score: 7.0, colorValue: 0xFFF0883E),
  medium(score: 4.0, colorValue: 0xFFE3B341),
  low(score: 1.0, colorValue: 0xFF3FB950),
  info(score: 0.0, colorValue: 0xFF8B949E);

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
