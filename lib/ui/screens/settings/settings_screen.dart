import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app.dart';
import '../../../core/di.dart';
import '../../../core/paths.dart';
import '../../../data/osv/osv_cache.dart';
import '../../../scanners/base/subprocess_runner.dart';
import '../../../services/update_service.dart';
import 'update_dialog.dart';

class EscapeIntent extends Intent {
  const EscapeIntent();
}

class _ToolCheck {
  const _ToolCheck({required this.binary, required this.label, required this.install, required this.docs});
  final String binary;
  final String label;
  final String install;
  final String docs;
}

const _checks = [
  _ToolCheck(
    binary: 'semgrep',
    label: 'semgrep (SAST extra rules)',
    install: 'pipx install semgrep',
    docs: 'https://semgrep.dev/docs/getting-started/',
  ),
  _ToolCheck(
    binary: 'adb',
    label: 'adb (live device scan)',
    install: 'winget install Google.PlatformTools',
    docs: 'https://developer.android.com/tools/adb',
  ),
  _ToolCheck(
    binary: 'aapt2',
    label: 'aapt2 (manifest decode)',
    install: 'Included with Android SDK build-tools',
    docs: 'https://developer.android.com/tools/aapt2',
  ),
  _ToolCheck(
    binary: 'apktool',
    label: 'apktool (deep APK decode)',
    install: 'Download apktool.jar + .bat wrapper',
    docs: 'https://apktool.org/docs/install/',
  ),
  _ToolCheck(
    binary: 'docker',
    label: 'docker (MobSF host)',
    install: 'winget install Docker.DockerDesktop',
    docs: 'https://docs.docker.com/desktop/install/windows-install/',
  ),
  _ToolCheck(
    binary: 'git',
    label: 'git (Git URL scan)',
    install: 'winget install Git.Git',
    docs: 'https://git-scm.com/downloads',
  ),
];

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _runner = getIt<SubprocessRunner>();
  final _paths = getIt<AppPaths>();
  late OsvCache _osvCache;
  Map<String, bool> _availability = {};
  bool _probing = true;
  int _cacheEntries = 0;
  bool _checkingUpdate = false;
  DateTime? _lastUpdateCheck;

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _osvCache = getIt<OsvCache>();
    _probe();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _probe() async {
    setState(() => _probing = true);
    final results = <String, bool>{};
    for (final c in _checks) {
      results[c.binary] = await _runner.isAvailable(c.binary);
    }
    setState(() {
      _availability = results;
      _cacheEntries = _osvCache.length;
      _probing = false;
    });
  }

  Future<void> _clearCache() async {
    await _osvCache.clear();
    setState(() => _cacheEntries = _osvCache.length);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('OSV cache cleared')));
  }

  Future<void> _checkUpdate() async {
    setState(() => _checkingUpdate = true);
    try {
      final svc = UpdateService();
      final result = await svc.checkForUpdate();
      setState(() {
        _lastUpdateCheck = DateTime.now();
        _checkingUpdate = false;
      });
      if (!mounted) return;
      await showUpdateDialog(context, result);
    } catch (e) {
      setState(() => _checkingUpdate = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update check failed: $e')),
      );
    }
  }

  String _lastCheckLabel() {
    if (_lastUpdateCheck == null) return 'Not checked yet';
    final t = _lastUpdateCheck!;
    return 'Last checked ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final mobsfKey = Platform.environment['VIBEYARD_MOBSF_KEY'];
    final mobsfUrl = Platform.environment['VIBEYARD_MOBSF_URL'] ?? 'http://127.0.0.1:8000';

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.escape): const EscapeIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          EscapeIntent: CallbackAction<EscapeIntent>(
            onInvoke: (_) {
              context.pop();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Settings'),
              actions: [
                IconButton(
                  tooltip: 'Re-probe tools',
                  icon: const Icon(Icons.refresh),
                  onPressed: _probing ? null : _probe,
                ),
              ],
            ),
            body: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(20),
                children: [
          _section(context, 'Appearance'),
          ListTile(
            leading: const Icon(Icons.brightness_6),
            title: const Text('Theme'),
            subtitle: Text(themeMode == ThemeMode.dark ? 'Dark' : 'Light'),
            trailing: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode)),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode)),
              ],
              selected: {themeMode},
              onSelectionChanged: (s) =>
                  ref.read(themeModeProvider.notifier).state = s.first,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: const Text('Language'),
            subtitle: Text(locale.languageCode == 'ar' ? 'Ø§Ù„Ø¹Ø±Ø¨ÙŠØ©' : 'English'),
            trailing: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('EN')),
                ButtonSegment(value: 'ar', label: Text('AR')),
              ],
              selected: {locale.languageCode},
              onSelectionChanged: (s) =>
                  ref.read(localeProvider.notifier).state = Locale(s.first),
            ),
          ),
          const Divider(height: 32),
          _section(context, 'Scanner Tool Detection'),
          if (_probing)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            ..._checks.map(_toolRow),
          const Divider(height: 32),
          _section(context, 'MobSF'),
          ListTile(
            leading: const Icon(Icons.api),
            title: const Text('Endpoint'),
            subtitle: SelectableText(mobsfUrl),
          ),
          ListTile(
            leading: Icon(mobsfKey != null && mobsfKey.isNotEmpty
                ? Icons.vpn_key
                : Icons.key_off),
            title: const Text('API Key'),
            subtitle: Text(
              mobsfKey != null && mobsfKey.isNotEmpty
                  ? 'â€¢â€¢â€¢â€¢${mobsfKey.length > 4 ? mobsfKey.substring(mobsfKey.length - 4) : mobsfKey}'
                  : 'Not set. Define VIBEYARD_MOBSF_KEY env var, or scanner will try to read it from the running mobsf container.',
            ),
          ),
          const Divider(height: 32),
          _section(context, 'Storage'),
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: const Text('App data'),
            subtitle: SelectableText(_paths.appData.path),
          ),
          ListTile(
            leading: const Icon(Icons.cached),
            title: const Text('OSV.dev cache'),
            subtitle: Text('$_cacheEntries entries Â· 24h TTL'),
            trailing: TextButton.icon(
              icon: const Icon(Icons.delete_outline),
              label: const Text('Clear'),
              onPressed: _cacheEntries == 0 ? null : _clearCache,
            ),
          ),
          const Divider(height: 32),
          _section(context, 'Updates'),
          ListTile(
            leading: Icon(_checkingUpdate ? Icons.sync : Icons.system_update_alt),
            title: const Text('Check for updates'),
            subtitle: Text(_lastCheckLabel()),
            trailing: _checkingUpdate
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : FilledButton.tonal(
                    onPressed: _checkUpdate,
                    child: const Text('Check now'),
                  ),
          ),
          const Divider(height: 32),
          _section(context, 'About'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Secureapps'),
            subtitle: const Text('v0.1.0 Â· Local-first Flutter vulnerability scanner'),
          ),
        ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text(title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                )),
      );

  Widget _toolRow(_ToolCheck c) {
    final ok = _availability[c.binary] ?? false;
    return ListTile(
      leading: Icon(ok ? Icons.check_circle : Icons.cancel,
          color: ok ? Colors.green : Colors.redAccent),
      title: Text(c.label),
      subtitle: Text(ok ? 'Found on PATH' : 'Missing â€” install: ${c.install}'),
      trailing: ok
          ? null
          : IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Open docs',
              onPressed: () => launchUrl(Uri.parse(c.docs),
                  mode: LaunchMode.externalApplication),
            ),
    );
  }
}

