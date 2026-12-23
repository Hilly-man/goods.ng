import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../state/auth_controller.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'flex_common.dart';
import '../../state/features_controller.dart';
import '../../widgets/coming_soon.dart';

class FlexHubScreen extends StatefulWidget {
  const FlexHubScreen({super.key});

  @override
  State<FlexHubScreen> createState() => _FlexHubScreenState();
}

class _FlexHubScreenState extends State<FlexHubScreen> {
  Map<String, dynamic>? _status;
  List<Map<String, dynamic>> _applications = const [];
  bool _loading = true;
  String? _error;
  String? _devGuarantorLink;
  String? _devWorkLink;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (context.read<FeaturesController>().comingSoon('flex')) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<ApiClient>();
      final results = await Future.wait<dynamic>([
        api.getJson('/bnpl/profile'),
        api.get('/bnpl/applications'),
      ]);
      if (!mounted) return;
      setState(() {
        _status = asMap(results[0]);
        _applications = asMapList(results[1]);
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

  Future<Map<String, dynamic>?> _post(
    String path,
    Map<String, dynamic> body, {
    String? success,
  }) async {
    try {
      final data = asMap(
        await context.read<ApiClient>().post(path, body: body),
      );
      if (mounted && success != null) showSnack(context, success);
      _load();
      return data;
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return null;
    }
  }

  Future<void> _verifyPhone() async {
    final api = context.read<ApiClient>();
    try {
      final data = asMap(await api.post('/auth/otp/request', body: const {}));
      final dev = asString(data['dev_code']);
      if (!mounted) return;
      final controller = TextEditingController();
      final code = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Verify your phone'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dev != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Development code: $dev',
                    style: const TextStyle(fontSize: 12, color: Brand.muted),
                  ),
                ),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: '6-digit code',
                  counterText: '',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Verify'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (code == null || code.length != 6 || !mounted) return;
      await api.post('/auth/otp/verify', body: {'code': code});
      if (!mounted) return;
      await context.read<AuthController>().reloadMe();
      if (mounted) showSnack(context, 'Phone verified');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _verifyBvn() async {
    final controller = TextEditingController();
    final bvn = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify your BVN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              maxLength: 11,
              decoration: const InputDecoration(
                labelText: '11-digit BVN',
                counterText: '',
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Used only for identity and fraud checks; never shown to sellers.',
              style: TextStyle(fontSize: 11.5, color: Brand.muted, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (bvn == null || bvn.length != 11 || !mounted) return;
    await _post('/bnpl/profile/bvn', {'bvn': bvn}, success: 'BVN verified');
  }

  Future<void> _connectBank() async {
    try {
      final session = asMap(
        await context.read<ApiClient>().getJson(
          '/bnpl/profile/bank/link-session',
        ),
      );
      if (!mounted) return;
      if (asString(session['provider']) != 'mock') {
        showSnack(
          context,
          'Open the Goods.ng website to connect your bank securely.',
        );
        return;
      }
      final personas = asMap(session['mock_personas']);
      final banks =
          (session['mock_banks'] is List
                  ? session['mock_banks'] as List
                  : const [])
              .map((e) => e.toString())
              .toList();
      String persona = personas.keys.first;
      String bank = banks.first;
      final connect = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Connect bank statement'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Read-only access is used to calculate your limit and prevent fraud.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.muted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: persona,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Test customer profile',
                  ),
                  items: personas.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value.toString(), maxLines: 2),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setDialogState(() => persona = v ?? persona),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: bank,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bank'),
                  items: banks
                      .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => bank = v ?? bank),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Connect'),
              ),
            ],
          ),
        ),
      );
      if (connect == true && mounted) {
        await _post('/bnpl/profile/bank/connect', {
          'code': 'mock:$persona:$bank',
        }, success: 'Bank statement analysed');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _addGuarantor() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final relationship = TextEditingController();
    final bvn = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a guarantor'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    hintText: '0803 123 4567',
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: relationship,
                  decoration: const InputDecoration(labelText: 'Relationship'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: bvn,
                  keyboardType: TextInputType.number,
                  maxLength: 11,
                  decoration: const InputDecoration(
                    labelText: 'Guarantor BVN',
                    counterText: '',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      name.dispose();
      phone.dispose();
      relationship.dispose();
      bvn.dispose();
      return;
    }
    final data = await _post('/bnpl/profile/guarantor', {
      'full_name': name.text.trim(),
      'phone': phone.text.trim(),
      'relationship': relationship.text.trim(),
      'bvn': bvn.text.trim(),
    }, success: 'Guarantor request sent');
    if (data != null) _devGuarantorLink = asString(data['dev_link']);
    name.dispose();
    phone.dispose();
    relationship.dispose();
    bvn.dispose();
  }

  Future<void> _addEmployment() async {
    final employer = TextEditingController(
      text: asString(asMap(_status?['profile'])['employer_name']) ?? '',
    );
    final job = TextEditingController(
      text: asString(asMap(_status?['profile'])['job_title']) ?? '',
    );
    final email = TextEditingController(
      text: asString(asMap(_status?['profile'])['work_email']) ?? '',
    );
    final income = TextEditingController();
    String type =
        asString(asMap(_status?['profile'])['employment_type']) ?? 'employed';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Employment details (optional)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(
                    labelText: 'Employment type',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'employed',
                      child: Text('Employed'),
                    ),
                    DropdownMenuItem(
                      value: 'self_employed',
                      child: Text('Self employed'),
                    ),
                    DropdownMenuItem(
                      value: 'business_owner',
                      child: Text('Business owner'),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => type = v ?? type),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: employer,
                  decoration: const InputDecoration(
                    labelText: 'Employer / business name',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: job,
                  decoration: const InputDecoration(labelText: 'Job title'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: email,
                  decoration: const InputDecoration(labelText: 'Work email'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: income,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Monthly income (₦)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      final data = await _post('/bnpl/profile/employment', {
        'employment_type': type,
        if (employer.text.trim().isNotEmpty)
          'employer_name': employer.text.trim(),
        if (job.text.trim().isNotEmpty) 'job_title': job.text.trim(),
        if (email.text.trim().isNotEmpty) 'work_email': email.text.trim(),
        if (income.text.trim().isNotEmpty)
          'monthly_income_declared': income.text.trim(),
      }, success: 'Employment saved');
      if (data != null) _devWorkLink = asString(data['dev_link']);
    }
    employer.dispose();
    job.dispose();
    email.dispose();
    income.dispose();
  }

  Future<void> _simulateGuarantorConsent() async {
    final link = _devGuarantorLink;
    if (link == null) return;
    final token = link.split('/').where((s) => s.isNotEmpty).last;
    try {
      await context.read<ApiClient>().post(
        '/bnpl/guarantor/$token',
        body: {'agree': true},
      );
      if (mounted) {
        showSnack(context, 'Guarantor consent recorded (development)');
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _verifyWorkEmail() async {
    final link = _devWorkLink;
    if (link == null) return;
    final token = link.split('/').where((s) => s.isNotEmpty).last;
    try {
      await context.read<ApiClient>().post(
        '/bnpl/profile/employment/verify-email',
        body: {'token': token},
      );
      if (mounted) showSnack(context, 'Work email verified (development)');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _resendGuarantor() async {
    try {
      final data = asMap(
        await context.read<ApiClient>().post('/bnpl/profile/guarantor/resend'),
      );
      _devGuarantorLink = asString(data['dev_link']);
      if (mounted) showSnack(context, 'Guarantor request resent');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _cancelGuarantor() async {
    try {
      await context.read<ApiClient>().delete('/bnpl/profile/guarantor');
      _devGuarantorLink = null;
      if (mounted) showSnack(context, 'Guarantor request cancelled');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().comingSoon('flex')) {
      return const ComingSoonScreen(title: 'Goods Flex', feature: 'flex');
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Goods Flex')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading your Goods Flex…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final s = _status ?? const {};
    final steps = asMap(s['steps']);
    final profile = asMap(s['profile']);
    final assessment = asMap(s['assessment']);
    final guarantor = asMap(s['guarantor']);
    final running = asMap(s['running_plan']);
    final phoneOk = asBool(steps['phone']);
    final bvnOk = asBool(steps['bvn']);
    final bankOk = asBool(steps['bank']);
    final employmentOk = asBool(steps['employment']);
    final guarantorStatus = asString(steps['guarantor']);
    final tips = (s['tips'] is List ? s['tips'] as List : const [])
        .map((e) => e.toString())
        .toList();

    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Brand.brand800, Brand.brand700],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      color: Brand.accent400,
                      size: 20,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Available to spend',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  money(s['available_to_spend']),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  'Credit limit ${money(s['credit_limit'])}',
                  style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                ),
                if (running.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => openFlexApplication(
                      context,
                      asString(running['application_id']) ?? '',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.transparent,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                    icon: const Icon(Icons.receipt_long_outlined, size: 17),
                    label: const Text('View running plan'),
                  ),
                ],
              ],
            ),
          ),
          if (tips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Brand.brand50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tip in tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '•  ',
                            style: TextStyle(color: Brand.brand700),
                          ),
                          Expanded(
                            child: Text(
                              tip,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: Brand.brand800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Eligibility',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _SetupRow(
            icon: Icons.phone_android_outlined,
            title: 'Phone number',
            subtitle: phoneOk ? 'Verified' : 'Required to use Goods Flex',
            done: phoneOk,
            action: phoneOk ? null : _verifyPhone,
            actionLabel: 'Verify',
          ),
          _SetupRow(
            icon: Icons.badge_outlined,
            title: 'BVN',
            subtitle: bvnOk
                ? 'Verified ••••${asString(profile['bvn_last4']) ?? ''}'
                : 'Identity and fraud checks',
            done: bvnOk,
            action: bvnOk ? null : _verifyBvn,
            actionLabel: 'Verify',
          ),
          _SetupRow(
            icon: Icons.account_balance_outlined,
            title: 'Bank statement',
            subtitle: bankOk
                ? '${asString(asMap(assessment['bank'])['name']) ?? 'Connected'} · ••${asString(asMap(assessment['bank'])['account_last4']) ?? ''}'
                : 'Used to calculate your limit',
            done: bankOk,
            action: bankOk ? null : _connectBank,
            actionLabel: 'Connect',
          ),
          _SetupRow(
            icon: Icons.family_restroom_outlined,
            title: 'Guarantor',
            subtitle: guarantorStatus == 'consented'
                ? '${asString(guarantor['full_name']) ?? ''} · ${money(guarantor['amount_guaranteed'])}'
                : guarantorStatus == 'pending_consent'
                ? 'Waiting for your guarantor to consent'
                : 'Required for your first plan',
            done: guarantorStatus == 'consented',
            action: guarantorStatus == 'consented'
                ? null
                : (guarantorStatus == 'pending_consent'
                      ? _resendGuarantor
                      : _addGuarantor),
            actionLabel: guarantorStatus == 'pending_consent'
                ? 'Resend'
                : 'Add',
          ),
          if (guarantorStatus == 'pending_consent') ...[
            if (_devGuarantorLink != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton.icon(
                  onPressed: _simulateGuarantorConsent,
                  icon: const Icon(Icons.developer_mode_rounded, size: 17),
                  label: const Text('Simulate guarantor consent (dev)'),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _cancelGuarantor,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Brand.danger,
                    ),
                    child: const Text('Cancel guarantor'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      if (_devGuarantorLink != null) {
                        Clipboard.setData(
                          ClipboardData(text: _devGuarantorLink!),
                        );
                        showSnack(context, 'Guarantor link copied');
                      } else {
                        showSnack(
                          context,
                          'Tap Resend to generate a fresh link',
                        );
                      }
                    },
                    child: const Text('Copy link'),
                  ),
                ),
              ],
            ),
          ],
          _SetupRow(
            icon: Icons.work_outline_rounded,
            title: 'Employment (optional)',
            subtitle: employmentOk
                ? '${asString(profile['employer_name']) ?? ''} · verified'
                : 'Verifying your workplace can raise your limit',
            done: employmentOk,
            action: employmentOk ? null : _addEmployment,
            actionLabel: employmentOk ? null : 'Edit',
          ),
          if (asBool(profile['employment_pending']) && _devWorkLink != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton.icon(
                onPressed: _verifyWorkEmail,
                icon: const Icon(Icons.developer_mode_rounded, size: 17),
                label: const Text('Verify work email (dev)'),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Applications & plans',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              if (asBool(s['can_apply']))
                const Text(
                  'Ready to apply',
                  style: TextStyle(fontSize: 11, color: Brand.brand600),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_applications.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: webCard(),
              child: const Text(
                'No Goods Flex applications yet. Tap “Pay small-small” on an eligible listing to apply.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Brand.muted,
                  height: 1.45,
                ),
              ),
            )
          else
            for (final app in _applications)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: webCard(),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () =>
                      openFlexApplication(context, asString(app['id']) ?? ''),
                  title: Text(
                    '${money(app['purchase_amount'])} · ${asInt(app['tenor_months'])} months',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${flexStatusLabel(asString(app['status']) ?? '')} · ${timeAgo(asDate(app['created_at']))}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: Brand.muted,
                  ),
                ),
              ),
          const SizedBox(height: 14),
          const Text(
            'Goods Flex financing is provided by a licensed lending partner, subject to approval. '
            'The seller is paid only after you confirm delivery through Protected Checkout.',
            style: TextStyle(fontSize: 11, color: Brand.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.done,
    this.action,
    this.actionLabel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool done;
  final VoidCallback? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: webCard(),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: done ? Brand.brand50 : Brand.canvas,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(
              done ? Icons.check_rounded : icon,
              size: 19,
              color: done ? Brand.brand600 : Brand.brand700,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11.5, color: Brand.muted),
                ),
              ],
            ),
          ),
          if (action != null && actionLabel != null)
            OutlinedButton(
              onPressed: action,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(actionLabel!, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
