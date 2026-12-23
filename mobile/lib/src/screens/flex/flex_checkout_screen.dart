import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/flex.dart';
import '../../models/models.dart';
import '../../state/auth_controller.dart';
import '../../theme.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import 'flex_application_screen.dart';
import 'flex_common.dart';
import 'flex_hub_screen.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class FlexCheckoutScreen extends StatefulWidget {
  const FlexCheckoutScreen({super.key, required this.product});

  final ProductDetail product;

  @override
  State<FlexCheckoutScreen> createState() => _FlexCheckoutScreenState();
}

class _FlexCheckoutScreenState extends State<FlexCheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _street = TextEditingController();
  final _landmark = TextEditingController();
  final _note = TextEditingController();

  Map<String, dynamic>? _profile;
  List<FlexOption> _options = const [];
  FlexOption? _selected;
  int _deliveryIndex = 0;
  String? _state;
  String? _orderTotal;
  bool _loading = true;
  bool _quoting = false;
  bool _applying = false;
  bool _consent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    _name.text = user?.fullName ?? '';
    _phone.text = user?.phone?.replaceFirst('+234', '0') ?? '';
    _city.text = user?.city ?? '';
    _state = kNigerianStates.contains(user?.state) ? user?.state : null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _street.dispose();
    _landmark.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (context.read<FeaturesController>().comingSoon('flex')) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson('/bnpl/profile');
      if (!mounted) return;
      setState(() {
        _profile = data;
        _loading = false;
      });
      await _refreshQuote();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _refreshQuote() async {
    if (!mounted) return;
    setState(() {
      _quoting = true;
      _error = null;
    });
    final api = context.read<ApiClient>();
    try {
      final checkout = asMap(
        await api.post(
          '/checkout/quote',
          body: {
            'product_id': widget.product.id,
            'quantity': 1,
            'delivery_option_index': _deliveryIndex,
          },
        ),
      );
      final total = asString(checkout['total']) ?? widget.product.price;
      final quote = asMap(
        await api.getJson(
          '/bnpl/quote',
          query: {'product_id': widget.product.id, 'amount': total},
        ),
      );
      final options = asMapList(
        quote['options'],
      ).map(FlexOption.fromJson).toList();
      if (!mounted) return;
      setState(() {
        _orderTotal = total;
        _options = options;
        _selected = options.isEmpty
            ? null
            : options.firstWhere(
                (o) => o.tenorMonths == _selected?.tenorMonths,
                orElse: () => options.first,
              );
        _quoting = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _quoting = false;
        });
      }
    }
  }

  Future<void> _apply() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selected == null) {
      showSnack(context, 'Choose a repayment plan', error: true);
      return;
    }
    if (!_consent) {
      showSnack(
        context,
        'Consent is required to share your application with the lender',
        error: true,
      );
      return;
    }
    if (_state == null) {
      showSnack(context, 'Select your state', error: true);
      return;
    }
    setState(() => _applying = true);
    try {
      final data = asMap(
        await context.read<ApiClient>().post(
          '/bnpl/applications',
          body: {
            'product_id': widget.product.id,
            'quantity': 1,
            'delivery_option_index': _deliveryIndex,
            'address': {
              'full_name': _name.text.trim(),
              'phone': _phone.text.trim(),
              'state': _state,
              'city': _city.text.trim(),
              'street': _street.text.trim(),
              if (_landmark.text.trim().isNotEmpty)
                'landmark': _landmark.text.trim(),
            },
            if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
            'tenor_months': _selected!.tenorMonths,
            'consent': true,
          },
        ),
      );
      final status = asString(data['status']);
      final id = asString(data['id']);
      if (!mounted) return;
      if (status == 'declined') {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Application not approved'),
            content: Text(
              asString(data['decline_reason']) ??
                  'The lending partner could not approve this application.',
              style: const TextStyle(fontSize: 13.5, height: 1.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Open Goods Flex'),
              ),
            ],
          ),
        );
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const FlexHubScreen()),
          );
        }
        return;
      }
      if (id != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => FlexApplicationScreen(applicationId: id),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('flex')) {
      return const ComingSoonScreen(title: 'Pay small-small', feature: 'flex');
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Pay small-small')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) {
      return const LoadingView(message: 'Checking your Goods Flex limit…');
    }
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final p = widget.product;
    final profile = _profile ?? const {};
    final canApply = asBool(profile['can_apply']);
    final running = asMap(profile['running_plan']);
    final steps = asMap(profile['steps']);
    final credit =
        num.tryParse(asString(profile['available_to_spend']) ?? '0') ?? 0;
    final total = num.tryParse(_orderTotal ?? p.price) ?? 0;

    if (!canApply || running.isNotEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: webCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.event_busy_outlined,
                  size: 34,
                  color: Brand.brand600,
                ),
                const SizedBox(height: 10),
                Text(
                  running.isNotEmpty
                      ? 'You already have a running plan'
                      : 'Complete your Goods Flex profile',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  running.isNotEmpty
                      ? 'Only one Goods Flex plan can run at a time. Finish the current plan before starting another.'
                      : 'Goods Flex is available after a quick eligibility check (phone, BVN, bank statement and a guarantor).',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Brand.muted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                if (running.isNotEmpty)
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FlexApplicationScreen(
                          applicationId:
                              asString(running['application_id']) ?? '',
                        ),
                      ),
                    ),
                    child: const Text('View running plan'),
                  )
                else
                  FilledButton(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const FlexHubScreen(),
                        ),
                      );
                      _load();
                    },
                    child: const Text('Open Goods Flex'),
                  ),
                if (!canApply && steps.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Steps: ${[if (!asBool(steps['bvn'])) 'BVN', if (!asBool(steps['bank'])) 'bank statement', if (asString(steps['guarantor']) != 'consented') 'guarantor'].join(' · ')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: Brand.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          _OrderSummary(product: p, total: _orderTotal),
          const SizedBox(height: 12),
          if (total > credit)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Brand.amber50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'This order is above your available limit (${money(credit.toStringAsFixed(2))}). '
                'You can still check the lender options, but approval may be limited.',
                style: const TextStyle(
                  fontSize: 12,
                  color: Brand.amber900,
                  height: 1.4,
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: webCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Repayment plan',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (_quoting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (_options.isEmpty)
                  const Text(
                    'The lender has no financing options for this amount.',
                    style: TextStyle(fontSize: 12.5, color: Brand.muted),
                  )
                else
                  Row(
                    children: [
                      for (var i = 0; i < _options.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: FlexOptionCard(
                            selected:
                                _selected?.tenorMonths ==
                                _options[i].tenorMonths,
                            tenorMonths: _options[i].tenorMonths,
                            monthly: _options[i].monthlyInstallment,
                            dueToday: _options[i].dueToday,
                            onTap: () =>
                                setState(() => _selected = _options[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                if (_selected != null) ...[
                  const SizedBox(height: 12),
                  FlexBreakdown(
                    downPayment: _selected!.downPayment,
                    bookingFee: _selected!.bookingFee,
                    dueToday: _selected!.dueToday,
                    financedAmount: _selected!.financedAmount,
                    financingCharge: _selected!.financingCharge,
                    monthly: _selected!.monthlyInstallment,
                    totalPayable: _selected!.totalPayable,
                    apr: _selected!.aprDisclosure,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: webCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Delivery',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < p.deliveryOptions.length; i++)
                  InkWell(
                    onTap: () {
                      setState(() => _deliveryIndex = i);
                      _refreshQuote();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            _deliveryIndex == i
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: _deliveryIndex == i
                                ? Brand.brand600
                                : Brand.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.deliveryOptions[i].label,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                Text(
                                  p.deliveryOptions[i].fee == '0'
                                      ? 'Free'
                                      : money(p.deliveryOptions[i].fee),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Brand.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: webCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Delivery address',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'Enter the recipient name'
                      : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone number',
                    hintText: '0803 123 4567',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a phone number' : null,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _state,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'State'),
                  items: kNigerianStates
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setState(() => _state = v),
                  validator: (v) => v == null ? 'Select a state' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'City / area'),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'Enter your city or area'
                      : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _street,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Street address',
                  ),
                  validator: (v) => (v ?? '').trim().length < 3
                      ? 'Enter your street address'
                      : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _landmark,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Landmark (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _note,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'Note to seller (optional)',
                    counterText: '',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              'I consent to sharing my application and eligibility data with the licensed lending partner, '
              'and I accept that final terms come from the lender.',
              style: TextStyle(fontSize: 11.5, height: 1.4),
            ),
          ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _applying || _selected == null || _quoting
                ? null
                : _apply,
            child: _applying
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _selected == null
                        ? 'Choose a plan'
                        : 'Apply for Goods Flex',
                  ),
          ),
          const SizedBox(height: 8),
          const Text(
            'The order is funded only after your down payment and the lender settlement reach escrow. '
            'The seller is paid after you confirm delivery.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.5, color: Brand.muted, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.product, this.total});

  final ProductDetail product;
  final String? total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: webCard(),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AppImage(
              url: product.images.isNotEmpty
                  ? product.images.first.thumbUrl
                  : product.thumbUrl,
              width: 64,
              height: 64,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${product.seller.storeName} · ${product.city}, ${product.state}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Brand.muted),
                ),
              ],
            ),
          ),
          PriceText(total ?? product.price, size: 14),
        ],
      ),
    );
  }
}
