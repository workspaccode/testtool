import '../../domain/models/severity.dart';

class OsvQuery {
  const OsvQuery({required this.name, required this.version, this.ecosystem = 'Pub'});
  final String name;
  final String version;
  final String ecosystem;

  Map<String, dynamic> toJson() => {
        'package': {'name': name, 'ecosystem': ecosystem},
        'version': version,
      };
}

class OsvVulnRef {
  const OsvVulnRef({required this.id, this.modified});
  final String id;
  final String? modified;
  factory OsvVulnRef.fromJson(Map<String, dynamic> j) =>
      OsvVulnRef(id: j['id'] as String, modified: j['modified'] as String?);
}

class OsvSeverity {
  const OsvSeverity({required this.type, required this.score});
  final String type;
  final String score;
  factory OsvSeverity.fromJson(Map<String, dynamic> j) => OsvSeverity(
        type: j['type'] as String? ?? 'UNKNOWN',
        score: j['score'] as String? ?? '',
      );
}

class OsvReference {
  const OsvReference({required this.type, required this.url});
  final String type;
  final String url;
  factory OsvReference.fromJson(Map<String, dynamic> j) => OsvReference(
        type: j['type'] as String? ?? 'WEB',
        url: j['url'] as String? ?? '',
      );
}

class OsvAffectedRange {
  const OsvAffectedRange({required this.events});
  final List<Map<String, String>> events;

  String? get introduced =>
      events.firstWhere((e) => e.containsKey('introduced'), orElse: () => {})['introduced'];
  String? get fixed =>
      events.firstWhere((e) => e.containsKey('fixed'), orElse: () => {})['fixed'];

  factory OsvAffectedRange.fromJson(Map<String, dynamic> j) {
    final ev = (j['events'] as List? ?? [])
        .whereType<Map>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v.toString())))
        .toList();
    return OsvAffectedRange(events: ev);
  }
}

class OsvAffected {
  const OsvAffected({required this.packageName, required this.ranges});
  final String packageName;
  final List<OsvAffectedRange> ranges;

  String? get firstFixedVersion {
    for (final r in ranges) {
      final f = r.fixed;
      if (f != null && f.isNotEmpty) return f;
    }
    return null;
  }

  factory OsvAffected.fromJson(Map<String, dynamic> j) {
    final pkg = j['package'] as Map<String, dynamic>?;
    final ranges = (j['ranges'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OsvAffectedRange.fromJson)
        .toList();
    return OsvAffected(
      packageName: pkg?['name'] as String? ?? '',
      ranges: ranges,
    );
  }
}

class OsvVulnerability {
  const OsvVulnerability({
    required this.id,
    required this.summary,
    required this.details,
    required this.aliases,
    required this.severities,
    required this.affected,
    required this.references,
    this.databaseSpecificSeverity,
    this.published,
    this.modified,
  });

  final String id;
  final String summary;
  final String details;
  final List<String> aliases;
  final List<OsvSeverity> severities;
  final List<OsvAffected> affected;
  final List<OsvReference> references;
  final String? databaseSpecificSeverity;
  final String? published;
  final String? modified;

  String? get cveId => aliases.firstWhere(
        (a) => a.startsWith('CVE-'),
        orElse: () => '',
      ).isEmpty
          ? null
          : aliases.firstWhere((a) => a.startsWith('CVE-'));

  String? get ghsaId => aliases.firstWhere(
        (a) => a.startsWith('GHSA-'),
        orElse: () => '',
      ).isEmpty
          ? null
          : aliases.firstWhere((a) => a.startsWith('GHSA-'));

  Severity get severity {
    final dbSev = databaseSpecificSeverity?.toUpperCase();
    if (dbSev != null) {
      return switch (dbSev) {
        'CRITICAL' => Severity.critical,
        'HIGH' => Severity.high,
        'MODERATE' || 'MEDIUM' => Severity.medium,
        'LOW' => Severity.low,
        _ => Severity.info,
      };
    }
    for (final s in severities) {
      final score = _extractCvssBaseScore(s.score);
      if (score != null) return Severity.fromCvss(score);
    }
    return Severity.medium;
  }

  double? get cvssScore {
    for (final s in severities) {
      final score = _extractCvssBaseScore(s.score);
      if (score != null) return score;
    }
    return null;
  }

  factory OsvVulnerability.fromJson(Map<String, dynamic> j) {
    final aliases = (j['aliases'] as List? ?? []).whereType<String>().toList();
    final sevs = (j['severity'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OsvSeverity.fromJson)
        .toList();
    final affected = (j['affected'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OsvAffected.fromJson)
        .toList();
    final refs = (j['references'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OsvReference.fromJson)
        .toList();
    final dbSpec = j['database_specific'] as Map<String, dynamic>?;
    return OsvVulnerability(
      id: j['id'] as String? ?? '',
      summary: j['summary'] as String? ?? '',
      details: j['details'] as String? ?? '',
      aliases: aliases,
      severities: sevs,
      affected: affected,
      references: refs,
      databaseSpecificSeverity: dbSpec?['severity'] as String?,
      published: j['published'] as String?,
      modified: j['modified'] as String?,
    );
  }
}

double? _extractCvssBaseScore(String vector) {
  if (vector.isEmpty) return null;
  final parsed = double.tryParse(vector);
  if (parsed != null) return parsed;
  if (!vector.startsWith('CVSS:')) return null;
  final parts = vector.split('/').asMap();
  double mul(String key, Map<String, double> table) {
    for (final e in parts.entries) {
      final s = e.value;
      final idx = s.indexOf(':');
      if (idx <= 0) continue;
      if (s.substring(0, idx) == key) {
        return table[s.substring(idx + 1)] ?? 0.0;
      }
    }
    return 0.0;
  }

  final av = mul('AV', {'N': 0.85, 'A': 0.62, 'L': 0.55, 'P': 0.2});
  final ac = mul('AC', {'L': 0.77, 'H': 0.44});
  final scope = mul('S', {'U': 0.0, 'C': 1.0}) > 0.5;
  final pr = scope
      ? mul('PR', {'N': 0.85, 'L': 0.68, 'H': 0.5})
      : mul('PR', {'N': 0.85, 'L': 0.62, 'H': 0.27});
  final ui = mul('UI', {'N': 0.85, 'R': 0.62});
  final c = mul('C', {'H': 0.56, 'L': 0.22, 'N': 0.0});
  final i = mul('I', {'H': 0.56, 'L': 0.22, 'N': 0.0});
  final a = mul('A', {'H': 0.56, 'L': 0.22, 'N': 0.0});

  final exploitability = 8.22 * av * ac * pr * ui;
  final iscBase = 1 - ((1 - c) * (1 - i) * (1 - a));
  final isc = scope ? 7.52 * (iscBase - 0.029) - 3.25 * _pow(iscBase - 0.02, 15) : 6.42 * iscBase;
  if (isc <= 0) return 0.0;
  final base = scope
      ? _roundUp(_min(1.08 * (isc + exploitability), 10))
      : _roundUp(_min(isc + exploitability, 10));
  return base;
}

double _pow(double b, num e) {
  var r = 1.0;
  for (var n = 0; n < e; n++) {
    r *= b;
  }
  return r;
}

double _min(double a, double b) => a < b ? a : b;
double _roundUp(double v) => ((v * 10).ceil()) / 10.0;
