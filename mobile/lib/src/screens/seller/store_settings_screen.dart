import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../state/auth_controller.dart';
import '../../theme.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import 'seller_common.dart';

class StoreSettingsScreen extends StatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _hours = TextEditingController();
  final _website = TextEditingController();
  String? _state;
  bool _whatsappEnabled = false;
  bool _phoneEnabled = false;
  bool _saving = false;
  bool _uploading = false;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _seller = const {};
  Map<String, List<String>> _cities = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _city.dispose();
    _address.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    _hours.dispose();
    _website.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<ApiClient>();
      final results = await Future.wait<dynamic>([
        api.getJson('/sellers/me'),
        api.get('/locations'),
      ]);
      final seller = asMap(results[0]);
      if (!mounted) return;
      setState(() {
        _seller = seller;
        _name.text = asString(seller['store_name']) ?? '';
        _description.text = asString(seller['description']) ?? '';
        _state = asString(seller['state']);
        _city.text = asString(seller['city']) ?? '';
        _address.text = asString(seller['address']) ?? '';
        _phone.text = asString(seller['business_phone']) ?? '';
        _whatsapp.text = asString(seller['whatsapp_number']) ?? '';
        _hours.text = asString(seller['business_hours']) ?? '';
        _website.text = asString(seller['website']) ?? '';
        _whatsappEnabled = asBool(seller['whatsapp_enabled']);
        _phoneEnabled = asBool(seller['phone_enabled']);
        final rawCities = asMap(asMap(results[1])['cities']);
        _cities = rawCities.map(
          (key, value) => MapEntry(
            key,
            (value is List ? value : const [])
                .map((e) => e.toString())
                .toList(),
          ),
        );
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Enter your store name', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'store_name': _name.text.trim(),
        if (_description.text.trim().isNotEmpty)
          'description': _description.text.trim(),
        if (_state != null) 'state': _state,
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
        if (_address.text.trim().isNotEmpty) 'address': _address.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'business_phone': _phone.text.trim(),
        if (_whatsapp.text.trim().isNotEmpty)
          'whatsapp_number': _whatsapp.text.trim(),
        if (_hours.text.trim().isNotEmpty) 'business_hours': _hours.text.trim(),
        if (_website.text.trim().isNotEmpty) 'website': _website.text.trim(),
        'whatsapp_enabled': _whatsappEnabled,
        'phone_enabled': _phoneEnabled,
      };
      final data = await context.read<ApiClient>().patch(
        '/sellers/me',
        body: body,
      );
      if (!mounted) return;
      setState(() => _seller = asMap(data));
      await context.read<AuthController>().reloadMe();
      if (mounted) showSnack(context, 'Store updated');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _upload(String kind) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final data = await context.read<ApiClient>().uploadForm(
        kind == 'logo' ? '/sellers/me/logo' : '/sellers/me/banner',
        fields: const {},
        filePath: file.path,
        fileField: 'file',
      );
      if (!mounted) return;
      setState(() => _seller = asMap(data));
      await context.read<AuthController>().reloadMe();
      if (mounted) {
        showSnack(context, kind == 'logo' ? 'Logo updated' : 'Banner updated');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Store settings')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading store…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final logo = asString(_seller['logo_url']);
    final banner = asString(_seller['banner_url']);
    final premium = asBool(_seller['is_premium']);
    final cityOptions = _cities[_state] ?? const [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: webCard(),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Brand.brand100,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: logo == null || logo.isEmpty
                        ? const Icon(
                            Icons.storefront_outlined,
                            color: Brand.brand700,
                          )
                        : AppImage(url: logo),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          asString(_seller['store_name']) ?? '',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          verificationLabel(
                            asString(_seller['verification_level']),
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Brand.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _uploading ? null : () => _upload('logo'),
                    child: Text(_uploading ? '…' : 'Logo'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      banner == null || banner.isEmpty
                          ? (premium
                                ? 'No storefront banner yet.'
                                : 'Storefront banners are a Premium feature.')
                          : 'Storefront banner is live.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Brand.muted,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _uploading || !premium
                        ? null
                        : () => _upload('banner'),
                    child: const Text('Banner'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SellerSection(
          title: 'Store details',
          child: Column(
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Store name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _description,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'About your store',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _state,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'State'),
                items: kNigerianStates
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() {
                  _state = v;
                  _city.clear();
                }),
              ),
              const SizedBox(height: 10),
              if (cityOptions.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: cityOptions.contains(_city.text)
                      ? _city.text
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'City / area'),
                  items: cityOptions
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _city.text = v ?? ''),
                )
              else
                TextField(
                  controller: _city,
                  decoration: const InputDecoration(labelText: 'City / area'),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _address,
                decoration: const InputDecoration(labelText: 'Store address'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Business phone'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _whatsapp,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'WhatsApp number'),
              ),
            ],
          ),
        ),
        SellerSection(
          title: 'Storefront options',
          child: Column(
            children: [
              SwitchListTile(
                value: _whatsappEnabled,
                onChanged: (v) => setState(() => _whatsappEnabled = v),
                contentPadding: EdgeInsets.zero,
                title: const Text('Show WhatsApp button'),
                subtitle: const Text('Premium feature'),
              ),
              SwitchListTile(
                value: _phoneEnabled,
                onChanged: (v) => setState(() => _phoneEnabled = v),
                contentPadding: EdgeInsets.zero,
                title: const Text('Show phone button'),
                subtitle: const Text('Premium feature'),
              ),
              TextField(
                controller: _hours,
                decoration: const InputDecoration(labelText: 'Business hours'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _website,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Website (https://…)',
                ),
              ),
            ],
          ),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save store settings'),
        ),
      ],
    );
  }
}
