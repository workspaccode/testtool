import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;

import '../data/adb/adb_client.dart';
import '../data/osv/osv_cache.dart';
import '../data/osv/osv_client.dart';
import '../services/ai/ai_service.dart';
import '../orchestrator/progress_bus.dart';
import '../orchestrator/scan_orchestrator.dart';
import '../plugins/plugin_install_service.dart';
import '../plugins/plugin_registry.dart';
import '../scanners/base/subprocess_runner.dart';
import '../scanners/live_device/live_device_scanner.dart';
import '../scanners/mast_apktool/apktool_scanner.dart';
import '../scanners/mast_mobsf/mobsf_scanner.dart';
import '../scanners/mast_permission/permission_crossref_scanner.dart';
import '../scanners/dast_network/network_security_prober_scanner.dart';
import '../scanners/host_audit/host_audit_scanner.dart';
import '../scanners/project_manifest/project_manifest_scanner.dart';
import '../scanners/registry.dart';
import '../scanners/sast_dart_analyzer/dart_analyzer_scanner.dart';
import '../scanners/sast_semgrep/semgrep_scanner.dart';
import '../scanners/sca_license/license_check_scanner.dart';
import '../scanners/sca_pubspec/sca_pubspec_scanner.dart';
import '../scanners/uiux/uiux_scanner.dart';
import 'paths.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies() async {
  final paths = await AppPaths.init();
  getIt.registerSingleton<AppPaths>(paths);

  Hive.init(paths.cache.path);
  OsvCache cache;
  try {
    cache = await OsvCache.open();
  } catch (_) {
    // First failure: use Hive's own API to safely close handles then delete.
    try {
      await Hive.deleteBoxFromDisk(OsvCache.boxName);
      cache = await OsvCache.open();
    } catch (_) {
      // Final fallback: the box file is locked by another OS process.
      // Open a fresh box with a unique name so the app always starts.
      cache = await OsvCache.openFresh();
    }
  }
  getIt.registerSingleton<OsvCache>(cache);

  final osv = OsvClient(cache: cache);
  getIt.registerSingleton<OsvClient>(osv);

  final ai = await AiService.init();
  getIt.registerSingleton<AiService>(ai);

  final runner = SubprocessRunner();
  getIt.registerSingleton<SubprocessRunner>(runner);

  final adb = AdbClient(runner);
  getIt.registerSingleton<AdbClient>(adb);

  // Plugins: scan the install dir so previously installed (cloned) plugins
  // contribute agent tools + scanners again on this startup.
  final plugins = PluginRegistry();
  final pluginsDir = Directory(p.join(paths.appData.path, 'plugins'));
  await plugins.discoverPlugins(pluginsDir.path);
  getIt.registerSingleton<PluginRegistry>(plugins);
  getIt.registerSingleton<PluginInstallService>(
    PluginInstallService(registry: plugins, runner: runner),
  );

  final registry = ScannerRegistry();
  registry.register(() => ScaPubspecScanner(getIt<OsvClient>()));
  registry.register(() => LicenseCheckScanner());
  registry.register(() => DartAnalyzerScanner());
  registry.register(() => SemgrepScanner(getIt<SubprocessRunner>()));
  registry.register(() => ApktoolScanner(getIt<SubprocessRunner>()));
  registry.register(() => MobsfScanner());
  registry.register(
    () => LiveDeviceScanner(getIt<AdbClient>(), getIt<SubprocessRunner>()),
  );
  registry.register(() => UiUxScanner());
  registry.register(() => ProjectManifestScanner());
  registry.register(() => HostAuditScanner());
  registry.register(() => PermissionCrossRefScanner());
  registry.register(() => NetworkSecurityProberScanner());
  getIt.registerSingleton<ScannerRegistry>(registry);

  final bus = ProgressBus();
  getIt.registerSingleton<ProgressBus>(bus);

  getIt.registerSingleton<ScanOrchestrator>(ScanOrchestrator(registry, bus));
}
