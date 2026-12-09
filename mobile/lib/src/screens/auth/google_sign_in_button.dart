import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/models.dart';
import '../../state/auth_controller.dart';
import '../../theme.dart';

/// iOS OAuth client ID from Google Cloud (Credentials → iOS). Passed at build time:
/// --dart-define=GOOGLE_IOS_CLIENT_ID=1234-abc.apps.googleusercontent.com
const String _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

/// "Continue with Google". Hidden when the server has Google sign-in switched off.
///
/// Signs in with Google's native sheet and sends the ID token to the API, which checks it and
/// signs the person in (creating the account if new). With no Google keys on a development server,
/// it shows a clearly-labelled TEST screen instead, like the website does.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({
    super.key,
    required this.onSignedIn,
    required this.onMfaRequired,
    required this.onError,
  });

  final VoidCallback onSignedIn;
  final Future<void> Function(String ticket) onMfaRequired;
  final void Function(String message) onError;

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  Map<String, dynamic>? _config;
  bool _busy = false;
  static bool _initialised = false;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final cfg = await context.read<ApiClient>().getJson(
        '/auth/google/config',
      );
      if (mounted) setState(() => _config = cfg);
    } on ApiException {
      // Leave the button hidden if the server can't say.
    }
  }

  Future<String?> _realGoogleToken() async {
    final signIn = GoogleSignIn.instance;
    if (!_initialised) {
      await signIn.initialize(
        clientId:
            defaultTargetPlatform == TargetPlatform.iOS &&
                _iosClientId.isNotEmpty
            ? _iosClientId
            : null,
        serverClientId: asString(_config?['server_client_id']),
      );
      _initialised = true;
    }
    try {
      final account = await signIn.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// Development only: the server has no Google keys and accepts a labelled mock token.
  Future<String?> _mockToken() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _MockGoogleDialog(),
    );
    if (result == null || result.$1.isEmpty) return null;
    final claims = {
      'sub': 'mock-${result.$1}',
      'email': result.$1,
      'email_verified': true,
      'name': result.$2,
    };
    return 'mock.${base64Url.encode(utf8.encode(jsonEncode(claims))).replaceAll('=', '')}';
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      final token = _config?['mock'] == true
          ? await _mockToken()
          : await _realGoogleToken();
      if (token == null || !mounted) return;
      await context.read<AuthController>().loginWithGoogle(token);
      if (mounted) widget.onSignedIn();
    } on MfaRequiredException catch (e) {
      if (mounted) await widget.onMfaRequired(e.ticket);
    } on ApiException catch (e) {
      widget.onError(e.message);
    } on GoogleSignInException catch (e) {
      widget.onError(
        e.code == GoogleSignInExceptionCode.clientConfigurationError ||
                e.code == GoogleSignInExceptionCode.providerConfigurationError
            ? 'Google sign-in isn\'t set up in this build yet.'
            : 'Google sign-in failed. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_config?['enabled'] != true) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        const Row(
          children: [
            Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'or',
                style: TextStyle(fontSize: 13, color: Brand.muted),
              ),
            ),
            Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: _busy ? null : _signIn,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            backgroundColor: Colors.white,
            foregroundColor: Brand.ink,
            side: const BorderSide(color: Brand.line),
          ),
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _GoogleG(),
                    SizedBox(width: 10),
                    Text(
                      'Continue with Google',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// The labelled TEST stand-in for Google's sheet. Owns its text fields so they live as long as the dialog
/// (including its closing animation).
class _MockGoogleDialog extends StatefulWidget {
  const _MockGoogleDialog();

  @override
  State<_MockGoogleDialog> createState() => _MockGoogleDialogState();
}

class _MockGoogleDialogState extends State<_MockGoogleDialog> {
  final _email = TextEditingController(text: 'ada.google@example.com');
  final _name = TextEditingController(text: 'Ada Okafor');

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Sign in with Google'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Brand.amber50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'TEST ONLY — development server. Nothing is sent to Google.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Brand.amber800,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Google account email',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            _email.text.trim().toLowerCase(),
            _name.text.trim(),
          )),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

/// Google "G" mark drawn as text in Google's colours (no image asset needed).
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: ShaderMask(
        shaderCallback: (r) => const SweepGradient(
          colors: [
            Color(0xFFEA4335),
            Color(0xFFFBBC05),
            Color(0xFF34A853),
            Color(0xFF4285F4),
            Color(0xFFEA4335),
          ],
        ).createShader(r),
        child: const Text(
          'G',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1,
          ),
        ),
      ),
    );
  }
}
