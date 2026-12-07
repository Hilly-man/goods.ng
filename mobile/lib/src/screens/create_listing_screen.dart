import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key});

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _price = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _city = TextEditingController();
  final _deliveryFee = TextEditingController();

  String? _categoryId;
  String _condition = 'brand_new';
  String? _state;
  bool _negotiable = true;
  bool _delivery = false;
  bool _saving = false;

  List<Category> _categories = const [];
  Map<String, List<String>> _cities = const {};
  List<XFile> _photos = const [];

  static const _conditions = {
    'brand_new': 'Brand new',
    'foreign_used': 'Foreign used',
    'nigerian_used': 'Nigerian used',
    'refurbished': 'Refurbished',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOptions());
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _brand.dispose();
    _model.dispose();
    _price.dispose();
    _quantity.dispose();
    _city.dispose();
    _deliveryFee.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    final api = context.read<ApiClient>();
    try {
      final results = await Future.wait<dynamic>([
        api.get('/categories'),
        api.get('/locations'),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = asMapList(results[0]).map(Category.fromJson).toList();
        final locations = asMap(results[1]);
        final rawCities = asMap(locations['cities']);
        _cities = rawCities.map(
          (key, value) => MapEntry(
            key,
            (value is List ? value : const [])
                .map((e) => e.toString())
                .toList(),
          ),
        );
      });
    } catch (_) {
      // The form still works with free-text where options fail to load.
    }
  }

  Map<String, String> get _categoryOptions {
    final map = <String, String>{};
    for (final category in _categories) {
      map[category.id] = category.name;
      for (final child in category.children) {
        map[child.id] = '${category.name} › ${child.name}';
      }
    }
    return map;
  }

  List<String> get _stateCities =>
      _state == null ? const [] : (_cities[_state] ?? const []);

  Future<void> _pickPhotos() async {
    final picker = ImagePicker();
    final files = await picker.pickMultiImage(imageQuality: 82, maxWidth: 1800);
    if (files.isEmpty || !mounted) return;
    setState(() {
      _photos = [..._photos, ...files].take(8).toList();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) {
      showSnack(context, 'Choose a category', error: true);
      return;
    }
    if (_state == null) {
      showSnack(context, 'Choose your state', error: true);
      return;
    }
    setState(() => _saving = true);
    final api = context.read<ApiClient>();
    try {
      final deliveryOptions = <Map<String, dynamic>>[
        {
          'type': 'pickup',
          'label': 'Pickup from seller',
          'fee': '0',
          'eta_days': 0,
        },
        if (_delivery && (num.tryParse(_deliveryFee.text.trim()) ?? 0) >= 0)
          {
            'type': 'seller_delivery',
            'label': 'Seller delivery',
            'fee': _deliveryFee.text.trim().isEmpty
                ? '0'
                : _deliveryFee.text.trim(),
            'eta_days': 2,
          },
      ];

      final data = await api.post(
        '/seller/products',
        body: {
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          'category_id': _categoryId,
          'condition': _condition,
          'price': _price.text.trim(),
          'negotiable': _negotiable,
          'quantity': int.tryParse(_quantity.text.trim()) ?? 1,
          'state': _state,
          'city': _city.text.trim(),
          'delivery_options': deliveryOptions,
          'protected_checkout_enabled': true,
          if (_brand.text.trim().isNotEmpty) 'brand': _brand.text.trim(),
          if (_model.text.trim().isNotEmpty) 'model': _model.text.trim(),
        },
      );

      final productId = asMap(data)['id']?.toString();
      String? uploadWarning;
      if (productId != null && _photos.isNotEmpty) {
        try {
          await api.upload(
            '/seller/products/$productId/images',
            filePaths: _photos.map((f) => f.path).toList(),
            field: 'files',
          );
        } on ApiException catch (e) {
          uploadWarning =
              'Listing created, but photo upload failed: ${e.message}';
        }
      }
      if (!mounted) return;
      showSnack(context, uploadWarning ?? 'Listing published!');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          showSnack(
            context,
            e.fieldErrors.values.isNotEmpty
                ? e.fieldErrors.values.first
                : e.message,
            error: true,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.isSeller) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sell an item')),
        body: const EmptyView(
          title: 'Open your store first',
          subtitle: 'You need a seller store before you can publish listings.',
          icon: Icons.storefront_outlined,
        ),
      );
    }

    final categories = _categoryOptions;
    return Scaffold(
      appBar: AppBar(title: const Text('Sell an item')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _PhotoPicker(
                photos: _photos,
                onAdd: _pickPhotos,
                onRemove: (index) =>
                    setState(() => _photos = [..._photos]..removeAt(index)),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 140,
                decoration: const InputDecoration(
                  labelText: 'Listing title',
                  hintText: 'e.g. iPhone 14 Pro 256GB — clean',
                  counterText: '',
                ),
                validator: (v) => (v ?? '').trim().length < 5
                    ? 'Give your listing a clear title'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLines: 5,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Condition, features, what is included…',
                  alignLabelWithHint: true,
                  counterText: '',
                ),
                validator: (v) => (v ?? '').trim().length < 20
                    ? 'Add at least 20 characters'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: categories.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _categoryId = value),
                validator: (v) => v == null ? 'Choose a category' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _condition,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Condition',
                  prefixIcon: Icon(Icons.tune_rounded),
                ),
                items: _conditions.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _condition = value ?? 'brand_new'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Price (₦)',
                        prefixText: '₦ ',
                      ),
                      validator: (v) {
                        final value = num.tryParse((v ?? '').trim());
                        if (value == null || value <= 0) {
                          return 'Enter a valid price';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 100,
                    child: TextFormField(
                      controller: _quantity,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Qty'),
                      validator: (v) {
                        final value = int.tryParse((v ?? '').trim());
                        if (value == null || value < 1) return 'Qty';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                value: _negotiable,
                onChanged: (v) => setState(() => _negotiable = v),
                title: const Text('Allow offers'),
                subtitle: const Text('Buyers can negotiate the price with you'),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _brand,
                      decoration: const InputDecoration(
                        labelText: 'Brand (optional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _model,
                      decoration: const InputDecoration(
                        labelText: 'Model (optional)',
                      ),
                    ),
                  ),
                ],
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
                onChanged: (value) => setState(() {
                  _state = value;
                  _city.clear();
                }),
                validator: (v) => v == null ? 'Choose your state' : null,
              ),
              const SizedBox(height: 12),
              if (_stateCities.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _stateCities.contains(_city.text)
                      ? _city.text
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'City / area',
                    prefixIcon: Icon(Icons.location_city_outlined),
                  ),
                  items: _stateCities
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _city.text = value ?? ''),
                  validator: (v) =>
                      _city.text.trim().length < 2 ? 'Choose your city' : null,
                )
              else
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
              const SizedBox(height: 8),
              SwitchListTile(
                value: _delivery,
                onChanged: (v) => setState(() => _delivery = v),
                title: const Text('Offer seller delivery'),
                subtitle: const Text(
                  'You can deliver within the city for a fee',
                ),
                contentPadding: EdgeInsets.zero,
              ),
              if (_delivery)
                TextFormField(
                  controller: _deliveryFee,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Delivery fee (₦)',
                    prefixText: '₦ ',
                  ),
                  validator: (v) {
                    if (!_delivery) return null;
                    final value = num.tryParse((v ?? '').trim());
                    if (value == null || value < 0) {
                      return 'Enter the delivery fee';
                    }
                    return null;
                  },
                ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Brand.brand50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 18,
                      color: Brand.brand600,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Protected Checkout is enabled. Buyers pay into escrow and you are paid after delivery is confirmed.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Brand.brand700,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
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
                    : const Text('Publish listing'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  final List<XFile> photos;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ...List.generate(photos.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(photos[i].path),
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: InkWell(
                      onTap: () => onRemove(i),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (i == 0)
                    Positioned(
                      left: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Brand.accent500,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'COVER',
                          style: TextStyle(
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            color: Brand.brand800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
          if (photos.length < 8)
            InkWell(
              onTap: onAdd,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Brand.brand50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Brand.brand200),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_outlined, color: Brand.brand500),
                    SizedBox(height: 4),
                    Text(
                      'Add photos',
                      style: TextStyle(
                        fontSize: 10,
                        color: Brand.brand600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
