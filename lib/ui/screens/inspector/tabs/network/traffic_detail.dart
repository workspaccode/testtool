import 'package:flutter/material.dart';

import '../../../../../domain/models/severity.dart';
import '../../../../../services/proxy/traffic_record.dart';
import '../../../../theme/app_tokens.dart';
import '../../../../theme/typography.dart';
import '../../../../widgets/code_block.dart';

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header bar
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space3,
            vertical: AppTokens.space2,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface(context),
            border: Border(
              bottom: BorderSide(color: AppColors.hairline(context)),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, size: 18),
                onPressed: widget.onBack,
                tooltip: 'Back to traffic list',
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${r.method} ${r.statusCode}',
                      style: SecureappsTypography.labelMd(
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    Text(
                      r.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SecureappsTypography.codeSm(
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Tab strip
        Container(
          height: AppTokens.tabBarHeight,
          decoration: BoxDecoration(
            color: AppColors.window(context),
            border: Border(
              bottom: BorderSide(color: AppColors.hairline(context)),
            ),
          ),
          child: TabBar(
            controller: _tabController,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            labelColor: AppColors.accent(context),
            unselectedLabelColor: AppColors.textSecondary(context),
            indicatorColor: AppColors.accent(context),
            indicatorSize: TabBarIndicatorSize.tab,
            labelStyle: SecureappsTypography.labelMd(
              color: AppColors.accent(context),
            ),
            unselectedLabelStyle: SecureappsTypography.labelMd(color: null),
            tabs: const [
              Tab(text: 'Request'),
              Tab(text: 'Response'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _RequestView(record: r),
              _ResponseView(record: r),
            ],
          ),
        ),
      ],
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
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(AppTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle(title: 'Headers'),
            const SizedBox(height: AppTokens.space1),
            if (widget.record.requestHeaders.isEmpty)
              Text(
                'No headers',
                style: SecureappsTypography.bodySm(
                  color: AppColors.textTertiary(context),
                ),
              )
            else
              ...widget.record.requestHeaders.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '${e.key}: ${e.value}',
                    style: SecureappsTypography.codeSm(
                      color: AppColors.textSecondary(context),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            if (widget.record.requestBody != null &&
                widget.record.requestBody!.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space4),
              _SectionTitle(
                title: 'Body (${widget.record.requestBody!.length} chars)',
              ),
              const SizedBox(height: AppTokens.space1),
              _BodyBox(body: widget.record.requestBody!),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResponseView extends StatefulWidget {
  const _ResponseView({required this.record});
  final TrafficRecord record;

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
    final r = widget.record;
    final statusSeverity = r.statusCode < 400
        ? Severity.low
        : Severity.critical;

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(AppTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const _SectionTitle(title: 'Status'),
                const SizedBox(width: AppTokens.space2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space2,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.severitySurface(context, statusSeverity),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(
                      color: AppColors.severityBorder(context, statusSeverity),
                    ),
                  ),
                  child: Text(
                    '${r.statusCode}',
                    style: SecureappsTypography.labelSm(
                      color: AppColors.severity(context, statusSeverity),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space1),
            Text(
              '${r.durationMs}ms · ${r.responseSize} bytes',
              style: SecureappsTypography.codeSm(
                color: AppColors.textTertiary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space4),
            const _SectionTitle(title: 'Headers'),
            const SizedBox(height: AppTokens.space1),
            if (r.responseHeaders.isEmpty)
              Text(
                'No headers',
                style: SecureappsTypography.bodySm(
                  color: AppColors.textTertiary(context),
                ),
              )
            else
              ...r.responseHeaders.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '${e.key}: ${e.value}',
                    style: SecureappsTypography.codeSm(
                      color: AppColors.textSecondary(context),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            if (r.responseBody != null && r.responseBody!.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space4),
              _SectionTitle(title: 'Body (${r.responseBody!.length} chars)'),
              const SizedBox(height: AppTokens.space1),
              _BodyBox(body: r.responseBody!),
            ],
          ],
        ),
      ),
    );
  }
}

class _BodyBox extends StatelessWidget {
  const _BodyBox({required this.body});
  final String body;

  @override
  Widget build(BuildContext context) {
    return CodeBlock(
      code: body.length > 50000
          ? '${body.substring(0, 50000)}\n\n... (truncated)'
          : body,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: SecureappsTypography.labelMd(
        color: AppColors.textPrimary(context),
      ),
    );
  }
}
