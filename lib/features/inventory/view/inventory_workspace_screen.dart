import 'package:flutter/material.dart';

import 'movements_screen.dart';
import 'stock_adjustment_screen.dart';

class InventoryWorkspaceScreen extends StatefulWidget {
  const InventoryWorkspaceScreen({
    super.key,
    required this.onAdjustmentSaved,
    required this.onSubviewSelected,
  });

  final VoidCallback onAdjustmentSaved;
  final void Function(int index, bool previouslyBuilt) onSubviewSelected;

  @override
  State<InventoryWorkspaceScreen> createState() =>
      _InventoryWorkspaceScreenState();
}

class _InventoryWorkspaceScreenState extends State<InventoryWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  var _selectedIndex = 0;
  var _adjustmentBuilt = true;
  var _movementsBuilt = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging ||
        _tabController.index == _selectedIndex) {
      return;
    }
    final index = _tabController.index;
    final previouslyBuilt = index == 0 ? _adjustmentBuilt : _movementsBuilt;
    setState(() {
      _selectedIndex = index;
      if (index == 0) {
        _adjustmentBuilt = true;
      } else {
        _movementsBuilt = true;
      }
    });
    widget.onSubviewSelected(index, previouslyBuilt);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Inventory'),
      bottom: TabBar(
        controller: _tabController,
        tabs: const [
          Tab(key: Key('inventory-tab-adjustment'), text: 'Adjust stock'),
          Tab(key: Key('inventory-tab-ledger'), text: 'Movement ledger'),
        ],
      ),
    ),
    body: TabBarView(
      controller: _tabController,
      children: [
        _adjustmentBuilt
            ? StockAdjustmentScreen(
                showAppBar: false,
                onAdjustmentSaved: widget.onAdjustmentSaved,
              )
            : const SizedBox.shrink(),
        _movementsBuilt
            ? const MovementsScreen(showAppBar: false)
            : const SizedBox.shrink(),
      ],
    ),
  );
}
