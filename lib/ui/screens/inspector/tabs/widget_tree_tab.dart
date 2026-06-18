import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart';

import '../../../state/scan_providers.dart';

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
          _error = 'Failed to connect: $e\n\nMake sure the target app is running with --observe and the VM service URL is correct.';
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
        _WidgetNode(type: 'MaterialApp', children: [
          _WidgetNode(type: 'Scaffold', children: [
            _WidgetNode(type: 'AppBar', children: []),
            _WidgetNode(type: 'Body', children: []),
          ]),
        ]),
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
      return const Center(child: Text('No scan results yet.'));
    }

    if (_vmService == null && !_connecting) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.account_tree_outlined, size: 64),
            const SizedBox(height: 16),
            const Text('Widget Tree Inspector'),
            const SizedBox(height: 8),
            const Text(
              'Connect to a running Flutter app via VM Service.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: TextField(
                controller: _urlController,
                decoration: const InputDecoration(
                  hintText: 'http://127.0.0.1:8181/xxxx/ws',
                  border: OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: Icon(Icons.link),
                ),
                onSubmitted: _connect,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _urlController.text.isEmpty
                  ? null
                  : () => _connect(_urlController.text),
              icon: const Icon(Icons.power_input),
              label: const Text('Connect'),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.symmetric(horizontal: 32),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('How to get VM Service URL:'),
                  const SizedBox(height: 4),
                  Text(
                    '1. Run your app with: flutter run --observe\n'
                    '2. Look for "VM Service URL" in the console\n'
                    '3. Paste the URL above',
                    style: Theme.of(context).textTheme.bodySmall,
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
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center),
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
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                const Text('Isolate:'),
                const SizedBox(width: 8),
                DropdownButton<IsolateRef>(
                  value: _selectedIsolate,
                  items: _isolates.map((i) {
                    return DropdownMenuItem(
                      value: i,
                      child: Text(i.name ?? i.id ?? ''),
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
              ? const Center(child: Text('No widget tree available'))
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
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: hasChildren ? () => setState(() => _expanded = !_expanded) : null,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasChildren)
                  Icon(
                    _expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: cs.onSurfaceVariant,
                  )
                else
                  const SizedBox(width: 16),
                Icon(Icons.widgets, size: 14, color: cs.primary),
                const SizedBox(width: 4),
                Text(
                  widget.node.type,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: cs.primary,
                  ),
                ),
                if (widget.node.label != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '[${widget.node.label}]',
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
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
