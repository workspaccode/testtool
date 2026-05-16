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
      final dockerAvailable = await _checkDocker();
      if (!dockerAvailable) {
        return AvailabilityCheck(
          available: false,
          message: 'Docker not found. MobSF requires Docker to run.',
          installInstructions: const InstallInstructions(
            toolName: 'Docker Desktop',
            description: 'MobSF runs inside a Docker container. Install Docker Desktop first, then the scanner will auto-start the MobSF container.',
            installCommands: [
              'winget install Docker.DockerDesktop',
            ],
            docsUrl: 'https://docs.docker.com/desktop/install/windows-install/',
          ),
        );
      }
      final containerKey = await _fetchApiKeyFromContainer();
      if (containerKey != null) {
        return AvailabilityCheck(
          available: true,
          message: 'MobSF container detected. API key auto-retrieved.',
        );
      }
      return AvailabilityCheck(
        available: false,
        message: 'MobSF container not running. Start it and the API key will be auto-detected.',
        installInstructions: const InstallInstructions(
          toolName: 'MobSF (Docker)',
          description: 'Start the MobSF Docker container. The scanner will auto-fetch the API key on next check.',
          installCommands: [
            'docker run -d --name mobsf -p 8000:8000 opensecurity/mobile-security-framework-mobsf:latest',
          ],
          docsUrl: 'https://mobsf.github.io/docs/',
        ),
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
      final dockerAvailable = await _checkDocker();
      if (!dockerAvailable) {
        return AvailabilityCheck(
          available: false,
          message: 'MobSF not reachable and Docker not found.',
          installInstructions: const InstallInstructions(
            toolName: 'Docker Desktop',
            description: 'Docker is required to run MobSF. Install Docker Desktop, then the scanner will handle the rest.',
            installCommands: [
              'winget install Docker.DockerDesktop',
            ],
            docsUrl: 'https://docs.docker.com/desktop/install/windows-install/',
          ),
        );
      }
      return AvailabilityCheck(
        available: false,
        message: 'MobSF not reachable at $_baseUrl. The container may not be running.',
        installInstructions: const InstallInstructions(
          toolName: 'MobSF (Docker)',
          description: 'Start or restart the MobSF Docker container.',
          installCommands: [
            'docker run -d --name mobsf -p 8000:8000 opensecurity/mobile-security-framework-mobsf:latest',
            'docker restart mobsf',
          ],
          docsUrl: 'https://mobsf.github.io/docs/',
        ),
      );
    }
  }

  Future<bool> _checkDocker() async {
    try {
      final result = await Process.run('docker', ['--version'], runInShell: true);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _fetchApiKeyFromContainer() async {
    try {
      final result = await Process.run(
        'docker',
        ['exec', 'mobsf', 'cat', '/home/mobsf/.MobSF/secret'],
        runInShell: true,
      );
      if (result.exitCode == 0) {
        final key = result.stdout.toString().trim();
        if (key.isNotEmpty && key.length > 10) return key;
      }
    } catch (_) {}

    try {
      final result = await Process.run(
        'docker',
        ['logs', 'mobsf'],
        runInShell: true,
      );
      if (result.exitCode == 0) {
        final logs = result.stdout.toString();
        final match = RegExp(r'API Key\s*:\s*([a-f0-9]{32,})').firstMatch(logs);
        if (match != null) return match.group(1);
        final match2 = RegExp(r'api_key["\s:=]+([a-f0-9]{32,})').firstMatch(logs);
        if (match2 != null) return match2.group(1);
      }
    } catch (_) {}

    return null;
  }

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    final target = ctx.target as ApkFileTarget;
    try {
      var effectiveKey = _apiKey;
      if (effectiveKey == null || effectiveKey.isEmpty) {
        yield ScanProgress(0.02, phase: 'Fetching MobSF API key');
        effectiveKey = await _fetchApiKeyFromContainer();
        if (effectiveKey == null) {
          yield ScanLog('Could not auto-fetch API key. Start the container first.', level: LogLevel.error);
          yield ScanCompleted(ScannerOutcome(
            scannerName: _name,
            status: ScannerStatus.failed,
            duration: DateTime.now().difference(started),
            errorMessage: 'No API key available',
          ));
          return;
        }
        yield ScanLog('API key auto-retrieved from container');
      }

      yield ScanProgress(0.05, phase: 'Uploading to MobSF');
      String uploadHash;
      try {
        uploadHash = await _upload(target.absolutePath, effectiveKey);
      } on DioException catch (e) {
        if (e.response?.statusCode == 401) {
          yield ScanLog('API key rejected (401). Re-fetching from container...', level: LogLevel.warn);
          effectiveKey = await _fetchApiKeyFromContainer();
          if (effectiveKey != null) {
            uploadHash = await _upload(target.absolutePath, effectiveKey);
          } else {
            yield ScanLog('Failed to re-fetch API key. Restart the container: docker restart mobsf', level: LogLevel.error);
            yield ScanCompleted(ScannerOutcome(
              scannerName: _name,
              status: ScannerStatus.failed,
              duration: DateTime.now().difference(started),
              errorMessage: 'Invalid API key',
            ));
            return;
          }
        } else {
          rethrow;
        }
      }
      yield ScanLog('MobSF upload hash: $uploadHash');

      yield ScanProgress(0.30, phase: 'Running static scan');
      await _scan(uploadHash, effectiveKey);

      yield ScanProgress(0.75, phase: 'Fetching report');
      final report = await _report(uploadHash, effectiveKey);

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

  Future<String> _upload(String path, String apiKey) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(path, filename: p.basename(path)),
    });
    final r = await _dio.post(
      '$_baseUrl/api/v1/upload',
      data: form,
      options: Options(headers: {'Authorization': apiKey}),
    );
    final hash = (r.data as Map?)?['hash'] as String?;
    if (hash == null || hash.isEmpty) {
      throw StateError('MobSF upload returned no hash');
    }
    return hash;
  }

  Future<void> _scan(String hash, String apiKey) async {
    await _dio.post(
      '$_baseUrl/api/v1/scan',
      data: FormData.fromMap({'hash': hash}),
      options: Options(headers: {'Authorization': apiKey}),
    );
  }

  Future<Map<String, dynamic>> _report(String hash, String apiKey) async {
    final r = await _dio.post(
      '$_baseUrl/api/v1/report_json',
      data: FormData.fromMap({'hash': hash}),
      options: Options(headers: {'Authorization': apiKey}),
    );
    final data = r.data;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    throw StateError('Unexpected MobSF report payload type: ${data.runtimeType}');
  }

}
