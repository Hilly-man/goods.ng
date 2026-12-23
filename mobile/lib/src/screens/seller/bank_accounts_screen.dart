import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'seller_common.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class BankAccountsScreen extends StatefulWidget {
  const BankAccountsScreen({super.key});

  @override
  State<BankAccountsScreen> createState() => _BankAccountsScreenState();
}

class _BankAccountsScreenState extends State<BankAccountsScreen> {
  List<Map<String, dynamic>> _accounts = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (context.read<FeaturesController>().comingSoon('payouts')) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().get('/seller/bank-accounts');
      if (mounted) {
        setState(() {
          _accounts = asMapList(data);
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _add() async {
    final formKey = GlobalKey<FormState>();
    final bankName = TextEditingController();
    final bankCode = TextEditingController();
    final accountName = TextEditingController();
    final accountNumber = TextEditingController();
    var isDefault = false;

    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add bank account'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: bankName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Bank name',
                      hintText: 'e.g. GTBank',
                    ),
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Enter the bank name'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: bankCode,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Bank code (optional)',
                      hintText: '058',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: accountName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Account name',
                      helperText: 'Exactly as it appears at the bank',
                    ),
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Enter the account name'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: accountNumber,
                    keyboardType: TextInputType.number,
                    maxLength: 11,
                    decoration: const InputDecoration(
                      labelText: 'Account number',
                      counterText: '',
                    ),
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      return digits.length < 10
                          ? 'Enter a valid 10- or 11-digit account number'
                          : null;
                    },
                  ),
                  SwitchListTile(
                    value: isDefault,
                    onChanged: (v) => setDialogState(() => isDefault = v),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Make this my default account'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(context, {
                  'bank_name': bankName.text.trim(),
                  if (bankCode.text.trim().isNotEmpty)
                    'bank_code': bankCode.text.trim(),
                  'account_name': accountName.text.trim(),
                  'account_number': accountNumber.text.trim(),
                  'is_default': isDefault,
                });
              },
              child: const Text('Save account'),
            ),
          ],
        ),
      ),
    );
    bankName.dispose();
    bankCode.dispose();
    accountName.dispose();
    accountNumber.dispose();
    if (payload == null || !mounted) return;
    try {
      await context.read<ApiClient>().post(
        '/seller/bank-accounts',
        body: payload,
      );
      if (mounted) showSnack(context, 'Bank account added');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _remove(Map<String, dynamic> account) async {
    if (!await showConfirm(
      context,
      title: 'Remove bank account?',
      message: 'You will not be able to withdraw to this account.',
      confirmLabel: 'Remove',
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    try {
      await context.read<ApiClient>().delete(
        '/seller/bank-accounts/${account['id']}',
      );
      if (mounted) showSnack(context, 'Bank account removed');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('payouts')) {
      return const ComingSoonScreen(title: 'Bank accounts', feature: 'payouts');
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Bank accounts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: Brand.brand700,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add account'),
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading bank accounts…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_accounts.isEmpty) {
      return const EmptyView(
        title: 'No bank account yet',
        subtitle:
            'Add a Nigerian bank account to receive payouts from your sales.',
        icon: Icons.account_balance_outlined,
      );
    }
    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          for (final account in _accounts)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: webCard(),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Brand.brand50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.account_balance_rounded,
                      color: Brand.brand700,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                asString(account['bank_name']) ?? 'Bank',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (asBool(account['is_default'])) ...[
                              const SizedBox(width: 6),
                              const StatusPill(label: 'Default', tone: 'good'),
                            ],
                            if (asBool(account['is_verified'])) ...[
                              const SizedBox(width: 6),
                              const StatusPill(label: 'Verified', tone: 'info'),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          asString(account['account_name']) ?? '',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Brand.muted,
                          ),
                        ),
                        Text(
                          '•••• ${asString(account['account_last4']) ?? ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Brand.muted,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _remove(account),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Brand.danger,
                      size: 20,
                    ),
                    tooltip: 'Remove account',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
