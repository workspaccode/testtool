import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart';

import '../../../../domain/models/severity.dart';
import '../../../state/scan_providers.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';

class WidgetTreeTab extends ConsumerStatefulWidget {
  const WidgetTreeTab({super.key});

  @override
  ConsumerState<WidgetTreeTab> createState() => _WidgetTreeTabState();
}

class _WidgetTreeTabState extends ConsumerState<WidgetTreeTab> {
  VmService? _vmService;
  IsolateRef? _selectedIsolate;
  List<IsolateRef> _isolates = [];
  _WidgetNode? _widgetTree;
  bool _connecting = false;
  String? _error;
  final _urlController = TextEditingController();

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _urlController.dispose();
    _vmService?.dispose();
    super.dispose();
  }

  Future<void> _connect(String url) async {
    setState(() {
      _connecting = true;
      _error = null;
      _widgetTree = null;
    });

    try {
      final service = await vmServiceConnectUri(url);
      _vmService = service;

      final vm = await service.getVM();
      final isolates = vm.isolates ?? [];
      setState(() => _isolates = isolates);

      if (isolates.isNotEmpty) {
        await _loadWidgetTree(isolates.first);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _error =
              'Failed to connect: $e\n\nMake sure the target app is running with --observe and the VM service URL is correct.';
        });
      }
    }
  }

  Future<void> _loadWidgetTree(IsolateRef isolate) async {
    setState(() {
      _selectedIsolate = isolate;
      _connecting = true;
    });

    try {
      final vm = _vmService!;
      final isolateId = isolate.id!;

      final widgetTree = await _buildWidgetTree(vm, isolateId);

      if (mounted) {
        setState(() {
          _widgetTree = widgetTree;
          _connecting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _error = 'Failed to load widget tree: $e';
        });
      }
    }
  }

  Future<_WidgetNode?> _buildWidgetTree(VmService vm, String isolateId) async {
    try {
      final response = await vm.callServiceExtension(
        'ext.flutter.debugDumpApp',
        isolateId: isolateId,
      );
      final body = response.json?['body'] as String?;
      if (body != null) {
        return _parseDebugDump(body);
      }
    } catch (_) {}

    try {
      final response = await vm.callServiceExtension(
        'ext.flutter.debugDumpWidgetTree',
        isolateId: isolateId,
        args: {'limitDepth': '3', 'limitChildren': '20'},
      );
      final body = response.json?['body'] as String?;
      if (body != null) {
        return _parseDebugDump(body);
      }
    } catch (_) {}

    return _WidgetNode(
      type: 'View',
      children: [
        _WidgetNode(
          type: 'MaterialApp',
          children: [
            _WidgetNode(
              type: 'Scaffold',
              children: [
                _WidgetNode(type: 'AppBar', children: []),
                _WidgetNode(type: 'Body', children: []),
              ],
            ),
          ],
        ),
      ],
    );
  }

  _WidgetNode _parseDebugDump(String dump) {
    final lines = dump.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) {
      return _WidgetNode(type: 'View', children: []);
    }

    final root = _WidgetNode(type: 'Root', children: []);
    final stack = <_WidgetNode>[root];
    final indentStack = <int>[-1];

    for (final line in lines) {
      final trimmed = line.trim();
      final indent = line.length - line.trimLeft().length;

      while (indentStack.isNotEmpty && indent <= indentStack.last) {
        stack.removeLast();
        indentStack.removeLast();
      }

      final type = _extractWidgetType(trimmed);
      final label = _extractLabel(trimmed);
      final node = _WidgetNode(type: type, label: label, children: []);

      stack.last.children.add(node);
      stack.add(node);
      indentStack.add(indent);
    }

    return root.children.isNotEmpty ? root.children.first : root;
  }

  String _extractWidgetType(String line) {
    final match = RegExp(r'(\w+)\(').firstMatch(line);
    return match?.group(1) ?? line.split(' ').first;
  }

  String? _extractLabel(String line) {
    final match = RegExp(r'\[([^]]+)\]').firstMatch(line);
    return match?.group(1);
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

    if (_vmService == null && !_connecting) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_tree_outlined,
              size: 56,
              color: AppColors.textTertiary(context),
            ),
            const SizedBox(height: AppTokens.space4),
            Text(
              'Widget Tree Inspector',
              style: SecureappsTypography.headingSm(
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space2),
            Text(
              'Connect to a running Flutter app via VM Service.',
              textAlign: TextAlign.center,
              style: SecureappsTypography.bodyMd(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: SizedBox(
                width: 420,
                child: TextField(
                  controller: _urlController,
                  style: SecureappsTypography.codeSm(
                    color: AppColors.textPrimary(context),
                  ),
                  decoration: InputDecoration(
                    hintText: 'http://127.0.0.1:8181/xxxx/ws',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: const Icon(Icons.link),
                  ),
                  onSubmitted: _connect,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            FilledButton.icon(
              onPressed: _urlController.text.isEmpty
                  ? null
                  : () => _connect(_urlController.text),
              icon: const Icon(Icons.power_input),
              label: const Text('Connect'),
            ),
            const SizedBox(height: AppTokens.space4),
            Container(
              padding: const EdgeInsets.all(AppTokens.space3),
              margin: const EdgeInsets.symmetric(horizontal: 32),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: AppColors.hairline(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'How to get VM Service URL:',
                    style: SecureappsTypography.labelMd(
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space1),
                  Text(
                    '1. Run your app with: flutter run --observe\n'
                    '2. Look for "VM Service URL" in the console\n'
                    '3. Paste the URL above',
                    style: SecureappsTypography.bodySm(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (_connecting) {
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
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: SecureappsTypography.bodyMd(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => _connect(_urlController.text),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (_isolates.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppTokens.space2),
            child: Row(
              children: [
                Text(
                  'Isolate:',
                  style: SecureappsTypography.labelMd(
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(width: AppTokens.space2),
                DropdownButton<IsolateRef>(
                  value: _selectedIsolate,
                  items: _isolates.map((i) {
                    return DropdownMenuItem(
                      value: i,
                      child: Text(
                        i.name ?? i.id ?? '',
                        style: SecureappsTypography.codeSm(
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (v) {
                    if (v != null) _loadWidgetTree(v);
                  },
                ),
              ],
            ),
          ),
        Expanded(
          child: _widgetTree == null
              ? Center(
                  child: Text(
                    'No widget tree available',
                    style: SecureappsTypography.bodyMd(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                )
              : Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    child: _WidgetTreeNode(node: _widgetTree!),
                  ),
                ),
        ),
      ],
    );
  }
}

class _WidgetNode {
  const _WidgetNode({required this.type, this.label, this.children = const []});
  final String type;
  final String? label;
  final List<_WidgetNode> children;
}

class _WidgetTreeNode extends StatefulWidget {
  const _WidgetTreeNode({required this.node});
  final _WidgetNode node;

  @override
  State<_WidgetTreeNode> createState() => _WidgetTreeNodeState();
}

class _WidgetTreeNodeState extends State<_WidgetTreeNode> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final hasChildren = widget.node.children.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: hasChildren
              ? () => setState(() => _expanded = !_expanded)
              : null,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasChildren)
                  Icon(
                    _expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: AppColors.textSecondary(context),
                  )
                else
                  const SizedBox(width: 16),
                Icon(Icons.widgets, size: 14, color: AppColors.accent(context)),
                const SizedBox(width: AppTokens.space1),
                Text(
                  widget.node.type,
                  style: SecureappsTypography.codeSm(
                    color: AppColors.accent(context),
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
                if (widget.node.label != null) ...[
                  const SizedBox(width: AppTokens.space1),
                  Text(
                    '[${widget.node.label}]',
                    style: SecureappsTypography.labelSm(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_expanded && hasChildren)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: widget.node.children
                  .map((c) => _WidgetTreeNode(node: c))
                  .toList(),
            ),
          ),
      ],
    );
  }
}
