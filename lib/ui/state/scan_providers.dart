import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di.dart';
import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../orchestrator/progress_bus.dart';
import '../../orchestrator/scan_orchestrator.dart';

final progressBusProvider = Provider<ProgressBus>(
  (ref) => getIt<ProgressBus>(),
);

final orchestratorProvider = Provider<ScanOrchestrator>(
  (ref) => getIt<ScanOrchestrator>(),
);

final activeTargetProvider = StateProvider<ScanTarget?>((ref) => null);

final progressStreamProvider = StreamProvider<ScannerProgressEvent>((ref) {
  return ref.watch(progressBusProvider).stream;
});

final scanRunnerProvider = FutureProvider.autoDispose<ScanResult?>((ref) async {
  final target = ref.watch(activeTargetProvider);
  if (target == null) return null;
  final orch = ref.watch(orchestratorProvider);
  return orch.run(target);
});

final latestResultProvider = StateProvider<ScanResult?>((ref) => null);
