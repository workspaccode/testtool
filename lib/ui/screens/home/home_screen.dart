import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import 'package:printing/printing.dart';

import '../../../app.dart';
import '../../../domain/models/scan_target.dart';
import '../../../domain/models/scan_result.dart';
import '../../../domain/models/vulnerability.dart';
import '../../../l10n/app_localizations.dart';
import '../../../platform/window_setup.dart';
import '../../../reporting/exporters/pdf_exporter.dart';
import '../../state/scan_providers.dart';
import '../../theme/colors.dart';
import '../../theme/macos_tokens.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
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
      _lastPath = '${pick.serial} · ${pick.packageName}';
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

  void _showTargetInfo(BuildContext context, _TargetOption option) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(option.icon, color: option.color, size: 48),
        title: Text(option.title, style: SecureappsTypography.headingLg()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(option.description, style: SecureappsTypography.bodyMd()),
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
                  style: SecureappsTypography.labelSm(color: option.color),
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
    final latestResult = ref.watch(latestResultProvider);

    const options = [
      _TargetOption(
        icon: Icons.folder_outlined,
        color: SecureappsColors.purple500,
        title: 'Flutter Project Folder',
        subtitle: 'Source code scan (SCA + SAST + UI/UX)',
        description:
            'Select the root folder of a Flutter app — the same directory that contains pubspec.yaml and pubspec.lock. '
            'The scanner will analyze dependencies (SCA), source code patterns (SAST), and layout/accessibility heuristics (UI/UX). '
            '\n\nMake sure you ran flutter pub get before scanning.',
        badges: ['pubspec.yaml', 'pubspec.lock', 'lib/', '.dart files'],
      ),
      _TargetOption(
        icon: Icons.android,
        color: Colors.green,
        title: 'APK / AAB / IPA File',
        subtitle: 'Binary scan (MAST — MobSF + APK metadata)',
        description:
            'Select a compiled Android APK, Android App Bundle (AAB), or iOS IPA file. '
            'The scanner will inspect the binary for manifest misconfigurations, signature issues, and run a full MobSF static analysis. '
            '\n\nWorks with debug, profile, and release builds. Release builds give the most realistic security posture.',
        badges: ['.apk (debug/profile/release)', '.aab', '.ipa'],
      ),
      _TargetOption(
        icon: Icons.cloud_outlined,
        color: Colors.blueAccent,
        title: 'Git Repository URL',
        subtitle: 'Clone + scan (coming soon)',
        description:
            'Paste a Git URL to clone the repository into a temporary folder and scan it automatically. '
            'Supports public repos and private repos with SSH key or HTTPS token.',
        badges: ['https://...', 'git@github.com:...', 'branch/tag support'],
      ),
      _TargetOption(
        icon: Icons.usb_outlined,
        color: Colors.orangeAccent,
        title: 'Live Android Device',
        subtitle: 'ADB pull + scan (MAST pipeline)',
        description:
            'Connect an Android device via USB with USB debugging enabled. '
            'The scanner will list installed apps, pull the APK from the device, and run the full MAST pipeline (APK metadata + MobSF).',
        badges: ['USB debugging', 'adb required', 'no root needed'],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: const MacosWindowControls(showTitle: false),
        leadingWidth: 80,
        title: Row(
          children: [
            const Icon(Icons.shield_outlined, size: 24, color: MacosTokens.accent),
            const SizedBox(width: 8),
            Text('Secureapps', style: SecureappsTypography.headingLg(color: MacosText.primary(context))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Lock app',
            icon: Icon(
              ref.watch(windowLockedProvider) ? Icons.lock : Icons.lock_open,
              semanticLabel: 'Lock app',
            ),
            onPressed: () {
              final cur = ref.read(windowLockedProvider);
              ref.read(windowLockedProvider.notifier).state = !cur;
            },
          ),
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
            icon: const Icon(Icons.brightness_6, semanticLabel: 'Toggle theme'),
            onPressed: () {
              final cur = ref.read(themeModeProvider);
              ref.read(themeModeProvider.notifier).state =
                  cur == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
            },
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings, semanticLabel: 'Settings'),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(SecureappsTokens.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Section
            Container(
              padding: const EdgeInsets.all(SecureappsTokens.space6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    SecureappsColors.purple900.withValues(alpha: 0.25),
                    cs.surface,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(MacosTokens.radiusXl),
                boxShadow: [
                  BoxShadow(
                    color: SecureappsColors.purple500.withValues(alpha: 0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.homeTitle,
                    style: SecureappsTypography.headingXl(color: cs.onSurface),
                  ),
                  const SizedBox(height: SecureappsTokens.space2),
                  Text(
                    l10n.homeSubtitle,
                    style: SecureappsTypography.bodyLg(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SecureappsTokens.space6),

            // Target Cards Grid & Drop zone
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
                        mainAxisSpacing: SecureappsTokens.space4,
                        crossAxisSpacing: SecureappsTokens.space4,
                        childAspectRatio: 1.35,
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
                  const SizedBox(height: SecureappsTokens.space4),

                  // Drop zone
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
                      height: 90,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
                        color: _dragOver
                            ? SecureappsColors.purple500.withValues(alpha: 0.08)
                            : cs.surface,
                        boxShadow: _dragOver
                            ? [
                                BoxShadow(
                                  color: SecureappsColors.purple500.withValues(alpha: 0.25),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_upload_outlined,
                              size: 32,
                              color: SecureappsColors.purple400,
                            ),
                            const SizedBox(width: SecureappsTokens.space3),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _dragOver ? 'Drop file or folder to start scan' : l10n.dropZoneHint,
                                  style: SecureappsTypography.headingSm(color: cs.onSurface),
                                ),
                                Text(
                                  'Supports Flutter root directories, .apk, .aab, and .ipa files',
                                  style: SecureappsTypography.bodySm(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Last scanned path / Errors
                  if (_lastPath != null) ...[
                    const SizedBox(height: SecureappsTokens.space2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(SecureappsTokens.radiusSm),
                      ),
                      child: SelectableText(
                        _lastPath!,
                        style: SecureappsTypography.codeSm(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: SecureappsTokens.space2),
                    Text(
                      _error!,
                      style: SecureappsTypography.bodySm(color: cs.error),
                    ),
                  ],

                  // Recent Scans bar & Unified Security Score if latestResult available
                  if (latestResult != null) ...[
                    const SizedBox(height: SecureappsTokens.space4),
                    Builder(
                      builder: (context) {
                        final c = latestResult.counts;
                        final penalty = (c.critical * 25 + c.high * 15 + c.medium * 5 + c.low * 2);
                        final score = (100 - penalty).clamp(0, 100);

                        final scoreColor = score >= 80
                            ? Colors.green
                            : score >= 50
                                ? Colors.orange
                                : Colors.redAccent;

                        final activeEngines = latestResult.outcomes.where((o) => o.status != ScannerStatus.skipped).length;
                        final skippedEngines = latestResult.outcomes.where((o) => o.status == ScannerStatus.skipped).length;

                        final scaCount = latestResult.findings.where((f) => f.category == ScanCategory.sca).length;
                        final sastCount = latestResult.findings.where((f) => f.category == ScanCategory.sast).length;
                        final mastCount = latestResult.findings.where((f) => f.category == ScanCategory.mast).length;
                        final dastCount = latestResult.findings.where((f) => f.category == ScanCategory.dast).length;

                        return InkWell(
                          onTap: () => context.push('/results'),
                          borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
                          child: Container(
                            padding: const EdgeInsets.all(SecureappsTokens.space4),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
                              boxShadow: [
                                BoxShadow(
                                  color: scoreColor.withValues(alpha: 0.15),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                // Circular Score Badge
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: scoreColor.withValues(alpha: 0.15),
                                    border: Border.all(color: scoreColor, width: 2),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$score',
                                      style: SecureappsTypography.headingLg(color: scoreColor),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: SecureappsTokens.space4),

                                // Summary Info
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'Unified Security Score',
                                            style: SecureappsTypography.headingSm(color: cs.onSurface),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: scoreColor.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              score >= 80 ? 'SECURE' : score >= 50 ? 'WARNING' : 'CRITICAL',
                                              style: SecureappsTypography.labelSm(color: scoreColor),
                                            ),
                                          ),
                                          if (skippedEngines > 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: Colors.amber, width: 0.8),
                                              ),
                                              child: Text(
                                                'Partial ($activeEngines/10 engines)',
                                                style: SecureappsTypography.labelSm(color: Colors.amber.shade900),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Layers: SCA ($scaCount) · SAST ($sastCount) · MAST ($mastCount) · DAST ($dastCount) · Total: ${latestResult.findings.length} findings',
                                        style: SecureappsTypography.bodySm(color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),

                                Row(
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        try {
                                          final pdfBytes = await PdfReportExporter.generate(latestResult);
                                          await Printing.layoutPdf(
                                            onLayout: (format) async => pdfBytes,
                                            dynamicLayout: false,
                                            name: 'SecureApps_Report_${latestResult.runId}',
                                          );
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Failed to generate PDF report: $e'),
                                                backgroundColor: Colors.redAccent,
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.picture_as_pdf, size: 16),
                                      label: const Text('Export PDF'),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      onPressed: () => context.push('/results'),
                                      icon: const Icon(Icons.arrow_forward, size: 18),
                                      label: const Text('View Report'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            transform: Matrix4.diagonal3Values(_isHovered ? 1.01 : 1.0, _isHovered ? 1.01 : 1.0, 1.0),
            transformAlignment: Alignment.center,
            padding: const EdgeInsets.all(SecureappsTokens.space4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
              color: cs.surface,
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: opt.color.withValues(alpha: 0.15),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: opt.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(SecureappsTokens.radiusSm),
                    ),
                    child: Icon(opt.icon, color: opt.color, size: 24),
                  ),
                  const SizedBox(width: SecureappsTokens.space3),
                  Expanded(
                    child: Text(
                      opt.title,
                      style: SecureappsTypography.headingSm(color: opt.color),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!widget.isPrimary)
                    Icon(Icons.info_outline, size: 18, color: cs.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: SecureappsTokens.space2),
              Text(
                opt.subtitle,
                style: SecureappsTypography.bodySm(color: cs.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
                        style: SecureappsTypography.labelSm(color: opt.color),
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
