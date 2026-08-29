import 'package:flutter/material.dart';

import '../../../core/di.dart';
import '../../../domain/models/severity.dart';
import '../../../plugins/plugin_install_service.dart';
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_dialog.dart';

/// Settings section: installed plugins + install-from-GitHub flow.
class PluginsSection extends StatefulWidget {
  const PluginsSection({super.key});

  @override
  State<PluginsSection> createState() => _PluginsSectionState();
}

class _PluginsSectionState extends State<PluginsSection> {
  PluginInstallService get _svc => getIt<PluginInstallService>();

  @override
  Widget build(BuildContext context) {
    final installed = _svc.installed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (installed.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space4,
              vertical: AppTokens.space2,
            ),
            child: Text(
              'No plugins installed. Install a repo containing plugin.yaml '
              'to extend the agent with extra CLI tools.',
              style: SecureappsTypography.bodySm(
                color: AppColors.textSecondary(context),
              ),
            ),
          )
        else
          ...installed.map(
            (p) => _PluginRow(plugin: p, onUninstall: () => _uninstall(p)),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space4,
            vertical: AppTokens.space2,
          ),
          child: FilledButton.tonalIcon(
            onPressed: () => _showInstallDialog(context),
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Install from GitHub'),
          ),
        ),
      ],
    );
  }

  Future<void> _uninstall(InstalledPlugin plugin) async {
    await _svc.uninstall(plugin.name);
    if (mounted) setState(() {});
  }

  Future<void> _showInstallDialog(BuildContext context) async {
    final controller = TextEditingController();
    final lines = <String>[];
    var busy = false;
    var error = '';

    Future<void> install(StateSetter setDialog) async {
      final url = controller.text.trim();
      if (url.isEmpty || busy) return;
      busy = true;
      error = '';
      lines
        ..clear()
        ..add('Installing $url …');
      setDialog(() {});
      try {
        final record = await _svc.installFromGitUrl(
          url,
          onProgress: (line) {
            lines.add(line);
            setDialog(() {});
          },
        );
        lines
          ..clear()
          ..add('✅ ${record.name} ${record.version} ready');
        controller.clear();
      } on PluginInstallException catch (e) {
        error = e.message;
      } catch (e) {
        error = 'Install failed: $e';
      }
      busy = false;
      setDialog(() {});
      if (mounted) setState(() {});
    }

    await AppDialog.show(
      context,
      title: 'Install plugin from GitHub',
      icon: Icons.extension,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
      child: StatefulBuilder(
        builder: (ctx, setDialog) => SizedBox(
          width: 420,
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.space4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Paste a https://github.com/<owner>/<repo> URL. The repo '
                  'must contain plugin.yaml (or plugin.yml) at its root.',
                  style: SecureappsTypography.bodySm(
                    color: AppColors.textSecondary(ctx),
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                TextField(
                  controller: controller,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    hintText: 'https://github.com/owner/repo',
                    isDense: true,
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.link, size: 18),
                  ),
                  onSubmitted: (_) => install(setDialog),
                ),
                const SizedBox(height: AppTokens.space3),
                FilledButton.icon(
                  onPressed: busy ? null : () => install(setDialog),
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_download, size: 16),
                  label: Text(busy ? 'Installing…' : 'Install'),
                ),
                if (lines.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.space3),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 140),
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppTokens.space2),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt(ctx),
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final l in lines)
                            Text(
                              l,
                              style: SecureappsTypography.codeSm(
                                color: AppColors.textSecondary(ctx),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (error.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.space3),
                  Text(
                    error,
                    style: SecureappsTypography.bodySm(
                      color: AppColors.severity(ctx, Severity.critical),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (mounted) setState(() {});
  }
}

class _PluginRow extends StatelessWidget {
  const _PluginRow({required this.plugin, required this.onUninstall});

  final InstalledPlugin plugin;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.extension),
      title: Text('${plugin.name} ${plugin.version}'),
      subtitle: Text(
        '${plugin.sourceUrl}\n'
                '${plugin.installMethod} install · '
                '${plugin.installedAt.toLocal()}'
            .split('.')
            .first,
        style: SecureappsTypography.bodySm(
          color: AppColors.textSecondary(context),
        ),
      ),
      isThreeLine: true,
      trailing: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.severity(context, Severity.critical),
        ),
        icon: const Icon(Icons.delete_outline, size: 16),
        label: const Text('Uninstall'),
        onPressed: onUninstall,
      ),
    );
  }
}
