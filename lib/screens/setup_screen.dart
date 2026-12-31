import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/duck_logo.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Post-login workspace linking screen (only shown when a verified Supabase user
/// is not yet linked to any shop). Supports either joining an employer via
/// invite code OR creating a new shop as Owner.
class SetupScreen extends StatefulWidget {
  final StockStore store;
  const SetupScreen({super.key, required this.store});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final TextEditingController _shopController = TextEditingController();
  final TextEditingController _ownerNameController = TextEditingController();
  final TextEditingController _inviteCodeController = TextEditingController();
  CurrencyOption _currency = CurrencyOption.ngn;
  bool _submitting = false;

  @override
  void dispose() {
    _shopController.dispose();
    _ownerNameController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _joinWithCode() async {
    final String code = _inviteCodeController.text.trim();
    if (code.isEmpty) {
      showAppSnack(context, 'Enter your shop invite code.', isError: true);
      return;
    }
    setState(() => _submitting = true);
    final AuthActionResult res = await widget.store.joinShopWithInviteCode(code);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!res.succeeded) {
      showAppSnack(context, res.message, isError: true);
    }
  }

  Future<void> _createShop() async {
    setState(() => _submitting = true);
    final AuthActionResult res = await widget.store.createNewShopWorkspace(
      shopName: _shopController.text,
      currency: _currency,
      ownerName: _ownerNameController.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!res.succeeded) {
      showAppSnack(context, res.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String email = widget.store.pendingEmail;

    return Scaffold(
      backgroundColor: AppColors.milkBackdrop,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Container(
            color: AppColors.milk,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(26, 36, 26, 28),
                    decoration: const BoxDecoration(
                      color: AppColors.plum,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(28),
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              onPressed: _submitting
                                  ? null
                                  : () => widget.store.signOut(),
                              icon: const Icon(
                                Icons.arrow_back,
                                color: AppColors.milk,
                              ),
                            ),
                          ),
                          const DuckLogo(height: 54, milkVariant: true),
                          const SizedBox(height: 12),
                          const Text(
                            'Link your workspace',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: AppColors.milk,
                              letterSpacing: -0.5,
                            ),
                          ),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Signed in as $email',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.warmGold,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionCard(
                          color: AppColors.milkWarm,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const FieldLabel('Invited by a shop Owner?'),
                              TextField(
                                controller: _inviteCodeController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration: const InputDecoration(
                                  hintText: 'Enter invite code',
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: _submitting ? null : _joinWithCode,
                                child: const Text('Join Existing Shop'),
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Row(
                            children: [
                              Expanded(child: Divider()),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'OR CREATE A NEW SHOP',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider()),
                            ],
                          ),
                        ),
                        const FieldLabel('Your Full Name'),
                        TextField(
                          controller: _ownerNameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Enter your name',
                          ),
                        ),
                        const SizedBox(height: 14),
                        const FieldLabel('Shop Name'),
                        TextField(
                          controller: _shopController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Enter your shop name',
                          ),
                        ),
                        const SizedBox(height: 16),
                        const FieldLabel('Display Currency'),
                        Row(
                          children:
                              CurrencyOption.values.map((CurrencyOption opt) {
                            final bool selected = _currency == opt;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: opt == CurrencyOption.gbp ? 0 : 8,
                                ),
                                child: InkWell(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.md),
                                  onTap: () => setState(() => _currency = opt),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppColors.plum
                                          : AppColors.milkPure,
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.md),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.plum
                                            : AppColors.borderStrong,
                                      ),
                                    ),
                                    child: Text(
                                      '${opt.symbol} ${opt.code}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? AppColors.milk
                                            : AppColors.plumDeep,
                                        fontFeatures: AppText.tabular,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 22),
                        ElevatedButton(
                          onPressed: _submitting ? null : _createShop,
                          child: _submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.milk,
                                  ),
                                )
                              : const Text('Create Shop as Owner'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
