import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';
import 'order_detail_screen.dart';
import '../state/features_controller.dart';
import '../widgets/coming_soon.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.product});

  final ProductDetail product;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _street = TextEditingController();
  final _landmark = TextEditingController();

  late int _deliveryIndex = 0;
  final int _quantity = 1;
  CheckoutQuote? _quote;
  bool _quoting = false;
  bool _placing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    _name.text = user?.fullName ?? '';
    _phone.text = user?.phone?.replaceFirst('+234', '0') ?? '';
    _city.text = user?.city ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadQuote());
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _street.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _loadQuote() async {
    if (context.read<FeaturesController>().comingSoon('checkout')) return;
    if (!mounted) return;
    setState(() {
      _quoting = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().post(
        '/checkout/quote',
        body: {
          'product_id': widget.product.id,
          'quantity': _quantity,
          'delivery_option_index': _deliveryIndex,
        },
      );
      if (!mounted) return;
      setState(() {
        _quote = CheckoutQuote.fromJson(asMap(data));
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

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _placing = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().post(
        '/checkout',
        body: {
          'product_id': widget.product.id,
          'quantity': _quantity,
          'delivery_option_index': _deliveryIndex,
          'address': {
            'full_name': _name.text.trim(),
            'phone': _phone.text.trim(),
            'state': _selectedState,
            'city': _city.text.trim(),
            'street': _street.text.trim(),
            if (_landmark.text.trim().isNotEmpty)
              'landmark': _landmark.text.trim(),
          },
          'note': null,
        },
      );
      final map = asMap(data);
      final orderId = map['order_id']?.toString();
      final reference = map['payment_reference']?.toString();
      final url = map['authorization_url']?.toString();
      if (!mounted) return;
      setState(() => _placing = false);
      if (orderId == null) {
        showSnack(
          context,
          'Order created but no reference was returned',
          error: true,
        );
        return;
      }

      final paid = await _showPaymentSheet(
        orderId: orderId,
        authorizationUrl: url,
        reference: reference,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrderDetailScreen(orderId: orderId, justPlaced: true),
        ),
      );
      if (!paid) {
        showSnack(
          context,
          'Order created. You can retry payment from the order page.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.fieldErrors.values.isNotEmpty
              ? e.fieldErrors.values.first
              : e.message;
          _placing = false;
        });
      }
    }
  }

  Future<bool> _showPaymentSheet({
    required String orderId,
    String? authorizationUrl,
    String? reference,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      isScrollControlled: true,
      builder: (context) => _PaymentSheet(
        authorizationUrl: authorizationUrl,
        reference: reference,
      ),
    );
    return result ?? false;
  }

  String? _selectedState;

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('checkout')) {
      return const ComingSoonScreen(title: 'Checkout', feature: 'checkout');
    }
    final product = widget.product;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _OrderSummary(product: product, quantity: _quantity),
              const SizedBox(height: 16),
              const _SectionTitle('Delivery option'),
              ...List.generate(product.deliveryOptions.length, (i) {
                final option = product.deliveryOptions[i];
                final selected = _deliveryIndex == i;
                return InkWell(
                  onTap: () {
                    setState(() => _deliveryIndex = i);
                    _loadQuote();
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 2,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 20,
                          color: selected ? Brand.brand600 : Brand.muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                option.etaDays == 0
                                    ? 'Ready immediately'
                                    : 'About ${option.etaDays} day(s)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Brand.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          option.fee == '0' || option.fee == '0.00'
                              ? 'Free'
                              : money(option.fee),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              if (product.deliveryOptions.isEmpty)
                const Text(
                  'The seller has not set delivery options.',
                  style: TextStyle(color: Brand.muted),
                ),
              const SizedBox(height: 16),
              const _SectionTitle('Delivery address'),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v ?? '').trim().length < 2
                    ? 'Enter the recipient name'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  hintText: '0803 123 4567',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Enter a phone number' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedState,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'State',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                items: kNigerianStates
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (value) => setState(() => _selectedState = value),
                validator: (v) => v == null ? 'Select a state' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _city,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'City / area',
                  prefixIcon: Icon(Icons.location_city_outlined),
                ),
                validator: (v) => (v ?? '').trim().length < 2
                    ? 'Enter your city or area'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _street,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Street address',
                  prefixIcon: Icon(Icons.home_outlined),
                ),
                validator: (v) => (v ?? '').trim().length < 3
                    ? 'Enter your street address'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _landmark,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Landmark (optional)',
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(color: Brand.danger, fontSize: 13),
                ),
                const SizedBox(height: 10),
              ],
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Brand.line),
                ),
                child: Column(
                  children: [
                    _QuoteRow(
                      label: 'Item price',
                      value: _quote == null ? '—' : money(_quote!.subtotal),
                    ),
                    _QuoteRow(
                      label: 'Delivery',
                      value: _quote == null ? '—' : money(_quote!.deliveryFee),
                    ),
                    _QuoteRow(
                      label: 'Buyer protection',
                      value: _quote == null
                          ? '—'
                          : money(_quote!.protectionFee),
                    ),
                    const Divider(height: 20),
                    _QuoteRow(
                      label: 'Total',
                      value: _quoting || _quote == null
                          ? '…'
                          : money(_quote!.total),
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: Brand.muted,
                  ),
                  SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Your payment is held in escrow until you confirm delivery.',
                      style: TextStyle(fontSize: 11.5, color: Brand.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _placing || _quoting || _quote == null
                    ? null
                    : _placeOrder,
                child: _placing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text('Pay ${_quote == null ? '' : money(_quote!.total)}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.product, required this.quantity});

  final ProductDetail product;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Brand.line),
      ),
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
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.seller.storeName} · ${product.city}, ${product.state}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Brand.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  'Qty $quantity',
                  style: const TextStyle(fontSize: 11.5, color: Brand.muted),
                ),
              ],
            ),
          ),
          PriceText(product.price, size: 14),
        ],
      ),
    );
  }
}

