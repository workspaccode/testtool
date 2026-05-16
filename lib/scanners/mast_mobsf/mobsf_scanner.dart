import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import 'mobsf_report_mapper.dart';

class MobsfScanner implements Scanner {
  MobsfScanner({Dio? dio, String? baseUrl, String? apiKey})
      : _baseUrl = baseUrl ?? Platform.environment['VIBEYARD_MOBSF_URL'] ?? 'http://127.0.0.1:8000',
        _apiKey = apiKey ?? Platform.environment['VIBEYARD_MOBSF_KEY'],
        _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(minutes: 10),
            ));

  final Dio _dio;
  final String _baseUrl;
  final String? _apiKey;
  static const _name = 'mast_mobsf';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'MAST — MobSF (Docker REST)',
        category: ScanCategory.mast,
        supportedTargets: {TargetKind.apkFile},
        requiredBinaries: ['docker (running MobSF container)'],
        networkRequired: false,
        estimatedDuration: Duration(minutes: 3),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async {
    if (_apiKey == null || _apiKey.isEmpty) {
      return const AvailabilityCheck(
        available: false,
        message:
            'Set VIBEYARD_MOBSF_KEY env var (and optionally VIBEYARD_MOBSF_URL). Run MobSF Docker: docker run -p 8000:8000 opensecurity/mobile-security-framework-mobsf.',
      );
    }
    try {
      final r = await _dio.get(
        '$_baseUrl/api/v1/scans',
        options: Options(
          headers: {'Authorization': _apiKey},
          validateStatus: (s) => s != null && s < 500,
        ),
      );
      if (r.statusCode == 401) {
        return const AvailabilityCheck(available: false, message: 'MobSF rejected API key (401).');
      }
      return const AvailabilityCheck(available: true);
    } catch (e) {
      return AvailabilityCheck(
        available: false,
        message: 'MobSF not reachable at $_baseUrl: $e',
      );
    }
  }

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    final target = ctx.target as ApkFileTarget;
    try {
      yield ScanProgress(0.05, phase: 'Uploading to MobSF');
      final uploadHash = await _upload(target.absolutePath);
      yield ScanLog('MobSF upload hash: $uploadHash');

      yield ScanProgress(0.30, phase: 'Running static scan');
      await _scan(uploadHash);

      yield ScanProgress(0.75, phase: 'Fetching report');
      final report = await _report(uploadHash);

      final findings = MobsfReportMapper.map(report, target.sha256, _name);
      for (final f in findings) {
        yield ScanFinding(f);
      }

      yield ScanProgress(1.0, phase: 'Done');
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.success,
        duration: DateTime.now().difference(started),
        findingsCount: findings.length,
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

  Future<String> _upload(String path) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(path, filename: p.basename(path)),
    });
    final r = await _dio.post(
      '$_baseUrl/api/v1/upload',
      data: form,
      options: Options(headers: {'Authorization': _apiKey}),
    );
    final hash = (r.data as Map?)?['hash'] as String?;
    if (hash == null || hash.isEmpty) {
      throw StateError('MobSF upload returned no hash');
    }
    return hash;
  }

  Future<void> _scan(String hash) async {
    await _dio.post(
      '$_baseUrl/api/v1/scan',
      data: FormData.fromMap({'hash': hash}),
      options: Options(headers: {'Authorization': _apiKey}),
    );
  }

  Future<Map<String, dynamic>> _report(String hash) async {
    final r = await _dio.post(
      '$_baseUrl/api/v1/report_json',
      data: FormData.fromMap({'hash': hash}),
      options: Options(headers: {'Authorization': _apiKey}),
    );
    final data = r.data;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    throw StateError('Unexpected MobSF report payload type: ${data.runtimeType}');
  }

}
