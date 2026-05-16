import 'package:dio/dio.dart';
import 'package:retry/retry.dart';

import '../../core/logging.dart';
import 'osv_cache.dart';
import 'osv_models.dart';

class OsvClient {
  OsvClient({Dio? dio, required this.cache})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://api.osv.dev',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Content-Type': 'application/json'},
            ));

  final Dio _dio;
  final OsvCache cache;

  Future<List<OsvVulnerability>> queryPackage(String name, String version) async {
    final cached = cache.get(name, version);
    if (cached != null) {
      return _parseVulns(cached);
    }
    final resp = await _retry(() => _dio.post(
          '/v1/query',
          data: OsvQuery(name: name, version: version).toJson(),
        ));
    final data = (resp.data as Map?)?.cast<String, dynamic>() ?? {};
    await cache.put(name, version, data);
    return _parseVulns(data);
  }

  Future<Map<String, List<OsvVulnerability>>> queryBatch(
    List<({String name, String version})> packages,
  ) async {
    final results = <String, List<OsvVulnerability>>{};
    final uncached = <({String name, String version})>[];

    for (final p in packages) {
      final cached = cache.get(p.name, p.version);
      if (cached != null) {
        results['${p.name}@${p.version}'] = _parseVulns(cached);
      } else {
        uncached.add(p);
      }
    }

    if (uncached.isEmpty) return results;

    final body = {
      'queries': uncached.map((p) => OsvQuery(name: p.name, version: p.version).toJson()).toList(),
    };
    final resp = await _retry(() => _dio.post('/v1/querybatch', data: body));
    final batchData = (resp.data as Map?)?.cast<String, dynamic>() ?? {};
    final batchResults = (batchData['results'] as List? ?? [])
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();

    for (var i = 0; i < uncached.length && i < batchResults.length; i++) {
      final p = uncached[i];
      final ids = ((batchResults[i]['vulns'] as List? ?? []))
          .whereType<Map>()
          .map((m) => (m['id'] as String?) ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      final vulns = <OsvVulnerability>[];
      for (final id in ids) {
        try {
          vulns.add(await getVuln(id));
        } catch (e) {
          log.w('OSV vuln fetch failed for $id: $e');
        }
      }
      await cache.put(p.name, p.version, {
        'vulns': vulns.map(_serializeVuln).toList(),
      });
      results['${p.name}@${p.version}'] = vulns;
    }

    return results;
  }

  Future<OsvVulnerability> getVuln(String id) async {
    final resp = await _retry(() => _dio.get('/v1/vulns/$id'));
    return OsvVulnerability.fromJson((resp.data as Map).cast<String, dynamic>());
  }

  Future<Response> _retry(Future<Response> Function() fn) {
    return retry(
      fn,
      retryIf: (e) => e is DioException && _isTransient(e),
      maxAttempts: 3,
      delayFactor: const Duration(milliseconds: 400),
    );
  }

  bool _isTransient(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return true;
    }
    final code = e.response?.statusCode ?? 0;
    return code >= 500 && code < 600;
  }

  List<OsvVulnerability> _parseVulns(Map<String, dynamic> data) {
    final list = (data['vulns'] as List? ?? [])
        .whereType<Map>()
        .map((m) => OsvVulnerability.fromJson(m.cast<String, dynamic>()))
        .toList();
    return list;
  }

  Map<String, dynamic> _serializeVuln(OsvVulnerability v) => {
        'id': v.id,
        'summary': v.summary,
        'details': v.details,
        'aliases': v.aliases,
        'severity': v.severities.map((s) => {'type': s.type, 'score': s.score}).toList(),
        'affected': v.affected
            .map((a) => {
                  'package': {'name': a.packageName, 'ecosystem': 'Pub'},
                  'ranges': a.ranges
                      .map((r) => {'type': 'SEMVER', 'events': r.events})
                      .toList(),
                })
            .toList(),
        'references': v.references.map((r) => {'type': r.type, 'url': r.url}).toList(),
        if (v.databaseSpecificSeverity != null)
          'database_specific': {'severity': v.databaseSpecificSeverity},
        if (v.published != null) 'published': v.published,
        if (v.modified != null) 'modified': v.modified,
      };
}