class _QuoteRow extends StatelessWidget {
  const _QuoteRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: bold ? Brand.ink : Brand.muted,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 16 : 13,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({this.authorizationUrl, this.reference});

  final String? authorizationUrl;
  final String? reference;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  bool _checking = false;
  bool _opened = false;

  Future<void> _openProvider() async {
    final url = widget.authorizationUrl;
    if (url == null || url.isEmpty) {
      showSnack(
        context,
        'No payment link returned. Check the order page.',
        error: true,
      );
      return;
    }
    final uri = Uri.tryParse(AppConfig.webUrl(url));
    if (uri == null) return;
    setState(() => _opened = true);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showSnack(context, 'Could not open the payment page', error: true);
    }
  }

  Future<void> _checkPayment() async {
    final reference = widget.reference;
    if (reference == null || reference.isEmpty) {
      Navigator.pop(context, false);
      return;
    }
    setState(() => _checking = true);
    try {
      final data = await context.read<ApiClient>().post(
        '/payments/$reference/verify',
      );
      final map = asMap(data);
      final status = map['status']?.toString();
      if (!mounted) return;
      if (status == 'success' || status == 'successful' || status == 'paid') {
        Navigator.pop(context, true);
      } else {
        showSnack(
          context,
          'Payment is still pending. Complete it in the browser and try again.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.payments_outlined, size: 36, color: Brand.brand600),
          const SizedBox(height: 10),
          const Text(
            'Complete payment',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'Your order has been created. Complete payment in the secure checkout page, then return here to confirm.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Brand.muted, height: 1.4),
          ),
          if (AppConfig.origin.contains('localhost') ||
              AppConfig.origin.contains('127.0.0.1'))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Development mode: use the mock checkout page to simulate a successful payment.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Brand.muted.withValues(alpha: 0.9),
                ),
              ),
            ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _openProvider,
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(_opened ? 'Reopen payment page' : 'Open payment page'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _checking ? null : _checkPayment,
            child: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Brand.brand600,
                    ),
                  )
                : const Text('I have paid — check status'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Pay later'),
          ),
        ],
      ),
    );
  }
}
