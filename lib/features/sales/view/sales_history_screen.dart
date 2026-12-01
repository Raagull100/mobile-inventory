import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_empty_view.dart';
import '../models/sales_models.dart';
import '../repository/sales_repository.dart';
import '../viewmodel/sale_detail_view_model.dart';
import '../viewmodel/sales_list_view_model.dart';
import 'sale_detail_screen.dart';
import 'sales_widgets.dart';

class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key, this.showAppBar = true});
  final bool showAppBar;

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  var _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<SalesListViewModel>().initialize());
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.showAppBar
        ? AppBar(title: const Text('Sales history'))
        : null,
    body: RefreshIndicator(
      onRefresh: context.read<SalesListViewModel>().refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const [
          _SalesFilters(),
          SizedBox(height: 12),
          _SalesResults(),
        ],
      ),
    ),
  );
}

class _SalesFilters extends StatelessWidget {
  const _SalesFilters();

  @override
  Widget build(BuildContext context) =>
      Selector<
        SalesListViewModel,
        ({
          SaleStatus? status,
          bool myOnly,
          bool canMine,
          bool loading,
          bool hasFilters,
        })
      >(
        selector: (_, model) => (
          status: model.status,
          myOnly: model.myOnly,
          canMine: model.canFilterMine,
          loading: model.isLoading,
          hasFilters: model.hasFilters,
        ),
        builder: (context, state, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.loading) const LinearProgressIndicator(),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 220,
                  child: KeyedSubtree(
                    key: ValueKey(state.status),
                    child: DropdownButtonFormField<SaleStatus?>(
                      key: const Key('sales-status-filter'),
                      initialValue: state.status,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<SaleStatus?>(
                          value: null,
                          child: Text('All statuses'),
                        ),
                        ...SaleStatus.values.map(
                          (status) => DropdownMenuItem<SaleStatus?>(
                            value: status,
                            child: Text(status.label),
                          ),
                        ),
                      ],
                      onChanged: state.loading
                          ? null
                          : context.read<SalesListViewModel>().setStatus,
                    ),
                  ),
                ),
                if (state.canMine)
                  FilterChip(
                    key: const Key('sales-my-only-filter'),
                    label: const Text('My sales'),
                    selected: state.myOnly,
                    onSelected: state.loading
                        ? null
                        : context.read<SalesListViewModel>().setMyOnly,
                  ),
                if (state.hasFilters)
                  TextButton.icon(
                    key: const Key('sales-clear-filters'),
                    onPressed: state.loading
                        ? null
                        : context.read<SalesListViewModel>().clearFilters,
                    icon: const Icon(Icons.clear),
                    label: const Text('Clear filters'),
                  ),
              ],
            ),
          ],
        ),
      );
}

class _SalesResults extends StatelessWidget {
  const _SalesResults();

  @override
  Widget build(BuildContext context) =>
      Selector<
        SalesListViewModel,
        ({
          List<SaleListItem> items,
          SalesPagination pagination,
          bool loading,
          String? error,
        })
      >(
        selector: (_, model) => (
          items: model.items,
          pagination: model.pagination,
          loading: model.isLoading,
          error: model.error,
        ),
        builder: (context, state, _) {
          if (state.error != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 8),
                  Text(state.error!, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('sales-history-retry'),
                    onPressed: state.loading
                        ? null
                        : context.read<SalesListViewModel>().refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (state.loading && state.items.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (state.items.isEmpty) {
            return const SizedBox(
              height: 220,
              child: AppEmptyView(
                icon: Icons.receipt_long_outlined,
                message: 'No sales match these filters.',
              ),
            );
          }
          return Column(
            children: [
              for (final sale in state.items)
                _SaleListCard(
                  sale: sale,
                  onTap: () => _openSale(context, sale.id),
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Page ${state.pagination.page} of ${state.pagination.totalPages}',
                  ),
                  Row(
                    children: [
                      IconButton(
                        key: const Key('sales-previous-page'),
                        tooltip: 'Previous page',
                        onPressed: state.loading || state.pagination.page <= 1
                            ? null
                            : () => context.read<SalesListViewModel>().goToPage(
                                state.pagination.page - 1,
                              ),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        key: const Key('sales-next-page'),
                        tooltip: 'Next page',
                        onPressed:
                            state.loading ||
                                state.pagination.page >=
                                    state.pagination.totalPages
                            ? null
                            : () => context.read<SalesListViewModel>().goToPage(
                                state.pagination.page + 1,
                              ),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      );

  void _openSale(BuildContext context, String saleId) {
    final repository = context.read<SalesRepository>();
    Get.to<void>(
      () => ChangeNotifierProvider(
        create: (_) =>
            SaleDetailViewModel(repository: repository, saleId: saleId),
        child: SaleDetailScreen(saleId: saleId),
      ),
    );
  }
}

class _SaleListCard extends StatelessWidget {
  const _SaleListCard({required this.sale, required this.onTap});
  final SaleListItem sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: Key('sale-row-${sale.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    sale.saleNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                SaleStatusBadge(status: sale.status),
              ],
            ),
            const SizedBox(height: 8),
            Text('\$${sale.totalAmount} · ${sale.itemCount} items'),
            const SizedBox(height: 4),
            Text(
              'By ${sale.createdByName ?? 'Unknown user'} · ${formatSaleDate(sale.createdAt)}',
            ),
          ],
        ),
      ),
    ),
  );
}
