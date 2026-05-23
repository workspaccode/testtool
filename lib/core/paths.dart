import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppPaths {
  AppPaths._(this.appData, this.cache, this.temp, this.bin);

  final Directory appData;
  final Directory cache;
  final Directory temp;
  final Directory bin;

  static AppPaths? _instance;
  static AppPaths get instance {
    final i = _instance;
    if (i == null) {
      throw StateError('AppPaths not initialized â€” call AppPaths.init() first');
    }
    return i;
  }

  static Future<AppPaths> init() async {
    final support = await getApplicationSupportDirectory();
    final cacheDir = await getApplicationCacheDirectory();
    final tempDir = await getTemporaryDirectory();
    final root = Directory(p.join(support.path, 'secureapps'));
    final cache = Directory(p.join(cacheDir.path, 'secureapps'));
    final bin = Directory(p.join(root.path, 'bin'));
    for (final d in [root, cache, bin]) {
      if (!await d.exists()) await d.create(recursive: true);
    }
    _instance = AppPaths._(root, cache, tempDir, bin);
    return _instance!;
  }
}

