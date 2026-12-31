import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/supplier_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 11 — Suppliers & Purchase Orders (100% live data).
class SuppliersScreen extends StatefulWidget {
  final StockStore store;
  final VoidCallback onOpenNewPo;

  const SuppliersScreen({
    super.key,
    required this.store,
    required this.onOpenNewPo,
  });

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  String _tab = 'ALL';

  Future<void> _showAddSupplierDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController phoneCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Add Supplier'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Supplier Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Contact Phone'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (Optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      widget.store.addSupplier(
        name: nameCtrl.text,
        phone: phoneCtrl.text,
        notes: notesCtrl.text,
      );
      if (mounted) showAppSnack(context, 'Added supplier.');
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final List<PurchaseOrder> allOrders = widget.store.purchaseOrders;
        final List<PurchaseOrder> pendingOrders =
            allOrders.where((PurchaseOrder po) => po.status == PoStatus.pending).toList();
        final List<PurchaseOrder> visible =
            _tab == 'PENDING' ? pendingOrders : allOrders;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Suppliers & Orders'),
                Text(
                  '${allOrders.length} purchase order(s)',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(86, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: _tab == 'SUPPLIERS'
                      ? _showAddSupplierDialog
                      : widget.onOpenNewPo,
                  child: Text(
                    _tab == 'SUPPLIERS' ? '+ Supplier' : '+ New PO',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                children: [
                  Row(
                    children: [
                      FilterChipPill(
                        label: 'All Orders',
                        active: _tab == 'ALL',
                        onTap: () => setState(() => _tab = 'ALL'),
                      ),
                      const SizedBox(width: 8),
                      FilterChipPill(
                        label: 'Pending (${pendingOrders.length})',
                        active: _tab == 'PENDING',
                        onTap: () => setState(() => _tab = 'PENDING'),
                      ),
                      const SizedBox(width: 8),
                      FilterChipPill(
                        label: 'Suppliers (${widget.store.suppliers.length})',
                        active: _tab == 'SUPPLIERS',
                        onTap: () => setState(() => _tab = 'SUPPLIERS'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_tab == 'SUPPLIERS') ...[
                    if (widget.store.suppliers.isEmpty)
                      EmptyStateCard(
                        icon: Icons.storefront_outlined,
                        title: 'No suppliers added yet',
                        subtitle: 'Save your regular vendors for faster restocking.',
                        actionLabel: '+ Add Supplier',
                        onAction: _showAddSupplierDialog,
                      )
                    else
                      ...widget.store.suppliers.map((Supplier s) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SectionCard(
                            child: Row(
                              children: [
                                InitialBadge(initials: s.initials),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.plum,
                                        ),
                                      ),
                                      if (s.contactPhone.isNotEmpty ||
                                          s.notes.isNotEmpty)
                                        Text(
                                          s.contactPhone.isNotEmpty
                                              ? s.contactPhone
                                              : s.notes,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ] else if (visible.isEmpty)
                    EmptyStateCard(
                      icon: Icons.local_shipping_outlined,
                      title: 'No purchase orders yet',
                      subtitle:
                          'Create a PO to track restocks before they arrive.',
                      actionLabel: '+ New PO',
                      onAction: widget.onOpenNewPo,
                    )
                  else
                    ...visible.map((PurchaseOrder po) {
                      final bool isPending = po.status == PoStatus.pending;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  InitialBadge(
                                    initials: po.supplierInitials,
                                    size: 36,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      po.supplierName,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.plum,
                                      ),
                                    ),
                                  ),
                                  isPending
                                      ? StatusPill.pending()
                                      : const StatusPill(
                                          label: 'RECEIVED',
                                          background: AppColors.successSoft,
                                          textColor: AppColors.success,
                                          borderColor: AppColors.successBorder,
                                        ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '${po.productName} • ${formatUnitDisplay(po.qtyOrdered, po.unitLabel)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.plumDeep,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Cost ${formatMoney(po.totalCost, widget.store.currency)} • ${po.etaLabel}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted,
                                  fontFeatures: AppText.tabular,
                                ),
                              ),
                              if (isPending) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(38),
                                      backgroundColor: AppColors.plumSoft,
                                      foregroundColor: AppColors.plum,
                                      side: const BorderSide(
                                        color: AppColors.plumBorder,
                                      ),
                                    ),
                                    onPressed: () {
                                      widget.store.markPoReceived(po.id);
                                      showAppSnack(
                                        context,
                                        'Received ${po.productName} & updated stock.',
                                      );
                                    },
                                    child: const Text(
                                      'Mark Received & Restock',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
