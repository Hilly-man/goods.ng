import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;

/// Central configuration for the Goods.ng mobile client.
///
/// Override the backend at build time:
///   flutter run --dart-define=API_BASE_URL=https://api.goods.ng/api/v1
class AppConfig {
  AppConfig._();

  static const String _envBase = String.fromEnvironment('API_BASE_URL');

  /// Live servers. Release builds (App Store / Play Store) use these unless overridden with --dart-define,
  /// so a store build can never ship pointing at a developer's computer.
  static const String productionApi = 'https://api.goods.ng/api/v1';
  static const String productionWeb = 'https://goods.ng';

  static String get apiBaseUrl {
    if (_envBase.isNotEmpty) return _envBase;
    if (kReleaseMode) return productionApi;
    // Android emulators reach the host machine through 10.0.2.2.
    if (Platform.isAndroid) return 'http://10.0.2.2:8000/api/v1';
    return 'http://127.0.0.1:8000/api/v1';
  }

  /// Server origin, used to resolve relative media paths such as `/media/...`.
  static String get origin {
    final base = apiBaseUrl;
    final idx = base.indexOf('/api/');
    return idx == -1 ? base : base.substring(0, idx);
  }

  static String media(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$origin${path.startsWith('/') ? '' : '/'}$path';
  }

  static const String _envWeb = String.fromEnvironment('WEB_BASE_URL');

  /// Browser origin used for the mock checkout page and web-only fallbacks.
  static String get webBaseUrl {
    if (_envWeb.isNotEmpty) return _envWeb;
    if (kReleaseMode) return productionWeb;
    if (Platform.isAndroid) return 'http://10.0.2.2:3000';
    return 'http://127.0.0.1:3000';
  }

  static String webUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$webBaseUrl${path.startsWith('/') ? '' : '/'}$path';
  }

  static const String appName = 'Goods.ng';
  static const String tagline = 'Buy. Sell. Trade with Confidence.';
  static const String supportEmail = 'support@goods.ng';
}

const List<String> kNigerianStates = [
  'Abia',
  'Abuja',
  'Adamawa',
  'Akwa Ibom',
  'Anambra',
  'Bauchi',
  'Bayelsa',
  'Benue',
  'Borno',
  'Cross River',
  'Delta',
  'Ebonyi',
  'Edo',
  'Ekiti',
  'Enugu',
  'Gombe',
  'Imo',
  'Jigawa',
  'Kaduna',
  'Kano',
  'Katsina',
  'Kebbi',
  'Kogi',
  'Kwara',
  'Lagos',
  'Nasarawa',
  'Niger',
  'Ogun',
  'Ondo',
  'Osun',
  'Oyo',
  'Plateau',
  'Rivers',
  'Sokoto',
  'Taraba',
  'Yobe',
  'Zamfara',
];
