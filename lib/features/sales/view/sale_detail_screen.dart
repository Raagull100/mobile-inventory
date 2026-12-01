import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_empty_view.dart';
import '../../../core/widgets/app_loader.dart';
import '../models/sales_models.dart';
import '../repository/sales_repository.dart';
import '../viewmodel/sale_detail_view_model.dart';
import 'sales_widgets.dart';

class SaleDetailScreen extends StatefulWidget {
  const SaleDetailScreen({super.key, required this.saleId});
  final String saleId;

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  var _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SaleDetailViewModel>().load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: Get.back,
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Sale details'),
    ),
    body:
        Selector<
          SaleDetailViewModel,
          ({SaleDetailResponse? detail, bool loading, String? error})
        >(
          selector: (_, model) => (
            detail: model.detail,
            loading: model.isLoading,
            error: model.error,
          ),
          builder: (context, state, _) {
            if (state.loading && state.detail == null) {
              return const AppLoader(label: 'Loading sale details');
            }
            if (state.error != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 42),
                      const SizedBox(height: 12),
                      Text(state.error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('sale-detail-retry'),
                        onPressed: state.loading
                            ? null
                            : () => context.read<SaleDetailViewModel>().load(
                                deduplicate: false,
                              ),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final detail = state.detail;
            if (detail == null) {
              return const AppEmptyView(
                message: 'Sale details are unavailable.',
              );
            }
            return _SaleDetailContent(detail: detail);
          },
        ),
  );
}

class _SaleDetailContent extends StatelessWidget {
  const _SaleDetailContent({required this.detail});
  final SaleDetailResponse detail;

  @override
  Widget build(BuildContext context) {
    final sale = detail.sale;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sale.saleNumber,
                        key: const Key('sale-detail-number'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    SaleStatusBadge(status: sale.status),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '\$${sale.totalAmount}',
                  key: const Key('sale-detail-total'),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text('Created ${formatSaleDate(sale.createdAt)}'),
                if (sale.createdByName != null)
                  Text('By ${sale.createdByName}'),
                if (sale.status == SaleStatus.cancelled) ...[
                  const Divider(height: 28),
                  Text(
                    'Cancellation details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (sale.cancelReason?.isNotEmpty == true)
                    _DetailRow(label: 'Reason', value: sale.cancelReason!),
                  if (sale.cancelledAt != null)
                    _DetailRow(
                      label: 'Cancelled at',
                      value: formatSaleDate(sale.cancelledAt!),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Items sold', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (detail.items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('This sale has no item details.'),
            ),
          ),
        for (final item in detail.items)
          Card(
            key: Key('sale-detail-item-${item.id}'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName ?? 'Deleted product',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (item.productSku != null) Text('SKU ${item.productSku}'),
                  const SizedBox(height: 8),
                  _DetailRow(label: 'Quantity', value: '${item.quantity}'),
                  _DetailRow(label: 'Unit price', value: '\$${item.unitPrice}'),
                  _DetailRow(label: 'Line total', value: '\$${item.lineTotal}'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 130, child: Text(label)),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

Future<void> openSaleDetail(BuildContext context, String saleId) async {
  final repository = context.read<SalesRepository>();
  await Get.to<void>(
    () => ChangeNotifierProvider(
      create: (_) =>
          SaleDetailViewModel(repository: repository, saleId: saleId),
      child: SaleDetailScreen(saleId: saleId),
    ),
  );
}
