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
import '../../../domain/models/severity.dart';
import '../../../domain/models/vulnerability.dart';
import '../../../l10n/app_localizations.dart';
import '../../../platform/window_setup.dart';
import '../../../reporting/exporters/pdf_exporter.dart';
import '../../state/scan_providers.dart';
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_title_bar.dart';
import 'device_picker_dialog.dart';

class _TargetOption {
  const _TargetOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.badges,
  });
  final IconData icon;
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
        setState(
          () => _error = 'Not a Flutter/Dart project — pubspec.yaml missing',
        );
        return;
      }
      if (!await lock.exists()) {
        setState(
          () => _error =
              'pubspec.lock missing — run `flutter pub get` in the project first',
        );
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
      if (!(lower.endsWith('.apk') ||
          lower.endsWith('.aab') ||
          lower.endsWith('.ipa'))) {
        setState(
          () => _error = 'Only folders or .apk/.aab/.ipa files are supported.',
        );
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
    AppDialog.show(
      context,
      title: option.title,
      icon: option.icon,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              option.description,
              style: SecureappsTypography.bodyMd(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space4),
            Wrap(
              spacing: AppTokens.space2,
              runSpacing: AppTokens.space2,
              children: option.badges
                  .map(
                    (b) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt(context),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: AppColors.hairline(context)),
                      ),
                      child: Text(
                        b,
                        style: SecureappsTypography.labelSm(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final latestResult = ref.watch(latestResultProvider);

    const options = [
      _TargetOption(
        icon: Icons.folder_outlined,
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
        title: 'Git Repository URL',
        subtitle: 'Clone + scan (coming soon)',
        description:
            'Paste a Git URL to clone the repository into a temporary folder and scan it automatically. '
            'Supports public repos and private repos with SSH key or HTTPS token.',
        badges: ['https://...', 'git@github.com:...', 'branch/tag support'],
      ),
      _TargetOption(
        icon: Icons.usb_outlined,
        title: 'Live Android Device',
        subtitle: 'ADB pull + scan (MAST pipeline)',
        description:
            'Connect an Android device via USB with USB debugging enabled. '
            'The scanner will list installed apps, pull the APK from the device, and run the full MAST pipeline (APK metadata + MobSF).',
        badges: ['USB debugging', 'adb required', 'no root needed'],
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.window(context),
      body: Column(
        children: [
          AppTitleBar(
            title: 'Secureapps',
            leading: Icon(
              Icons.shield_outlined,
              size: 18,
              color: AppColors.accent(context),
            ),
            actions: [
              IconButton(
                tooltip: 'Lock app',
                icon: Icon(
                  ref.watch(windowLockedProvider)
                      ? Icons.lock
                      : Icons.lock_open,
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
                  ref
                      .read(localeProvider.notifier)
                      .state = cur.languageCode == 'en'
                      ? const Locale('ar')
                      : const Locale('en');
                },
              ),
              IconButton(
                tooltip: 'Toggle theme',
                icon: const Icon(
                  Icons.brightness_6,
                  semanticLabel: 'Toggle theme',
                ),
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
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.space6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero — flat, quiet. Accent only on the shield glyph.
                  Container(
                    padding: const EdgeInsets.all(AppTokens.space6),
                    decoration: BoxDecoration(
                      color: AppColors.surface(context),
                      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                      border: Border.all(color: AppColors.hairline(context)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.accent(
                              context,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            border: Border.all(
                              color: AppColors.accent(
                                context,
                              ).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Icon(
                            Icons.shield_outlined,
                            size: 24,
                            color: AppColors.accent(context),
                          ),
                        ),
                        const SizedBox(width: AppTokens.space4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.homeTitle,
                                style: SecureappsTypography.headingLg(
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: AppTokens.space1),
                              Text(
                                l10n.homeSubtitle,
                                style: SecureappsTypography.bodyMd(
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppTokens.space4),
                        FilledButton.tonalIcon(
                          onPressed: () => context.push('/agent'),
                          icon: Icon(
                            Icons.smart_toy_outlined,
                            size: 18,
                            color: AppColors.accent(context),
                          ),
                          label: const Text('Agent Scan'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.space6),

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
                              mainAxisSpacing: AppTokens.space3,
                              crossAxisSpacing: AppTokens.space3,
                              childAspectRatio: 2.4,
                              children: options.map((opt) {
                                final isPrimary =
                                    opt.icon == Icons.folder_outlined ||
                                    opt.icon == Icons.android;
                                return _TargetCard(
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
                        const SizedBox(height: AppTokens.space4),

                        // Drop zone — dashed hairline, accent on drag-over.
                        DropTarget(
                          onDragEntered: (_) =>
                              setState(() => _dragOver = true),
                          onDragExited: (_) =>
                              setState(() => _dragOver = false),
                          onDragDone: (detail) {
                            setState(() => _dragOver = false);
                            if (detail.files.isNotEmpty) {
                              _startScan(detail.files.first.path);
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 84,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusLg,
                              ),
                              color: _dragOver
                                  ? AppColors.accent(
                                      context,
                                    ).withValues(alpha: 0.08)
                                  : AppColors.surfaceAlt(context),
                              border: Border.all(
                                color: _dragOver
                                    ? AppColors.accent(context)
                                    : AppColors.hairlineStrong(context),
                                width: _dragOver ? 1.4 : 1,
                              ),
                            ),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 28,
                                    color: _dragOver
                                        ? AppColors.accent(context)
                                        : AppColors.textTertiary(context),
                                  ),
                                  const SizedBox(width: AppTokens.space3),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _dragOver
                                            ? 'Drop file or folder to start scan'
                                            : l10n.dropZoneHint,
                                        style: SecureappsTypography.headingSm(
                                          color: AppColors.textPrimary(context),
                                        ),
                                      ),
                                      Text(
                                        'Supports Flutter root directories, .apk, .aab, and .ipa files',
                                        style: SecureappsTypography.bodySm(
                                          color: AppColors.textSecondary(
                                            context,
                                          ),
                                        ),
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
                          const SizedBox(height: AppTokens.space2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTokens.space3,
                              vertical: AppTokens.space1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceAlt(context),
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusSm,
                              ),
                              border: Border.all(
                                color: AppColors.hairline(context),
                              ),
                            ),
                            child: SelectableText(
                              _lastPath!,
                              style: SecureappsTypography.codeSm(
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: AppTokens.space2),
                          Text(
                            _error!,
                            style: SecureappsTypography.bodySm(
                              color: AppColors.severity(
                                context,
                                Severity.critical,
                              ),
                            ),
                          ),
                        ],

                        // Unified Security Score for the latest result.
                        if (latestResult != null) ...[
                          const SizedBox(height: AppTokens.space4),
                          _ScoreCard(result: latestResult),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.result});

  final ScanResult result;

  @override
  Widget build(BuildContext context) {
    final c = result.counts;
    final penalty = (c.critical * 25 + c.high * 15 + c.medium * 5 + c.low * 2);
    final score = (100 - penalty).clamp(0, 100);
    final severity = AppColors.scoreSeverity(score);
    final scoreColor = AppColors.severity(context, severity);

    final activeEngines = result.outcomes
        .where((o) => o.status != ScannerStatus.skipped)
        .length;
    final skippedEngines = result.outcomes
        .where((o) => o.status == ScannerStatus.skipped)
        .length;

    final scaCount = result.findings
        .where((f) => f.category == ScanCategory.sca)
        .length;
    final sastCount = result.findings
        .where((f) => f.category == ScanCategory.sast)
        .length;
    final mastCount = result.findings
        .where((f) => f.category == ScanCategory.mast)
        .length;
    final dastCount = result.findings
        .where((f) => f.category == ScanCategory.dast)
        .length;

    return InkWell(
      onTap: () => context.push('/results'),
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space4),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Row(
          children: [
            // Circular Score Badge
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.severitySurface(context, severity),
                border: Border.all(color: scoreColor, width: 2),
              ),
              child: Center(
                child: Text(
                  '$score',
                  style: SecureappsTypography.headingLg(color: scoreColor),
                ),
              ),
            ),
            const SizedBox(width: AppTokens.space4),

            // Summary Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Unified Security Score',
                        style: SecureappsTypography.headingSm(
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(width: AppTokens.space2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space2,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.severitySurface(context, severity),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusXs,
                          ),
                          border: Border.all(
                            color: AppColors.severityBorder(context, severity),
                          ),
                        ),
                        child: Text(
                          score >= 80
                              ? 'SECURE'
                              : score >= 50
                              ? 'WARNING'
                              : 'CRITICAL',
                          style: SecureappsTypography.labelSm(
                            color: scoreColor,
                          ),
                        ),
                      ),
                      if (skippedEngines > 0) ...[
                        const SizedBox(width: AppTokens.space1),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space2,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.severitySurface(
                              context,
                              Severity.high,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusXs,
                            ),
                            border: Border.all(
                              color: AppColors.severityBorder(
                                context,
                                Severity.high,
                              ),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            'Partial ($activeEngines/10 engines)',
                            style: SecureappsTypography.labelSm(
                              color: AppColors.severity(context, Severity.high),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppTokens.space1),
                  Text(
                    'Layers: SCA ($scaCount) · SAST ($sastCount) · MAST ($mastCount) · DAST ($dastCount) · Total: ${result.findings.length} findings',
                    style: SecureappsTypography.bodySm(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),

            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final pdfBytes = await PdfReportExporter.generate(result);
                      await Printing.layoutPdf(
                        onLayout: (format) async => pdfBytes,
                        dynamicLayout: false,
                        name: 'SecureApps_Report_${result.runId}',
                      );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to generate PDF report: $e'),
                            backgroundColor: AppColors.severity(
                              context,
                              Severity.critical,
                            ),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text('Export PDF'),
                ),
                const SizedBox(width: AppTokens.space2),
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
  }
}

class _TargetCard extends StatefulWidget {
  const _TargetCard({
    required this.option,
    required this.onTap,
    required this.isPrimary,
  });

  final _TargetOption option;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  State<_TargetCard> createState() => _TargetCardState();
}

class _TargetCardState extends State<_TargetCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final opt = widget.option;
    final iconColor = widget.isPrimary
        ? AppColors.accent(context)
        : AppColors.textSecondary(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(AppTokens.space4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            color: _isHovered
                ? AppColors.surfaceAlt(context)
                : AppColors.surface(context),
            border: Border.all(
              color: _isHovered
                  ? AppColors.hairlineStrong(context)
                  : AppColors.hairline(context),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppTokens.space2),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: iconColor.withValues(
                          alpha: AppTokens.severityBorderAlpha,
                        ),
                      ),
                    ),
                    child: Icon(opt.icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: AppTokens.space3),
                  Expanded(
                    child: Text(
                      opt.title,
                      style: SecureappsTypography.headingSm(
                        color: AppColors.textPrimary(context),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!widget.isPrimary)
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AppColors.textTertiary(context),
                    ),
                ],
              ),
              const SizedBox(height: AppTokens.space2),
              Text(
                opt.subtitle,
                style: SecureappsTypography.bodySm(
                  color: AppColors.textSecondary(context),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Text(
                widget.isPrimary ? 'READY' : 'INFO',
                style: SecureappsTypography.labelSm(
                  color: AppColors.textTertiary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
