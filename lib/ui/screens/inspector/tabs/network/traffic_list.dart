import 'package:flutter/material.dart';

import '../../../../../domain/models/severity.dart';
import '../../../../../services/proxy/traffic_record.dart';
import '../../../../theme/app_tokens.dart';
import '../../../../theme/typography.dart';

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
            Icon(
              Icons.network_check,
              size: 48,
              color: AppColors.textTertiary(context),
            ),
            const SizedBox(height: AppTokens.space3),
            Text(
              'No captured traffic',
              style: SecureappsTypography.headingSm(
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space1),
            Text(
              'Press Capture to start intercepting HTTP/HTTPS traffic',
              style: SecureappsTypography.bodyMd(
                color: AppColors.textSecondary(context),
              ),
            ),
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
            Divider(height: 1, color: AppColors.hairline(context)),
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

  Severity _methodSeverity(String m) {
    switch (m) {
      case 'GET':
        return Severity.info;
      case 'POST':
        return Severity.low;
      case 'PUT':
        return Severity.medium;
      case 'DELETE':
        return Severity.critical;
      case 'CONNECT':
        return Severity.high;
      default:
        return Severity.info;
    }
  }

  Severity _statusSeverity(int code) {
    if (code >= 200 && code < 300) return Severity.low;
    if (code >= 300 && code < 400) return Severity.medium;
    if (code >= 400) return Severity.critical;
    return Severity.info;
  }

  @override
  Widget build(BuildContext context) {
    final methodColor = AppColors.severity(
      context,
      _methodSeverity(record.method),
    );
    final statusColor = AppColors.severity(
      context,
      _statusSeverity(record.statusCode),
    );

    return ListTile(
      dense: true,
      onTap: onTap,
      leading: SizedBox(
        width: 60,
        child: Text(
          record.method,
          style: SecureappsTypography.codeSm(
            color: methodColor,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      title: Text(
        record.path,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SecureappsTypography.codeSm(
          color: AppColors.textPrimary(context),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space1 + 2,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.severitySurface(
                context,
                _statusSeverity(record.statusCode),
              ),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(
                color: AppColors.severityBorder(
                  context,
                  _statusSeverity(record.statusCode),
                ),
              ),
            ),
            child: Text(
              '${record.statusCode}',
              style: SecureappsTypography.labelSm(color: statusColor),
            ),
          ),
          const SizedBox(width: AppTokens.space2),
          SizedBox(
            width: 50,
            child: Text(
              '${record.durationMs}ms',
              style: SecureappsTypography.codeSm(
                color: AppColors.textTertiary(context),
              ),
            ),
          ),
          SizedBox(width: 24, child: _sizeBadge(record.responseSize, context)),
        ],
      ),
    );
  }

  Widget _sizeBadge(int bytes, BuildContext context) {
    if (bytes < 1024) {
      return Text(
        '$bytes B',
        style: SecureappsTypography.labelSm(
          color: AppColors.textTertiary(context),
        ),
      );
    }
    final kb = bytes ~/ 1024;
    if (kb < 1024) {
      return Text(
        '${kb}KB',
        style: SecureappsTypography.labelSm(
          color: AppColors.textTertiary(context),
        ),
      );
    }
    return Text(
      '${kb ~/ 1024}MB',
      style: SecureappsTypography.labelSm(
        color: AppColors.textTertiary(context),
      ),
    );
  }
}
