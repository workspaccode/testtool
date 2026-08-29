import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;

import '../core/paths.dart';
import '../scanners/base/subprocess_runner.dart';
import 'plugin_registry.dart';

/// Install record persisted in Hive box 'plugins_v1'.
class InstalledPlugin {
  const InstalledPlugin({
    required this.name,
    required this.version,
    required this.sourceUrl,
    required this.installDir,
    required this.installedAt,
    required this.installMethod,
  });

  final String name;
  final String version;
  final String sourceUrl;
  final String installDir;
  final DateTime installedAt;

  /// 'git' or 'zip'.
  final String installMethod;

  Map<String, dynamic> toJson() => {
    'name': name,
    'version': version,
    'sourceUrl': sourceUrl,
    'installDir': installDir,
    'installedAt': installedAt.toIso8601String(),
    'installMethod': installMethod,
  };

  static InstalledPlugin? fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String?;
    final sourceUrl = json['sourceUrl'] as String?;
    final installDir = json['installDir'] as String?;
    if (name == null || sourceUrl == null || installDir == null) return null;
    return InstalledPlugin(
      name: name,
      version: json['version'] as String? ?? '0.0.0',
      sourceUrl: sourceUrl,
      installDir: installDir,
      installedAt:
          DateTime.tryParse(json['installedAt'] as String? ?? '') ??
          DateTime.now(),
      installMethod: json['installMethod'] as String? ?? 'git',
    );
  }
}

/// Thrown with a user-presentable message when installation fails.
class PluginInstallException implements Exception {
  const PluginInstallException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Installs plugins from GitHub URLs into `<appData>/plugins/<repoName>`,
/// registers their manifest, and tracks install state in Hive.
///
/// GitHub-only by design: hosts outside github.com are rejected so a
/// manifest can never be pulled from an arbitrary user-supplied server.
class PluginInstallService {
  PluginInstallService({required this.registry, required this.runner});

  final PluginRegistry registry;
  final SubprocessRunner runner;

  static const boxName = 'plugins_v1';

  Directory get pluginsDir =>
      Directory(p.join(AppPaths.instance.appData.path, 'plugins'));

  /// Installs a plugin from a GitHub repo URL.
  ///
  /// Clones with `git clone --depth 1`; when git is unavailable falls back to
  /// downloading the repo zip via codeload. [onProgress] receives short
  /// status lines for the UI.
  Future<InstalledPlugin> installFromGitUrl(
    String url, {
    void Function(String line)? onProgress,
  }) async {
    void say(String line) => onProgress?.call(line);

    final uri = _validateGithubUrl(url);
    final repoName = _sanitizeRepoName(_repoNameOf(uri));
    final dir = Directory(p.join(pluginsDir.path, repoName));
    if (dir.existsSync()) {
      throw PluginInstallException(
        'A plugin directory "$repoName" already exists — uninstall it first.',
      );
    }
    await pluginsDir.create(recursive: true);

    // Prefer a real clone; fall back to the zipball when git is missing.
    if (await runner.isAvailable('git')) {
      say('Cloning ${uri.toString()} …');
      final res = await runner.run('git', [
        'clone',
        '--depth',
        '1',
        uri.toString(),
        dir.path,
      ], timeout: const Duration(minutes: 3));
      if (!res.ok) {
        await _deleteQuietly(dir);
        throw PluginInstallException(
          'git clone failed: ${res.stderr.trim().isEmpty ? 'exit ${res.exitCode}' : res.stderr.trim()}',
        );
      }
      return _registerFromDir(dir, uri.toString(), 'git', say);
    }

    say('git not found — downloading zip …');
    return _installFromZip(uri, repoName, dir, say);
  }

