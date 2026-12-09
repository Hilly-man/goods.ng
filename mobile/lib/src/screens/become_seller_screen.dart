import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../core/api_exception.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class BecomeSellerScreen extends StatefulWidget {
  const BecomeSellerScreen({super.key});

  @override
  State<BecomeSellerScreen> createState() => _BecomeSellerScreenState();
}

class _BecomeSellerScreenState extends State<BecomeSellerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _store = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  String? _state;
  String _sellerType = 'individual';
  bool _saving = false;

  @override
  void dispose() {
    _store.dispose();
    _description.dispose();
    _city.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AuthController>().becomeSeller(
        storeName: _store.text,
        state: _state!,
        city: _city.text,
        description: _description.text,
        address: _address.text,
        businessPhone: _phone.text,
        sellerType: _sellerType,
      );
      if (!mounted) return;
      showSnack(context, 'Your store is live. Start listing items!');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(
          context,
          e.fieldErrors.values.isNotEmpty
              ? e.fieldErrors.values.first
              : e.message,
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Become a seller')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Brand.brand800, Brand.brand700],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.storefront_outlined,
                          color: Brand.accent500,
                          size: 24,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Open your store',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'List your products, chat with buyers, negotiate offers and get paid through Protected Checkout.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'How are you selling?',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'individual',
                    label: Text('As an individual'),
                    icon: Icon(Icons.person_outline),
                  ),
                  ButtonSegment(
                    value: 'business',
                    label: Text('As a business'),
                    icon: Icon(Icons.business_outlined),
                  ),
                ],
                selected: {_sellerType},
                onSelectionChanged: (v) =>
                    setState(() => _sellerType = v.first),
              ),
              const SizedBox(height: 6),
              Text(
                _sellerType == 'individual'
                    ? 'To get verified you\'ll only need your own ID (NIN, passport, driver\'s licence or voter\'s card).'
                    : 'To get verified you\'ll verify yourself (the owner) with your ID first, then your CAC registration.',
                style: const TextStyle(
                  fontSize: 12,
                  color: Brand.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Until you\'re verified you can list, but buyers see "Not verified", your phone and WhatsApp stay hidden, and you can\'t withdraw.',
                style: TextStyle(
                  fontSize: 12,
                  color: Brand.amber800,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _store,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Store name',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) => (v ?? '').trim().length < 2
                    ? 'Enter your store name'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'What do you sell? (optional)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _state,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'State',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                items: kNigerianStates
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (value) => setState(() => _state = value),
                validator: (v) => v == null ? 'Select your state' : null,
              ),
              const SizedBox(height: 12),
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _address,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Store address (optional)',
                  prefixIcon: Icon(Icons.home_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Business phone (optional)',
                  hintText: '0803 123 4567',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Open my store'),
              ),
              const SizedBox(height: 10),
              const Text(
                'You can add verification documents later to earn a verified badge.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Brand.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
