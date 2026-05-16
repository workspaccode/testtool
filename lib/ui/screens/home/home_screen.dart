import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../app.dart';
import '../../../domain/models/scan_target.dart';
import '../../../l10n/app_localizations.dart';
import '../../state/scan_providers.dart';
import '../../theme/tokens.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _dragOver = false;
  String? _lastPath;
  String? _error;

  Future<void> _pickFolder() async {
    final path = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Flutter project folder',
    );
    if (path != null) _startScan(path);
  }

  Future<void> _pickApk() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['apk', 'ipa', 'aab'],
      dialogTitle: 'Select APK/IPA/AAB file',
    );
    if (result != null && result.files.single.path != null) {
      _startScan(result.files.single.path!);
    }
  }

  Future<void> _startScan(String path) async {
    setState(() {
      _lastPath = path;
      _error = null;
    });
    final entity = FileSystemEntity.typeSync(path);
    if (entity == FileSystemEntityType.directory) {
      final lock = File(p.join(path, 'pubspec.lock'));
      final spec = File(p.join(path, 'pubspec.yaml'));
      if (!await spec.exists()) {
        setState(() => _error = 'Not a Flutter/Dart project — pubspec.yaml missing');
        return;
      }
      if (!await lock.exists()) {
        setState(() => _error =
            'pubspec.lock missing — run `flutter pub get` in the project first');
        return;
      }
      final target = SourceDirTarget(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        created: DateTime.now(),
        absolutePath: path,
      );
      ref.read(activeTargetProvider.notifier).state = target;
      if (mounted) context.go('/scanning');
    } else if (entity == FileSystemEntityType.file) {
      final lower = path.toLowerCase();
      if (!(lower.endsWith('.apk') || lower.endsWith('.aab') || lower.endsWith('.ipa'))) {
        setState(() => _error = 'Only folders or .apk/.aab/.ipa files are supported.');
        return;
      }
      final bytes = await File(path).readAsBytes();
      final sha = sha256.convert(bytes).toString();
      final target = ApkFileTarget(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        created: DateTime.now(),
        absolutePath: path,
        sha256: sha,
      );
      ref.read(activeTargetProvider.notifier).state = target;
      if (mounted) context.go('/scanning');
    } else {
      setState(() => _error = 'Unsupported target type.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vibeyard'),
        actions: [
          IconButton(
            tooltip: 'Toggle locale',
            icon: const Icon(Icons.translate),
            onPressed: () {
              final cur = ref.read(localeProvider);
              ref.read(localeProvider.notifier).state =
                  cur.languageCode == 'en' ? const Locale('ar') : const Locale('en');
            },
          ),
          IconButton(
            tooltip: 'Toggle theme',
            icon: const Icon(Icons.brightness_6),
            onPressed: () {
              final cur = ref.read(themeModeProvider);
              ref.read(themeModeProvider.notifier).state =
                  cur == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
            },
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(VibeyardTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.homeTitle,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: VibeyardTokens.spaceSm),
            Text(
              l10n.homeSubtitle,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: VibeyardTokens.spaceLg),
            Expanded(
              child: DropTarget(
                onDragEntered: (_) => setState(() => _dragOver = true),
                onDragExited: (_) => setState(() => _dragOver = false),
                onDragDone: (detail) {
                  setState(() => _dragOver = false);
                  if (detail.files.isNotEmpty) {
                    _startScan(detail.files.first.path);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _dragOver
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: _dragOver ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(VibeyardTokens.radiusLg),
                    color: _dragOver
                        ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.2)
                        : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 72,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: VibeyardTokens.spaceMd),
                        Text(
                          l10n.dropZoneLabel,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: VibeyardTokens.spaceSm),
                        Text(l10n.dropZoneHint),
                        const SizedBox(height: VibeyardTokens.spaceLg),
                        Wrap(
                          spacing: VibeyardTokens.spaceMd,
                          children: [
                            FilledButton.icon(
                              onPressed: _pickFolder,
                              icon: const Icon(Icons.folder_open),
                              label: Text(l10n.pickFolder),
                            ),
                            OutlinedButton.icon(
                              onPressed: _pickApk,
                              icon: const Icon(Icons.android),
                              label: Text(l10n.pickApk),
                            ),
                            OutlinedButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.cloud),
                              label: Text(l10n.pickGit),
                            ),
                            OutlinedButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.usb),
                              label: Text(l10n.pickDevice),
                            ),
                          ],
                        ),
                        if (_lastPath != null) ...[
                          const SizedBox(height: VibeyardTokens.spaceLg),
                          Container(
                            padding: const EdgeInsets.all(VibeyardTokens.spaceSm),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(VibeyardTokens.radiusSm),
                            ),
                            child: SelectableText(_lastPath!),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: VibeyardTokens.spaceSm),
                          Text(
                            _error!,
                            style: TextStyle(color: Theme.of(context).colorScheme.error),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
