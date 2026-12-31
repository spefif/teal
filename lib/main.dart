import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/screens/attendant_view_screen.dart';
import 'package:stocklite/screens/device_activity_screen.dart';
import 'package:stocklite/screens/file_stock_screen.dart';
import 'package:stocklite/screens/inventory_screen.dart';
import 'package:stocklite/screens/invite_member_screen.dart';
import 'package:stocklite/screens/loading_screen.dart';
import 'package:stocklite/screens/new_po_screen.dart';
import 'package:stocklite/screens/overview_screen.dart';
import 'package:stocklite/screens/product_detail_screen.dart';
import 'package:stocklite/screens/receipt_detail_screen.dart';
import 'package:stocklite/screens/record_sale_screen.dart';
import 'package:stocklite/screens/reports_screen.dart';
import 'package:stocklite/screens/sales_log_screen.dart';
import 'package:stocklite/screens/scan_screen.dart';
import 'package:stocklite/screens/settings_screen.dart';
import 'package:stocklite/screens/setup_screen.dart';
import 'package:stocklite/screens/suppliers_screen.dart';
import 'package:stocklite/screens/team_screen.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TealApp());
}

class TealApp extends StatefulWidget {
  const TealApp({super.key});

  @override
  State<TealApp> createState() => _TealAppState();
}

