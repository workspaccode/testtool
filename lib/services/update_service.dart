import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';

import '../core/logging.dart';

class ReleaseInfo {
  const ReleaseInfo({
    required this.tag,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.publishedAt,
    required this.downloadUrl,
  });
  final String tag;
  final String name;
  final String body;
  final String htmlUrl;
  final DateTime publishedAt;
  final String? downloadUrl;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    this.release,
  });
  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final ReleaseInfo? release;
}

/// GitHub Releases-based update checker.
///
/// Queries the GitHub REST API for the repo's latest release, compares
/// `tag_name` against the current `version` from pubspec via package_info_plus,
/// and surfaces a dialog with release notes + download link.
///
/// Why not the `auto_updater` package directly: that package needs an Appcast
/// XML feed hosted somewhere (GitHub Releases doesn't generate one by default).
/// For a 1-binary Windows app the GitHub API + browser-download approach is
/// simpler and avoids signing infrastructure.
class UpdateService {
  UpdateService({
    Dio? dio,
    this.owner = 'workspaccode',
    this.repo = 'testtool',
    String? assetSuffix,
  })  : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 12),
              headers: {'Accept': 'application/vnd.github+json'},
            )),
        _assetSuffix = assetSuffix ?? '.msix';

  final Dio _dio;
  final String owner;
  final String repo;
  final String _assetSuffix;

  Future<UpdateCheckResult> checkForUpdate() async {
    final info = await PackageInfo.fromPlatform();
    final current = info.version;

    final url = 'https://api.github.com/repos/$owner/$repo/releases/latest';
    Response r;
    try {
      r = await _dio.get(url);
    } on DioException catch (e) {
      // 404 → no releases yet; treat as "no update available" rather than error.
      if (e.response?.statusCode == 404) {
        return UpdateCheckResult(
          currentVersion: current,
          latestVersion: current,
          hasUpdate: false,
        );
      }
      rethrow;
    }

    final data = (r.data as Map).cast<String, dynamic>();
    final tag = (data['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^[vV]'), '');
    if (tag.isEmpty) {
      return UpdateCheckResult(
        currentVersion: current,
        latestVersion: current,
        hasUpdate: false,
      );
    }

    final body = data['body'] as String? ?? '';
    final name = data['name'] as String? ?? tag;
    final htmlUrl = data['html_url'] as String? ?? '';
    final publishedAt = DateTime.tryParse(data['published_at'] as String? ?? '') ?? DateTime.now();

    String? assetUrl;
    final assets = (data['assets'] as List?) ?? const [];
    for (final a in assets) {
      if (a is Map) {
        final aName = a['name'] as String? ?? '';
        if (aName.toLowerCase().endsWith(_assetSuffix.toLowerCase())) {
          assetUrl = a['browser_download_url'] as String?;
          break;
        }
      }
    }
    assetUrl ??= htmlUrl;

    final hasUpdate = _isNewer(tag, current);
    log.i('Update check: current=$current, latest=$tag, hasUpdate=$hasUpdate');

    return UpdateCheckResult(
      currentVersion: current,
      latestVersion: tag,
      hasUpdate: hasUpdate,
      release: ReleaseInfo(
        tag: tag,
        name: name,
        body: body,
        htmlUrl: htmlUrl,
        publishedAt: publishedAt,
        downloadUrl: assetUrl,
      ),
    );
  }

  bool _isNewer(String remote, String local) {
    try {
      final r = Version.parse(remote);
      final l = Version.parse(local);
      return r > l;
    } catch (_) {
      // Fall back to lexicographic compare if either side isn't strict semver.
      return remote.compareTo(local) > 0;
    }
  }
}
