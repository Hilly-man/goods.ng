import 'package:flutter/foundation.dart';

import '../core/api_client.dart';

/// Features the API has switched off for now and shows as "Coming soon" (COMING_SOON on the backend):
/// checkout, flex, payouts, premium, promotions.
class FeaturesController extends ChangeNotifier {
  FeaturesController(ApiClient api) : _fetch = (() => api.getJson('/features'));

  @visibleForTesting
  FeaturesController.withFetch(this._fetch);

  final Future<Map<String, dynamic>> Function() _fetch;
  Set<String> _comingSoon = const {};
  bool _loaded = false;

  bool get loaded => _loaded;

  bool comingSoon(String feature) => _comingSoon.contains(feature);

  bool isLive(String feature) => _loaded && !_comingSoon.contains(feature);

  Future<void> load() async {
    try {
      final data = await _fetch();
      final off = data['coming_soon'];
      _comingSoon = off is List ? off.whereType<String>().toSet() : const {};
    } catch (_) {
      // An older API without /features has everything live. Keep the last known state otherwise.
      if (!_loaded) _comingSoon = const {};
    }
    _loaded = true;
    notifyListeners();
  }
}