class _TealAppState extends State<TealApp> with WidgetsBindingObserver {
  final StockStore _store = StockStore();
  bool _fastSplashDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_store.bootstrap());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _store.handleAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (BuildContext context, _) {
        final Widget activeHome;

        if (!_store.isInitialized) {
          // Instant Option B frame while encrypted local vault decrypts (<30ms)
          activeHome = LaunchAuthScreen(
            key: const ValueKey<String>('boot_splash'),
            store: _store,
            playIntroSplash: true,
            fastReturningDevice: true,
          );
        } else if (!_store.isSignedIn) {
          // New/unverified device: Option B -> Option C rising dome + real Supabase login
          activeHome = LaunchAuthScreen(
            key: const ValueKey<String>('launch_auth'),
            store: _store,
            playIntroSplash: true,
            fastReturningDevice: false,
          );
        } else if (!_store.isSetupComplete) {
          // Authenticated Supabase user not yet linked to a shop
          activeHome = SetupScreen(
            key: const ValueKey<String>('setup_workspace'),
            store: _store,
          );
        } else if (_store.fastVerifiedLocally && !_fastSplashDone) {
          // Returning verified device: brief Option B splash -> straight into workspace (zero network wait)
          activeHome = LaunchAuthScreen(
            key: const ValueKey<String>('fast_unlock_splash'),
            store: _store,
            playIntroSplash: true,
            fastReturningDevice: true,
            onFastUnlockFinished: () {
              if (mounted) setState(() => _fastSplashDone = true);
            },
          );
        } else {
          activeHome = MainShell(
            key: ValueKey<String>('shell_${_store.currentUser.id}'),
            store: _store,
          );
        }

        return MaterialApp(
          title: 'Teal by spefifjid',
          debugShowCheckedModeBanner: false,
          theme: buildTealTheme(),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 360),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: activeHome,
          ),
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  final StockStore store;
  const MainShell({super.key, required this.store});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  bool _filterLowStockOnInventory = false;

  void _push(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  void _openFileStock() => _push(FileStockScreen(store: widget.store));

  void _openRecordSale({String? productId}) => _push(
        RecordSaleScreen(
          store: widget.store,
          initialProductId: productId,
          onOpenFileStock: _openFileStock,
        ),
      );

  void _openProductDetail(Product p) => _push(
        ProductDetailScreen(
          store: widget.store,
          productId: p.id,
          onRecordSale: () => _openRecordSale(productId: p.id),
        ),
      );

  void _openReceipt(Sale sale) => _push(
        ReceiptDetailScreen(store: widget.store, saleId: sale.id),
      );

  void _openScan() => _push(
        ScanScreen(
          store: widget.store,
          onOpenSaleForProduct: (String id) => _openRecordSale(productId: id),
          onOpenProductDetail: _openProductDetail,
        ),
      );

  void _openNewPo() => _push(NewPoScreen(store: widget.store));

  void _openSuppliers() => _push(
        SuppliersScreen(store: widget.store, onOpenNewPo: _openNewPo),
      );

  void _openReports() => _push(ReportsScreen(store: widget.store));

  void _openInvite() => _push(InviteMemberScreen(store: widget.store));

  void _openDevices() => _push(DeviceActivityScreen(store: widget.store));

  void _openTeam() => _push(
        TeamScreen(
          store: widget.store,
          onOpenInvite: _openInvite,
          onOpenDevices: _openDevices,
        ),
      );

  Future<void> _editShopName() async {
    final TextEditingController ctrl =
        TextEditingController(text: widget.store.shopName);
    final String? updated = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Edit Shop Name'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Shop Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated != null && updated.trim().isNotEmpty) {
      widget.store.updateShopProfile(shopName: updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final bool isAttendantHome = !widget.store.isAdminOrOwner;
        final int pending = widget.store.pendingSyncCount;

        final List<Widget> tabs = [
          isAttendantHome
              ? AttendantViewScreen(
                  store: widget.store,
                  onOpenRecordSale: () => _openRecordSale(),
                  onOpenReceipt: _openReceipt,
                )
              : OverviewScreen(
                  store: widget.store,
                  onOpenFileStock: _openFileStock,
                  onOpenRecordSale: () => _openRecordSale(),
                  onOpenLowStock: () => setState(() {
                    _filterLowStockOnInventory = true;
                    _tabIndex = 1;
                  }),
                ),
          InventoryScreen(
            store: widget.store,
            initialLowStockOnly: _filterLowStockOnInventory,
            onOpenProductDetail: _openProductDetail,
            onSelectProductForSale: (String id) =>
                _openRecordSale(productId: id),
            onOpenFileStock: _openFileStock,
          ),
          SalesLogScreen(
            store: widget.store,
            onOpenReceipt: _openReceipt,
          ),
          SettingsScreen(
            store: widget.store,
            onOpenScan: _openScan,
            onOpenSuppliers: _openSuppliers,
            onOpenReports: _openReports,
            onOpenTeam: _openTeam,
            onOpenDevices: _openDevices,
            onOpenFileStock: _openFileStock,
            onEditShopName: _editShopName,
          ),
        ];

        return Container(
          color: AppColors.milkBackdrop,
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Scaffold(
              body: IndexedStack(index: _tabIndex, children: tabs),
              bottomNavigationBar: Container(
                decoration: const BoxDecoration(
                  color: AppColors.milkPure,
                  border: Border(top: BorderSide(color: AppColors.border)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.plumShadow,
                      blurRadius: 12,
                      offset: Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _NavTabItem(
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Overview',
                          selected: _tabIndex == 0,
                          onTap: () => setState(() {
                            _tabIndex = 0;
                            _filterLowStockOnInventory = false;
                          }),
                        ),
                        _NavTabItem(
                          icon: Icons.inventory_2_outlined,
                          activeIcon: Icons.inventory_2_rounded,
                          label: 'Inventory',
                          selected: _tabIndex == 1,
                          onTap: () => setState(() => _tabIndex = 1),
                        ),
                        _NavTabItem(
                          icon: Icons.receipt_long_outlined,
                          activeIcon: Icons.receipt_long_rounded,
                          label: 'Sales',
                          selected: _tabIndex == 2,
                          showBadgeDot: pending > 0,
                          onTap: () => setState(() {
                            _tabIndex = 2;
                            _filterLowStockOnInventory = false;
                          }),
                        ),
                        _NavTabItem(
                          icon: isAttendantHome
                              ? Icons.person_outline_rounded
                              : Icons.more_horiz_rounded,
                          activeIcon: isAttendantHome
                              ? Icons.person_rounded
                              : Icons.more_horiz_rounded,
                          label: isAttendantHome ? 'Profile' : 'More',
                          selected: _tabIndex == 3,
                          onTap: () => setState(() {
                            _tabIndex = 3;
                            _filterLowStockOnInventory = false;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final bool showBadgeDot;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    this.showBadgeDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? AppColors.plum : AppColors.textMuted;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? AppColors.plumSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(selected ? activeIcon : icon, color: color, size: 21),
                  if (showBadgeDot)
                    Positioned(
                      right: -3,
                      top: -2,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: AppColors.warning,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.milkPure,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
