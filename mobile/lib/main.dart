import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'src/app.dart';
import 'src/core/api_client.dart';
import 'src/state/auth_controller.dart';
import 'src/state/features_controller.dart';
import 'src/widgets/product_cards.dart';

/// Crash reporting is off unless the build passes --dart-define=SENTRY_DSN=...
const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');

Future<void> main() async {
  if (_sentryDsn.isEmpty) return _start();
  await SentryFlutter.init((o) {
    o.dsn = _sentryDsn;
    o.environment = kReleaseMode ? 'production' : 'development';
    // Nothing personal: no default PII, screenshots or view hierarchies (they could show ID documents).
    o.sendDefaultPii = false;
    o.attachScreenshot = false;
    o.attachViewHierarchy = false;
    o.tracesSampleRate = 0;
  }, appRunner: _start);
}

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );

  final api = await ApiClient.create();
  final auth = AuthController(api);
  unawaited(auth.restore());
  final features = FeaturesController(api);
  unawaited(features.load());

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<FeaturesController>.value(value: features),
        ChangeNotifierProvider<ListingViewController>(
          create: (_) => ListingViewController(),
        ),
      ],
      child: const GoodsApp(),
    ),
  );
}
