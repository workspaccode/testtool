import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../domain/models/scan_result.dart';
import '../../../../domain/models/severity.dart';
import '../../../../reporting/exporters/html_exporter.dart';
import '../../../state/scan_providers.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';

class WebviewReportTab extends ConsumerStatefulWidget {
  const WebviewReportTab({super.key});

  @override
  ConsumerState<WebviewReportTab> createState() => _WebviewReportTabState();
}

class _WebviewReportTabState extends ConsumerState<WebviewReportTab> {
  WebViewController? _controller;
  bool _loading = false;
  String? _error;

  Future<void> _loadReport(ScanResult result) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final html = HtmlExporter.export(result);
      final tempDir = await getTemporaryDirectory();
      final reportFile = File(
        p.join(tempDir.path, 'secureapps_report_${result.runId}.html'),
      );
      await reportFile.writeAsString(html);

      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) setState(() => _loading = false);
            },
            onWebResourceError: (err) {
              if (mounted) {
                setState(() {
                  _loading = false;
                  _error = err.description;
                });
              }
            },
          ),
        )
        ..loadRequest(Uri.file(reportFile.path));

      if (mounted) {
        setState(() => _controller = ctrl);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(latestResultProvider);

    if (result == null) {
      return Center(
        child: Text(
          'No scan results yet.',
          style: SecureappsTypography.bodyMd(
            color: AppColors.textSecondary(context),
          ),
        ),
      );
    }

    if (_controller == null && !_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.html_outlined,
              size: 56,
              color: AppColors.textTertiary(context),
            ),
            const SizedBox(height: AppTokens.space4),
            Text(
              'HTML Report Preview',
              style: SecureappsTypography.headingSm(
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space4),
            FilledButton.icon(
              onPressed: () => _loadReport(result),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Generate & Preview'),
            ),
          ],
        ),
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: AppColors.severity(context, Severity.critical),
            ),
            const SizedBox(height: AppTokens.space4),
            Text(
              'Failed to load report: $_error',
              textAlign: TextAlign.center,
              style: SecureappsTypography.bodyMd(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space2),
            FilledButton.icon(
              onPressed: () => _loadReport(result),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return WebViewWidget(controller: _controller!);
  }
}
