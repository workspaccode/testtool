import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/scan_providers.dart';
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_title_bar.dart';
import 'tabs/ai_chat_tab.dart';
import 'tabs/category_tab.dart';
import 'tabs/dependency_graph_tab.dart';
import 'tabs/network_tab.dart';
import 'tabs/overview_tab.dart';
import 'tabs/webview_report_tab.dart';
import 'tabs/widget_tree_tab.dart';

class EscapeIntent extends Intent {
  const EscapeIntent();
}

class InspectorScreen extends ConsumerStatefulWidget {
  const InspectorScreen({super.key});

  @override
  ConsumerState<InspectorScreen> createState() => _InspectorScreenState();
}

class _InspectorScreenState extends ConsumerState<InspectorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const _tabs = <({IconData icon, String label})>[
    (icon: Icons.dashboard_outlined, label: 'Overview'),
    (icon: Icons.category_outlined, label: 'By Category'),
    (icon: Icons.account_tree_outlined, label: 'Dependencies'),
    (icon: Icons.widgets_outlined, label: 'Widget Tree'),
    (icon: Icons.html_outlined, label: 'HTML Report'),
    (icon: Icons.network_check, label: 'Network'),
    (icon: Icons.auto_awesome, label: 'AI'),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(latestResultProvider);

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.escape): const EscapeIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          EscapeIntent: CallbackAction<EscapeIntent>(
            onInvoke: (_) {
              context.pop();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: AppColors.window(context),
            body: Column(
              children: [
                AppTitleBar(
                  title: 'Inspector',
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back, size: 18),
                    onPressed: () => context.pop(),
                    tooltip: 'Back to results (Esc)',
                  ),
                ),
                _tabStrip(context),
                Container(height: 1, color: AppColors.hairline(context)),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      OverviewTab(result: result),
                      CategoryTab(result: result),
                      const DependencyGraphTab(),
                      const WidgetTreeTab(),
                      const WebviewReportTab(),
                      const NetworkTab(),
                      const AiChatTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Dense custom tab strip: accent text + 2px underline on the active tab.
  Widget _tabStrip(BuildContext context) {
    return Container(
      height: AppTokens.tabBarHeight,
      color: AppColors.window(context),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
        itemCount: _tabs.length,
        itemBuilder: (context, i) {
          final tab = _tabs[i];
          final selected = i == _tabController.index;
          return InkWell(
            onTap: () => _tabController.animateTo(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space3),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected
                        ? AppColors.accent(context)
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    tab.icon,
                    size: 14,
                    color: selected
                        ? AppColors.accent(context)
                        : AppColors.textSecondary(context),
                  ),
                  const SizedBox(width: AppTokens.space2),
                  Text(
                    tab.label,
                    style: SecureappsTypography.labelMd(
                      color: selected
                          ? AppColors.accent(context)
                          : AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
