import 'package:flutter/material.dart';

import '../../../../../services/proxy/traffic_record.dart';

class TrafficList extends StatefulWidget {
  const TrafficList({super.key, required this.records, required this.onSelect});

  final List<TrafficRecord> records;
  final void Function(TrafficRecord) onSelect;

  @override
  State<TrafficList> createState() => _TrafficListState();
}

class _TrafficListState extends State<TrafficList> {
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

  @override
  Widget build(BuildContext context) {
    if (widget.records.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.network_check, size: 48,
                color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text('No captured traffic',
                style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 4),
            Text('Press Capture to start intercepting HTTP/HTTPS traffic',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _scrollController,
        itemCount: widget.records.length,
        separatorBuilder: (_, _) =>
            Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
        itemBuilder: (context, i) {
          final r = widget.records[widget.records.length - 1 - i];
          return _TrafficTile(record: r, onTap: () => widget.onSelect(r));
        },
      ),
    );
  }
}

class _TrafficTile extends StatelessWidget {
  const _TrafficTile({required this.record, required this.onTap});
  final TrafficRecord record;
  final VoidCallback onTap;

  Color _methodColor(String m) {
    switch (m) {
      case 'GET':
        return Colors.green;
      case 'POST':
        return Colors.orange;
      case 'PUT':
        return Colors.blue;
      case 'DELETE':
        return Colors.red;
      case 'CONNECT':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  Color _statusColor(int code) {
    if (code >= 200 && code < 300) return Colors.green;
    if (code >= 300 && code < 400) return Colors.orange;
    if (code >= 400) return Colors.red;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bodySmall = Theme.of(context).textTheme.bodySmall;

    return ListTile(
      dense: true,
      onTap: onTap,
      leading: SizedBox(
        width: 60,
        child: Text(record.method,
            style: TextStyle(
              color: _methodColor(record.method),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            )),
      ),
      title: Text(
        record.path,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: bodySmall?.copyWith(fontFamily: 'monospace'),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _statusColor(record.statusCode).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text('${record.statusCode}',
                style: TextStyle(
                  fontSize: 11,
                  color: _statusColor(record.statusCode),
                  fontWeight: FontWeight.w600,
                )),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 50,
            child: Text('${record.durationMs}ms',
                style: bodySmall?.copyWith(color: cs.outline)),
          ),
          SizedBox(
            width: 24,
            child: _sizeBadge(record.responseSize, cs),
          ),
        ],
      ),
    );
  }

  Widget _sizeBadge(int bytes, ColorScheme cs) {
    if (bytes < 1024) {
      return Text('$bytes B',
          style: TextStyle(fontSize: 10, color: cs.outline));
    }
    final kb = bytes ~/ 1024;
    if (kb < 1024) {
      return Text('${kb}KB',
          style: TextStyle(fontSize: 10, color: cs.outline));
    }
    return Text('${kb ~/ 1024}MB',
        style: TextStyle(fontSize: 10, color: cs.outline));
  }
}
