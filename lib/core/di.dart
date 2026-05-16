import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/adapters.dart';

import '../data/osv/osv_cache.dart';
import '../data/osv/osv_client.dart';
import '../orchestrator/progress_bus.dart';
import '../orchestrator/scan_orchestrator.dart';
import '../scanners/registry.dart';
import '../scanners/sca_pubspec/sca_pubspec_scanner.dart';
import 'paths.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies() async {
  final paths = await AppPaths.init();
  getIt.registerSingleton<AppPaths>(paths);

  await Hive.initFlutter(paths.cache.path);
  final cache = await OsvCache.open();
  getIt.registerSingleton<OsvCache>(cache);

  final osv = OsvClient(cache: cache);
  getIt.registerSingleton<OsvClient>(osv);

  final registry = ScannerRegistry();
  registry.register(() => ScaPubspecScanner(getIt<OsvClient>()));
  getIt.registerSingleton<ScannerRegistry>(registry);

  final bus = ProgressBus();
  getIt.registerSingleton<ProgressBus>(bus);

  getIt.registerSingleton<ScanOrchestrator>(ScanOrchestrator(registry, bus));
}
