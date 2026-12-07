import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'src/app.dart';
import 'src/core/api_client.dart';
import 'src/state/auth_controller.dart';
import 'src/widgets/product_cards.dart';

Future<void> main() async {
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

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<ListingViewController>(
          create: (_) => ListingViewController(),
        ),
      ],
      child: const GoodsApp(),
    ),
  );
}
