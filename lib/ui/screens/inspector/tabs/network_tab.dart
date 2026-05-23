import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/proxy_providers.dart';
import '../../../../services/proxy/proxy_service.dart';
import '../../../../services/proxy/traffic_record.dart';
import 'network/network_control_bar.dart';
import 'network/traffic_list.dart';
import 'network/traffic_detail.dart';

class NetworkTab extends ConsumerStatefulWidget {
  const NetworkTab({super.key});

  @override
  ConsumerState<NetworkTab> createState() => _NetworkTabState();
}

class _NetworkTabState extends ConsumerState<NetworkTab> {
  TrafficRecord? _selected;

  @override
  Widget build(BuildContext context) {
    final proxyActive = ref.watch(proxyActiveProvider);
    final proxyState = ref.watch(proxyStateProvider);
    final recordsAsync = ref.watch(proxyRecordsProvider);

    final records = recordsAsync.valueOrNull ?? [];

    return Column(
      children: [
        NetworkControlBar(
          isActive: proxyActive,
          state: proxyState.valueOrNull ?? ProxyState.stopped,
          onToggle: _onToggleProxy,
          onClear: () {
            ref.read(proxyServiceProvider).clear();
            setState(() => _selected = null);
          },
          recordCount: records.length,
        ),
        const Divider(height: 1),
        Expanded(
          child: _selected == null
              ? TrafficList(
                  records: records,
                  onSelect: (r) => setState(() => _selected = r),
                )
              : TrafficDetail(
                  record: _selected!,
                  onBack: () => setState(() => _selected = null),
                ),
        ),
      ],
    );
  }

  Future<void> _onToggleProxy(bool enable) async {
    final svc = ref.read(proxyServiceProvider);
    final config = ref.read(systemProxyConfigProvider);
    final port = ref.read(proxyPortProvider);

    if (enable) {
      await svc.start(port: port);
      await config.enable('127.0.0.1', port);
    } else {
      await config.disable();
      await svc.stop();
    }
    ref.read(proxyActiveProvider.notifier).state = enable;
  }
}
