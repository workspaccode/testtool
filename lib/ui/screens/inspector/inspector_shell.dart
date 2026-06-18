import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/scan_providers.dart';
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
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
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
                tooltip: 'Back to results (Esc)',
              ),
              title: const Text('Inspector — Secureapps'),
              bottom: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: const [
                  Tab(icon: Icon(Icons.dashboard_outlined), text: 'Overview'),
                  Tab(icon: Icon(Icons.category_outlined), text: 'By Category'),
                  Tab(icon: Icon(Icons.account_tree_outlined), text: 'Dependencies'),
                  Tab(icon: Icon(Icons.widgets_outlined), text: 'Widget Tree'),
                  Tab(icon: Icon(Icons.html_outlined), text: 'HTML Report'),
                  Tab(icon: Icon(Icons.network_check), text: 'Network'),
                  Tab(icon: Icon(Icons.auto_awesome), text: 'AI'),
                ],
              ),
            ),
            body: TabBarView(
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
        ),
      ),
    );
  }
}
