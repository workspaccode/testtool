import 'dart:io';

class SystemProxyConfig {
  bool _isSet = false;

  bool get isSet => _isSet;

  Future<void> enable(String host, int port) async {
    if (Platform.isWindows) {
      _setWindowsProxy(host, port);
    } else if (Platform.isMacOS) {
      await _setMacOsProxy(host, port);
    } else if (Platform.isLinux) {
      await _setLinuxProxy(host, port);
    }
    _isSet = true;
  }

  Future<void> disable() async {
    if (!_isSet) return;
    if (Platform.isWindows) {
      _clearWindowsProxy();
    } else if (Platform.isMacOS) {
      await _unsetMacOsProxy();
    } else if (Platform.isLinux) {
      await _unsetLinuxProxy();
    }
    _isSet = false;
  }

  // ── Windows ────────────────────────────────────────────────
  void _setWindowsProxy(String host, int port) {
    final proxy = '$host:$port';
    Process.runSync('reg', [
      'add',
      'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
      '/v',
      'ProxyServer',
      '/t',
      'REG_SZ',
      '/d',
      proxy,
      '/f',
    ]);
    Process.runSync('reg', [
      'add',
      'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
      '/v',
      'ProxyEnable',
      '/t',
      'REG_DWORD',
      '/d',
      '1',
      '/f',
    ]);
  }

  void _clearWindowsProxy() {
    Process.runSync('reg', [
      'add',
      'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
      '/v',
      'ProxyEnable',
      '/t',
      'REG_DWORD',
      '/d',
      '0',
      '/f',
    ]);
    // Clear the proxy server value so it doesn't linger
    Process.runSync('reg', [
      'delete',
      'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
      '/v',
      'ProxyServer',
      '/f',
    ]);
  }

  // ── macOS ──────────────────────────────────────────────────
  Future<void> _setMacOsProxy(String host, int port) async {
    for (final svc in ['Wi-Fi', 'Ethernet', 'USB 10/100/1000 LAN']) {
      await Process.run('networksetup', [
        '-setwebproxy',
        svc,
        host,
        '$port',
      ]);
      await Process.run('networksetup', [
        '-setsecurewebproxy',
        svc,
        host,
        '$port',
      ]);
    }
  }

  Future<void> _unsetMacOsProxy() async {
    for (final svc in ['Wi-Fi', 'Ethernet', 'USB 10/100/1000 LAN']) {
      await Process.run('networksetup', ['-setwebproxystate', svc, 'off']);
      await Process.run('networksetup', [
        '-setsecurewebproxystate',
        svc,
        'off',
      ]);
    }
  }

  // ── Linux ──────────────────────────────────────────────────
  Future<void> _setLinuxProxy(String host, int port) async {
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy',
      'mode',
      'manual',
    ]);
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy.http',
      'host',
      host,
    ]);
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy.http',
      'port',
      '$port',
    ]);
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy.https',
      'host',
      host,
    ]);
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy.https',
      'port',
      '$port',
    ]);
  }

  Future<void> _unsetLinuxProxy() async {
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy',
      'mode',
      'none',
    ]);
  }
}
