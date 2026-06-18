import 'package:flutter/material.dart';

import '../../../../../services/proxy/traffic_record.dart';

class TrafficDetail extends StatefulWidget {
  const TrafficDetail({super.key, required this.record, required this.onBack});
  final TrafficRecord record;
  final VoidCallback onBack;

  @override
  State<TrafficDetail> createState() => _TrafficDetailState();
}

class _TrafficDetailState extends State<TrafficDetail>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${r.method} ${r.statusCode}',
                style: Theme.of(context).textTheme.titleSmall),
            Text(r.url, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Request'),
            Tab(text: 'Response'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _RequestView(record: r),
          _ResponseView(record: r, cs: cs),
        ],
      ),
    );
  }
}

class _RequestView extends StatefulWidget {
  const _RequestView({required this.record});
  final TrafficRecord record;

  @override
  State<_RequestView> createState() => _RequestViewState();
}

class _RequestViewState extends State<_RequestView> {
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
    final bodySmall = Theme.of(context).textTheme.bodySmall;
    final cs = Theme.of(context).colorScheme;

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        children: [
          _SectionTitle(title: 'Headers'),
          const SizedBox(height: 4),
          if (widget.record.requestHeaders.isEmpty)
            Text('No headers', style: bodySmall?.copyWith(color: cs.outline))
          else
            ...widget.record.requestHeaders.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('${e.key}: ${e.value}',
                      style: bodySmall?.copyWith(fontFamily: 'monospace'),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                )),
          if (widget.record.requestBody != null && widget.record.requestBody!.isNotEmpty) ...[
            const SizedBox(height: 16),
            _SectionTitle(title: 'Body (${widget.record.requestBody!.length} chars)'),
            const SizedBox(height: 4),
            _BodyBox(body: widget.record.requestBody!),
          ],
        ],
      ),
    );
  }
}

class _ResponseView extends StatefulWidget {
  const _ResponseView({required this.record, required this.cs});
  final TrafficRecord record;
  final ColorScheme cs;

  @override
  State<_ResponseView> createState() => _ResponseViewState();
}

class _ResponseViewState extends State<_ResponseView> {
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
    final bodySmall = Theme.of(context).textTheme.bodySmall;

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            _SectionTitle(title: 'Status'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (widget.record.statusCode < 400 ? Colors.green : Colors.red)
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text('${widget.record.statusCode}',
                  style: TextStyle(
                    color: widget.record.statusCode < 400 ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                  )),
            ),
          ]),
          const SizedBox(height: 4),
          Text('${widget.record.durationMs}ms · ${widget.record.responseSize} bytes',
              style: bodySmall?.copyWith(color: widget.cs.outline)),
          const SizedBox(height: 16),
          _SectionTitle(title: 'Headers'),
          const SizedBox(height: 4),
          if (widget.record.responseHeaders.isEmpty)
            Text('No headers', style: bodySmall?.copyWith(color: widget.cs.outline))
          else
            ...widget.record.responseHeaders.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('${e.key}: ${e.value}',
                      style: bodySmall?.copyWith(fontFamily: 'monospace'),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                )),
          if (widget.record.responseBody != null && widget.record.responseBody!.isNotEmpty) ...[
            const SizedBox(height: 16),
            _SectionTitle(title: 'Body (${widget.record.responseBody!.length} chars)'),
            const SizedBox(height: 4),
            _BodyBox(body: widget.record.responseBody!),
          ],
        ],
      ),
    );
  }
}

class _BodyBox extends StatelessWidget {
  const _BodyBox({required this.body});
  final String body;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: SelectableText(
        body.length > 50000 ? '${body.substring(0, 50000)}\n\n... (truncated)' : body,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.w600));
  }
}
