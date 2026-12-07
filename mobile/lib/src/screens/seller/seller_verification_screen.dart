import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'seller_common.dart';

class SellerVerificationScreen extends StatefulWidget {
  const SellerVerificationScreen({super.key});

  @override
  State<SellerVerificationScreen> createState() =>
      _SellerVerificationScreenState();
}

class _SellerVerificationScreenState extends State<SellerVerificationScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  XFile? _file;
  String _level = 'identity_verified';
  String _documentType = 'nin';
  final _number = TextEditingController();
  final _businessName = TextEditingController();

  static const _documents = {
    'nin': 'NIN slip',
    'bvn': 'BVN',
    'drivers_licence': "Driver's licence",
    'intl_passport': 'International passport',
    'voters_card': "Voter's card",
    'cac': 'CAC registration',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _number.dispose();
    _businessName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson(
        '/sellers/me/verification',
      );
      if (mounted) {
        setState(() {
          _data = data;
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

  Future<void> _pick() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (file != null && mounted) setState(() => _file = file);
  }

  Future<void> _submit() async {
    if (_number.text.trim().length < 5) {
      showSnack(context, 'Enter a valid document number', error: true);
      return;
    }
    if (_file == null) {
      showSnack(context, 'Attach a photo of the document', error: true);
      return;
    }
    if (_level == 'business_verified' && _documentType != 'cac') {
      showSnack(
        context,
        'Business verification requires a CAC document',
        error: true,
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await context.read<ApiClient>().uploadForm(
        '/sellers/me/verification',
        fields: {
          'level': _level,
          'document_type': _documentType,
          'document_number': _number.text.trim(),
          if (_businessName.text.trim().isNotEmpty &&
              _level == 'business_verified')
            'business_name': _businessName.text.trim(),
        },
        filePath: _file!.path,
        fileField: 'file',
      );
      if (!mounted) return;
      showSnack(context, 'Verification submitted. Our team will review it.');
      _file = null;
      _number.clear();
      _businessName.clear();
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verification')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading verification…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final d = _data ?? const {};
    final level = asString(d['current_level']) ?? 'unverified';
    final requests = asMapList(d['requests']);
    final pending = requests.any((r) => asString(r['status']) == 'pending');

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: webCard(),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Brand.sky50,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 24,
                  color: Brand.sky700,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Current verification',
                      style: TextStyle(fontSize: 12, color: Brand.muted),
                    ),
                    Text(
                      verificationLabel(level),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: isVerified(level) ? 'Verified' : 'Not verified',
                tone: isVerified(level) ? 'good' : 'warn',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (requests.isNotEmpty)
          SellerSection(
            title: 'Requests',
            child: Column(
              children: [
                for (final request in requests)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                verificationLabel(
                                  asString(request['level_requested']),
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${(asString(request['document_type']) ?? '').replaceAll('_', ' ')} · '
                                '${dateLabel(asDate(request['created_at']))}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Brand.muted,
                                ),
                              ),
                              if ((asString(request['review_note']) ?? '')
                                  .isNotEmpty)
                                Text(
                                  asString(request['review_note'])!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Brand.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: (asString(request['status']) ?? 'pending')
                              .replaceAll('_', ' '),
                          tone: verificationTone(asString(request['status'])),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        SellerSection(
          title: 'Submit documents',
          child: pending
              ? const Text(
                  'You already have a verification request under review. We will notify you once it is decided.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Brand.muted,
                    height: 1.4,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Verify your identity to unlock more trust and selling features. Business verification requires a CAC document. '
                      'Your phone number must be verified first.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'identity_verified',
                          label: Text('Identity'),
                        ),
                        ButtonSegment(
                          value: 'business_verified',
                          label: Text('Business'),
                        ),
                      ],
                      selected: {_level},
                      onSelectionChanged: (value) => setState(() {
                        _level = value.first;
                        if (_level == 'business_verified') {
                          _documentType = 'cac';
                        }
                      }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _documentType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Document type',
                      ),
                      items: _documents.entries
                          .where(
                            (e) =>
                                _level != 'business_verified' || e.key == 'cac',
                          )
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _documentType = v ?? _documentType),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _number,
                      decoration: const InputDecoration(
                        labelText: 'Document number',
                      ),
                    ),
                    if (_level == 'business_verified') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _businessName,
                        decoration: const InputDecoration(
                          labelText: 'Registered business name',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pick,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Brand.brand50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Brand.brand200),
                        ),
                        child: Row(
                          children: [
                            _file == null
                                ? const Icon(
                                    Icons.upload_file_outlined,
                                    color: Brand.brand700,
                                  )
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.file(
                                      File(_file!.path),
                                      width: 42,
                                      height: 42,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _file?.name ??
                                    'Attach a clear photo of the document',
                                style: const TextStyle(fontSize: 12.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              _file == null ? 'Choose' : 'Change',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Brand.brand700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Submit for review'),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
