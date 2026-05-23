import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/proxy/proxy_service.dart';
import '../../services/proxy/system_proxy_config.dart';
import '../../services/proxy/traffic_record.dart';

final proxyServiceProvider = Provider<ProxyService>((ref) {
  final svc = ProxyService();
  ref.onDispose(() => svc.dispose());
  return svc;
});

final systemProxyConfigProvider = Provider<SystemProxyConfig>((ref) {
  return SystemProxyConfig();
});

final proxyStateProvider = StreamProvider<ProxyState>((ref) {
  final svc = ref.watch(proxyServiceProvider);
  return svc.stateStream;
});

final proxyRecordsProvider = StreamProvider<List<TrafficRecord>>((ref) {
  final svc = ref.watch(proxyServiceProvider);
  return svc.trafficStream.map((_) => svc.records);
});

final proxyActiveProvider = StateProvider<bool>((ref) => false);

final proxyPortProvider = StateProvider<int>((ref) => 8888);