  Future<InstalledPlugin> _installFromZip(
    Uri uri,
    String repoName,
    Directory dir,
    void Function(String) say,
  ) async {
    final zipPath = p.join(AppPaths.instance.temp.path, 'plugin-$repoName.zip');
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(minutes: 3),
        followRedirects: true,
      ),
    );
    try {
      // Try the default branch names in order.
      Object? lastError;
      for (final branch in const ['main', 'master']) {
        final zipUrl = uri.replace(
          scheme: 'https',
          host: 'codeload.github.com',
          path: '${uri.path}/zip/refs/heads/$branch',
          query: '',
          fragment: '',
        );
        try {
          await dio.download(zipUrl.toString(), zipPath);
          lastError = null;
          break;
        } catch (e) {
          lastError = e;
        }
      }
      if (lastError != null) {
        throw PluginInstallException('Download failed: $lastError');
      }

      say('Extracting …');
      final archive = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
      if (archive.files.isEmpty) {
        throw PluginInstallException('Downloaded zip is empty.');
      }
      // GitHub zips wrap everything in <repo>-<branch>/.
      final topDir = p.split(archive.files.first.name).first;
      for (final file in archive.files) {
        if (!file.isFile) continue;
        final rel = p.relative(file.name, from: topDir);
        if (rel.startsWith('..')) continue;
        final dest = File(p.join(dir.path, rel));
        await dest.parent.create(recursive: true);
        await dest.writeAsBytes(file.content);
      }
      final record = await _registerFromDir(dir, uri.toString(), 'zip', say);
      return record;
    } finally {
      try {
        File(zipPath).deleteSync();
      } catch (_) {
        // Temp cleanup is best-effort.
      }
    }
  }

  Future<InstalledPlugin> _registerFromDir(
    Directory dir,
    String sourceUrl,
    String method,
    void Function(String) say,
  ) async {
    final manifest = await _manifestFromDir(dir);
    if (manifest == null) {
      await _deleteQuietly(dir);
      throw PluginInstallException(
        'No plugin.yaml / plugin.yml found in the repository root.',
      );
    }

    // A manifest must not claim a name that collides with another install.
    final existing = registry.plugins
        .where((p0) => p0.name == manifest.name)
        .toList();
    if (existing.isNotEmpty) {
      await _deleteQuietly(dir);
      throw PluginInstallException(
        'A plugin named "${manifest.name}" is already installed.',
      );
    }

    registry.addManifest(manifest);
    final record = InstalledPlugin(
      name: manifest.name,
      version: manifest.version,
      sourceUrl: sourceUrl,
      installDir: dir.path,
      installedAt: DateTime.now(),
      installMethod: method,
    );
    await _persist(record);
    say(
      'Installed ${manifest.name} ${manifest.version} '
      '(${manifest.agentTools.length} agent tool(s))',
    );
    return record;
  }

  /// Removes a plugin: install dir, registry entry, Hive record.
  Future<void> uninstall(String name) async {
    InstalledPlugin? record;
    for (final r in installed) {
      if (r.name == name) {
        record = r;
        break;
      }
    }
    if (record != null) {
      await _deleteQuietly(Directory(record.installDir));
    } else {
      // Fallback: dir named after the plugin.
      await _deleteQuietly(Directory(p.join(pluginsDir.path, name)));
    }
    registry.removeByName(name);
    try {
      final box = await Hive.openBox<String>(boxName);
      await box.delete(name);
    } catch (_) {
      // Best-effort.
    }
  }

  /// All persisted install records.
  List<InstalledPlugin> get installed {
    try {
      final box = Hive.box<String>(boxName);
      if (!box.isOpen) return const [];
      return box.values
          .map((raw) {
            try {
              return InstalledPlugin.fromJson(
                jsonDecode(raw) as Map<String, dynamic>,
              );
            } catch (_) {
              return null;
            }
          })
          .whereType<InstalledPlugin>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  // ── Internals ──

  Uri _validateGithubUrl(String url) {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        uri.scheme != 'https' ||
        uri.host != 'github.com') {
      throw PluginInstallException(
        'Only https://github.com repository URLs are supported.',
      );
    }
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length < 2) {
      throw PluginInstallException(
        'URL must point at a repository: https://github.com/<owner>/<repo>',
      );
    }
    return uri;
  }

  String _repoNameOf(Uri uri) =>
      uri.pathSegments.where((s) => s.isNotEmpty).toList()[1];

  /// Strips everything outside [A-Za-z0-9-_] so a crafted URL can never
  /// escape the plugins dir (no '..'/separators/absolute names).
  String _sanitizeRepoName(String name) {
    final clean = name.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    if (clean.isEmpty) {
      throw PluginInstallException('Invalid repository name in URL.');
    }
    return clean;
  }

  Future<PluginManifest?> _manifestFromDir(Directory dir) async {
    for (final candidate in const ['plugin.yaml', 'plugin.yml']) {
      final f = File(p.join(dir.path, candidate));
      if (await f.exists()) {
        return PluginManifest.fromYaml(await f.readAsString(), f.path);
      }
    }
    // One level deep for repos that keep manifests in a subdir.
    for (final sub in dir.listSync(followLinks: false).whereType<Directory>()) {
      final base = p.basename(sub.path);
      if (base == '.git' || base == 'node_modules') continue;
      for (final candidate in const ['plugin.yaml', 'plugin.yml']) {
        final f = File(p.join(sub.path, candidate));
        if (await f.exists()) {
          return PluginManifest.fromYaml(await f.readAsString(), f.path);
        }
      }
    }
    return null;
  }

  Future<void> _persist(InstalledPlugin record) async {
    try {
      final box = await Hive.openBox<String>(boxName);
      await box.put(record.name, jsonEncode(record.toJson()));
    } catch (_) {
      // Persistence is best-effort; the install itself already succeeded.
    }
  }

  Future<void> _deleteQuietly(Directory dir) async {
    try {
      if (dir.existsSync()) await dir.delete(recursive: true);
    } catch (_) {
      // Locked files on Windows — leave behind, uninstall still deregisters.
    }
  }
}
