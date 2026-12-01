import 'package:flutter/material.dart';

import '../models/sales_models.dart';
import 'new_sale_screen.dart';
import 'sales_history_screen.dart';

class SalesWorkspaceScreen extends StatefulWidget {
  const SalesWorkspaceScreen({
    super.key,
    required this.onSaleCreated,
    required this.onHistoryBuilt,
  });

  final Future<void> Function(CreatedSaleSummary sale) onSaleCreated;
  final VoidCallback onHistoryBuilt;

  @override
  State<SalesWorkspaceScreen> createState() => _SalesWorkspaceScreenState();
}

class _SalesWorkspaceScreenState extends State<SalesWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  var _historyBuilt = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging || _tabs.index == 0 || _historyBuilt) return;
    setState(() => _historyBuilt = true);
    widget.onHistoryBuilt();
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Sales'),
      bottom: TabBar(
        controller: _tabs,
        tabs: const [
          Tab(key: Key('sales-tab-new'), text: 'New sale'),
          Tab(key: Key('sales-tab-history'), text: 'History'),
        ],
      ),
    ),
    body: TabBarView(
      controller: _tabs,
      children: [
        NewSaleScreen(showAppBar: false, onSaleCreated: widget.onSaleCreated),
        _historyBuilt
            ? const SalesHistoryScreen(showAppBar: false)
            : const SizedBox.shrink(),
      ],
    ),
  );
}
