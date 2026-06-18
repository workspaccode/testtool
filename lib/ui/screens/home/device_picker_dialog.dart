import 'package:flutter/material.dart';

import '../../../core/di.dart';
import '../../../data/adb/adb_client.dart';

class DevicePickerResult {
  const DevicePickerResult({required this.serial, required this.packageName});
  final String serial;
  final String packageName;
}

Future<DevicePickerResult?> showDevicePickerDialog(BuildContext context) {
  return showDialog<DevicePickerResult>(
    context: context,
    builder: (_) => const _DevicePickerDialog(),
  );
}

class _DevicePickerDialog extends StatefulWidget {
  const _DevicePickerDialog();

  @override
  State<_DevicePickerDialog> createState() => _DevicePickerDialogState();
}

class _DevicePickerDialogState extends State<_DevicePickerDialog> {
  final _adb = getIt<AdbClient>();
  bool _loading = true;
  String? _error;
  List<AdbDevice> _devices = const [];
  AdbDevice? _selectedDevice;
  String _deviceInfo = '';
  bool _loadingPackages = false;
  List<String> _packages = const [];
  String _filter = '';
  String? _selectedPackage;

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _loadDevices();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadDevices() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!await _adb.isAvailable()) {
        setState(() {
          _loading = false;
          _error =
              'adb not found in PATH. Install via: winget install Google.PlatformTools';
        });
        return;
      }
      final devices = await _adb.listDevices();
      setState(() {
        _loading = false;
        _devices = devices;
      });
      if (devices.length == 1 && devices.first.isOnline) {
        _selectDevice(devices.first);
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _selectDevice(AdbDevice device) async {
    setState(() {
      _selectedDevice = device;
      _loadingPackages = true;
      _packages = const [];
      _selectedPackage = null;
      _deviceInfo = '';
    });
    try {
      final info = await _adb.getDeviceInfo(device.serial);
      final pkgs = await _adb.listPackages(device.serial);
      pkgs.sort();
      setState(() {
        _deviceInfo = info;
        _packages = pkgs;
        _loadingPackages = false;
      });
    } catch (e) {
      setState(() {
        _loadingPackages = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter.isEmpty
        ? _packages
        : _packages.where((p) => p.toLowerCase().contains(_filter.toLowerCase())).toList();

    return AlertDialog(
      title: const Text('Select Live Device'),
      content: SizedBox(
        width: 560,
        height: 480,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline,
                            color: Theme.of(context).colorScheme.error, size: 48),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _loadDevices,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Text('Devices:'),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Refresh',
                            icon: const Icon(Icons.refresh),
                            onPressed: _loadDevices,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (_devices.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'No devices connected. Attach via USB and enable USB debugging.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: _devices
                              .map((d) => ChoiceChip(
                                    label: Text('${d.serial} (${d.state})'),
                                    selected: _selectedDevice?.serial == d.serial,
                                    onSelected: d.isOnline ? (_) => _selectDevice(d) : null,
                                  ))
                              .toList(),
                        ),
                      if (_deviceInfo.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(_deviceInfo, style: const TextStyle(fontSize: 11)),
                      ],
                      const Divider(height: 24),
                      if (_selectedDevice == null)
                        const Expanded(
                          child: Center(child: Text('Select a device first')),
                        )
                      else if (_loadingPackages)
                        const Expanded(child: Center(child: CircularProgressIndicator()))
                      else ...[
                        Text('Packages on device (${_packages.length})'),
                        const SizedBox(height: 4),
                        TextField(
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Filter packages',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => setState(() => _filter = v),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: RadioGroup<String>(
                            groupValue: _selectedPackage,
                            onChanged: (v) => setState(() => _selectedPackage = v),
                            child: Scrollbar(
                              controller: _scrollController,
                              thumbVisibility: true,
                              child: ListView.builder(
                                controller: _scrollController,
                                itemCount: filtered.length,
                                itemBuilder: (_, i) {
                                  final pkg = filtered[i];
                                  return RadioListTile<String>(
                                    dense: true,
                                    title: Text(
                                      pkg,
                                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                                    ),
                                    value: pkg,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: (_selectedDevice != null && _selectedPackage != null)
              ? () => Navigator.of(context).pop(DevicePickerResult(
                    serial: _selectedDevice!.serial,
                    packageName: _selectedPackage!,
                  ))
              : null,
          child: const Text('Scan'),
        ),
      ],
    );
  }
}
