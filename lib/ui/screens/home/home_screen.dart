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
import 'device_picker_dialog.dart';

class _TargetOption {
  const _TargetOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.badges,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String description;
  final List<String> badges;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _dragOver = false;
  String? _lastPath;
  String? _error;

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickFolder() async {
    final path = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Flutter project folder',
    );
    if (path != null) _startScan(path);
  }

  Future<void> _pickDevice() async {
    final pick = await showDevicePickerDialog(context);
    if (pick == null) return;
    final target = LiveDeviceTarget(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      created: DateTime.now(),
      adbSerial: pick.serial,
      packageName: pick.packageName,
    );
    setState(() {
      _lastPath = '${pick.serial} Â· ${pick.packageName}';
      _error = null;
    });
    ref.read(activeTargetProvider.notifier).state = target;
    if (mounted) context.go('/scanning');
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
        setState(() => _error = 'Not a Flutter/Dart project â€” pubspec.yaml missing');
        return;
      }
      if (!await lock.exists()) {
        setState(() => _error =
            'pubspec.lock missing â€” run `flutter pub get` in the project first');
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

  void _showTargetInfo(BuildContext context, _TargetOption option) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(option.icon, color: option.color, size: 48),
        title: Text(option.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(option.description, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: option.badges.map((b) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: option.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  b,
                  style: TextStyle(fontSize: 12, color: option.color),
                ),
              )).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    const options = [
      _TargetOption(
        icon: Icons.folder_outlined,
        color: Colors.blue,
        title: 'Flutter Project Folder',
        subtitle: 'Source code scan (SCA + SAST + UI/UX)',
        description:
            'Select the root folder of a Flutter app â€” the same directory that contains pubspec.yaml and pubspec.lock. '
            'The scanner will analyze dependencies (SCA), source code patterns (SAST), and layout/accessibility heuristics (UI/UX). '
            '\n\nMake sure you ran flutter pub get before scanning.',
        badges: ['pubspec.yaml', 'pubspec.lock', 'lib/', '.dart files'],
      ),
      _TargetOption(
        icon: Icons.android,
        color: Colors.green,
        title: 'APK / AAB / IPA File',
        subtitle: 'Binary scan (MAST â€” MobSF + APK metadata)',
        description:
            'Select a compiled Android APK, Android App Bundle (AAB), or iOS IPA file. '
            'The scanner will inspect the binary for manifest misconfigurations, signature issues, and run a full MobSF static analysis. '
            '\n\nWorks with debug, profile, and release builds. Release builds give the most realistic security posture.',
        badges: ['.apk (debug/profile/release)', '.aab', '.ipa'],
      ),
      _TargetOption(
        icon: Icons.cloud_outlined,
        color: Colors.purple,
        title: 'Git Repository URL',
        subtitle: 'Clone + scan (coming soon)',
        description:
            'Paste a Git URL to clone the repository into a temporary folder and scan it automatically. '
            'Supports public repos and private repos with SSH key or HTTPS token. '
            '\n\nComing in a future release.',
        badges: ['https://...', 'git@github.com:...', 'branch/tag support'],
      ),
      _TargetOption(
        icon: Icons.usb_outlined,
        color: Colors.orange,
        title: 'Live Android Device',
        subtitle: 'ADB pull + scan (MAST pipeline)',
        description:
            'Connect an Android device via USB with USB debugging enabled. '
            'The scanner will list installed apps, pull the APK from the device, and run the full MAST pipeline (APK metadata + MobSF). '
            '\n\nRequires adb on your PATH. Install via: winget install Google.PlatformTools',
        badges: ['USB debugging', 'adb required', 'no root needed'],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Secureapps'),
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
        padding: const EdgeInsets.all(SecureappsTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.homeTitle,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: SecureappsTokens.spaceSm),
            Text(
              l10n.homeSubtitle,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: SecureappsTokens.spaceLg),
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: Scrollbar(
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: GridView.count(
                        controller: _scrollController,
                        crossAxisCount: 2,
                        mainAxisSpacing: SecureappsTokens.spaceMd,
                        crossAxisSpacing: SecureappsTokens.spaceMd,
                        childAspectRatio: 1.3,
                        children: options.map((opt) {
                          final isPrimary = opt.icon == Icons.folder_outlined || opt.icon == Icons.android;
                          return _HoverableTargetCard(
                            option: opt,
                            isPrimary: isPrimary,
                            onTap: () {
                              if (opt.icon == Icons.folder_outlined) {
                                _pickFolder();
                              } else if (opt.icon == Icons.android) {
                                _pickApk();
                              } else if (opt.icon == Icons.usb_outlined) {
                                _pickDevice();
                              } else {
                                _showTargetInfo(context, opt);
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: SecureappsTokens.spaceMd),
                  DropTarget(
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
                      height: 80,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _dragOver
                              ? cs.primary
                              : cs.outlineVariant,
                          width: _dragOver ? 2 : 1,
                        ),
                        borderRadius: BorderRadius.circular(SecureappsTokens.radiusMd),
                        color: _dragOver
                            ? cs.primaryContainer.withValues(alpha: 0.2)
                            : cs.surfaceContainerHighest.withValues(alpha: 0.3),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_upload_outlined,
                              size: 32,
                              color: cs.primary,
                            ),
                            const SizedBox(width: SecureappsTokens.spaceSm),
                            Text(
                              _dragOver ? 'Drop to scan' : l10n.dropZoneHint,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_lastPath != null) ...[
                    const SizedBox(height: SecureappsTokens.spaceSm),
                    Container(
                      padding: const EdgeInsets.all(SecureappsTokens.spaceSm),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(SecureappsTokens.radiusSm),
                      ),
                      child: SelectableText(_lastPath!, style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: SecureappsTokens.spaceSm),
                    Text(
                      _error!,
                      style: TextStyle(color: cs.error),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoverableTargetCard extends StatefulWidget {
  const _HoverableTargetCard({
    required this.option,
    required this.onTap,
    required this.isPrimary,
  });

  final _TargetOption option;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  State<_HoverableTargetCard> createState() => _HoverableTargetCardState();
}

class _HoverableTargetCardState extends State<_HoverableTargetCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final opt = widget.option;
    final cs = Theme.of(context).colorScheme;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          transform: Matrix4.diagonal3Values(_isHovered ? 1.02 : 1.0, _isHovered ? 1.02 : 1.0, 1.0),
          transformAlignment: Alignment.center,
          padding: const EdgeInsets.all(SecureappsTokens.spaceMd),
          decoration: BoxDecoration(
            border: Border.all(
              color: opt.color.withValues(alpha: _isHovered ? 0.7 : 0.3),
              width: _isHovered ? 1.5 : 1.0,
            ),
            borderRadius: BorderRadius.circular(SecureappsTokens.radiusLg),
            color: opt.color.withValues(alpha: _isHovered ? 0.12 : 0.06),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    )
                  ]
                : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(opt.icon, color: opt.color, size: 32),
                  const SizedBox(width: SecureappsTokens.spaceSm),
                  Expanded(
                    child: Text(
                      opt.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: opt.color,
                            fontWeight: FontWeight.bold,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!widget.isPrimary)
                    Icon(Icons.info_outline, size: 18, color: cs.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: SecureappsTokens.spaceSm),
              Text(
                opt.subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
              const Spacer(),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: opt.badges.take(2).map((b) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: opt.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        b,
                        style: TextStyle(
                          fontSize: 10,
                          color: opt.color,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

