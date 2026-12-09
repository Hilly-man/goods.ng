import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// "Your data & account": download a copy of your data and delete your account.
///
/// Deleting the account in the app is required by the App Store and Google Play; the server refuses
/// while an order, a Goods Flex plan or a seller-wallet balance is still open, and says why.
class AccountDataScreen extends StatefulWidget {
  const AccountDataScreen({super.key});

  @override
  State<AccountDataScreen> createState() => _AccountDataScreenState();
}

class _AccountDataScreenState extends State<AccountDataScreen> {
  bool _checking = false;

  Future<void> _download() async {
    // The website's account page builds the JSON download; the user signs in there if needed.
    final ok = await launchUrl(
      Uri.parse(AppConfig.webUrl('/account#your-data')),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      showSnack(context, 'Could not open the browser', error: true);
    }
  }

  Future<void> _startDelete() async {
    setState(() => _checking = true);
    List<Map<String, dynamic>> blockers = const [];
    try {
      final check = await context.read<ApiClient>().getJson(
        '/users/me/deletion-check',
      );
      blockers = asMapList(check['blockers']);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
    if (!mounted) return;
    if (blockers.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Finish these first'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final b in blockers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('• ${asString(b['message']) ?? ''}'),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeleteDialog(),
    );
    if (deleted == true && mounted) {
      await context.read<AuthController>().logout();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      showSnack(context, 'Your account has been deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final seller = context.watch<AuthController>().isSeller;
    return Scaffold(
      appBar: AppBar(title: const Text('Your data & account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: webCard(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Download your data',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Get a copy of everything Goods.ng holds about you — account, orders, messages, listings and more. '
                    'It opens your account page on the Goods.ng website.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Brand.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _download,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Download my data'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: webCard(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Delete account',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Permanently delete your account${seller ? ', your store and all your listings' : ''}. '
                    'We keep records the law requires — orders, payments and payouts — and seller ID and fraud '
                    'records, as explained in our Privacy Policy. This can\'t be undone.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Brand.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _checking ? null : _startDelete,
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.danger,
                    ),
                    icon: _checking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete my account'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<ApiClient>().post(
        '/users/me/delete',
        body: {
          'confirm': _confirm.text.trim(),
          'password': _password.text.isEmpty ? null : _password.text,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _confirm.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'We\'ll remove your name, contact details and photo and sign you out everywhere. '
              'You won\'t be able to sign in again.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Your password',
                helperText: 'Leave blank if you only sign in with Google',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _confirm,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: Brand.danger, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy || !ready ? null : _delete,
          style: FilledButton.styleFrom(backgroundColor: Brand.danger),
          child: Text(_busy ? 'Deleting…' : 'Delete permanently'),
        ),
      ],
    );
  }
}
