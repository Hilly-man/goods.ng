import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthController extends ChangeNotifier {
  AuthController(this.api);

  final ApiClient api;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  bool _busy = false;

  AuthStatus get status => _status;
  User? get user => _user;
  bool get busy => _busy;
  bool get isLoggedIn => _status == AuthStatus.authenticated && _user != null;
  bool get isSeller => _user?.isSeller ?? false;

  Future<void> restore() async {
    if (!api.hasToken) {
      final refreshed = await api.refreshSession();
      if (!refreshed) {
        _status = AuthStatus.unauthenticated;
        notifyListeners();
        return;
      }
    }
    try {
      final data = await api.getJson('/auth/me');
      _user = User.fromJson(data);
      _status = AuthStatus.authenticated;
    } on ApiException {
      final refreshed = await api.refreshSession();
      if (refreshed) {
        try {
          final data = await api.getJson('/auth/me');
          _user = User.fromJson(data);
          _status = AuthStatus.authenticated;
        } on ApiException {
          _status = AuthStatus.unauthenticated;
        }
      } else {
        _status = AuthStatus.unauthenticated;
      }
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    _setBusy(true);
    try {
      String? captchaToken;
      try {
        final captcha = await api.getJson('/auth/captcha');
        if (captcha['required'] == true) {
          final provider = captcha['provider']?.toString();
          if (provider == 'mock') {
            // The development backend accepts this clearly-labelled mock token.
            captchaToken = 'mock-ok';
          } else {
            throw ApiException(
              'Please complete the security check to sign in.',
              code: 'captcha_required',
            );
          }
        }
      } on ApiException catch (e) {
        if (e.code == 'captcha_required') rethrow;
        // If the status check fails, let the login request surface the real error.
      }

      final data = await api.post(
        '/auth/login',
        body: {
          'email': email.trim().toLowerCase(),
          'password': password,
          'captcha_token': ?captchaToken,
        },
      );
      final map = asMap(data);
      if (map['mfa_required'] == true) {
        throw MfaRequiredException((map['mfa_ticket'] ?? '').toString());
      }
      await _applySession(map);
    } finally {
      _setBusy(false);
    }
  }

  /// Sign in (or sign up) with the ID token from Google's sign-in sheet.
  Future<void> loginWithGoogle(String idToken) async {
    _setBusy(true);
    try {
      final data = await api.post(
        '/auth/google/mobile',
        body: {'id_token': idToken},
      );
      final map = asMap(data);
      if (map['mfa_required'] == true) {
        throw MfaRequiredException((map['mfa_ticket'] ?? '').toString());
      }
      await _applySession(map);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> verifyMfa(String ticket, String code) async {
    _setBusy(true);
    try {
      final data = await api.post(
        '/auth/mfa/verify',
        body: {'mfa_ticket': ticket, 'code': code.trim()},
      );
      await _applySession(asMap(data));
    } finally {
      _setBusy(false);
    }
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    _setBusy(true);
    try {
      final data = await api.post(
        '/auth/register',
        body: {
          'full_name': fullName.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        },
      );
      await _applySession(asMap(data));
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _applySession(Map<String, dynamic> map) async {
    final token = map['access_token'];
    if (token is! String || token.isEmpty) {
      throw ApiException('Sign in failed. Please try again.');
    }
    await api.useAccessToken(token);
    _user = User.fromJson(asMap(map['user']));
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  Future<void> logout() async {
    await api.logout();
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> reloadMe() async {
    final data = await api.getJson('/auth/me');
    _user = User.fromJson(data);
    notifyListeners();
  }

  Future<void> becomeSeller({
    required String storeName,
    required String state,
    required String city,
    String? description,
    String? address,
    String? businessPhone,
    String sellerType = 'individual',
  }) async {
    await api.post(
      '/sellers',
      body: {
        'store_name': storeName.trim(),
        'seller_type': sellerType,
        'state': state,
        'city': city.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (address != null && address.trim().isNotEmpty)
          'address': address.trim(),
        if (businessPhone != null && businessPhone.trim().isNotEmpty)
          'business_phone': businessPhone.trim(),
      },
    );
    await reloadMe();
  }

  Future<void> updateProfile({
    String? fullName,
    String? state,
    String? city,
    String? bio,
  }) async {
    final body = <String, dynamic>{};
    if (fullName != null) body['full_name'] = fullName.trim();
    if (state != null) body['state'] = state;
    if (city != null) body['city'] = city.trim();
    if (bio != null) body['bio'] = bio.trim();
    if (body.isEmpty) return;
    await api.patch('/users/me', body: body);
    await reloadMe();
  }

  Future<void> uploadAvatar(String filePath) async {
    await api.upload('/users/me/avatar', filePaths: [filePath], field: 'file');
    await reloadMe();
  }

  void _setBusy(bool value) {
    _busy = value;
    notifyListeners();
  }
}
