import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'models/models.dart';
import 'screens/auth/login_screen.dart';
import 'screens/favourites_screen.dart';
import 'screens/home_screen.dart';
import 'screens/messages_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/sell_screen.dart';
import 'state/auth_controller.dart';
import 'theme.dart';
import 'widgets/brand_mark.dart';
import 'widgets/mobile_nav.dart';
import 'widgets/web_header.dart';

class GoodsApp extends StatelessWidget {
  const GoodsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Goods.ng',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const RootGate(),
    );
  }
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (auth.status == AuthStatus.unknown) {
      return const SplashScreen();
    }
    return const MainShell();
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Brand.brand800,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandMark(size: 72, light: true),
            SizedBox(height: 18),
            BrandWordmark(onDark: true, size: 24, showMark: false),
            SizedBox(height: 8),
            Text(
              'Buy. Sell. Trade with Confidence.',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            SizedBox(height: 28),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: Brand.accent500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _messagesUnread = 0;
  int _notificationsUnread = 0;
  int _savedCount = 0;
  String? _userId;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshCounts());
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshCounts(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshCounts() async {
    final auth = context.read<AuthController>();
    if (!auth.isLoggedIn) {
      if (mounted) {
        setState(() {
          _messagesUnread = 0;
          _notificationsUnread = 0;
          _savedCount = 0;
        });
      }
      return;
    }
    try {
      final api = context.read<ApiClient>();
      final results = await Future.wait<dynamic>([
        api.get('/conversations/unread-count'),
        api.get('/notifications/unread-count'),
        api.get('/users/me/favourites', query: {'page_size': 1}),
      ]);
      if (mounted) {
        setState(() {
          _messagesUnread = (asInt(asMap(results[0])['unread']));
          _notificationsUnread = (asInt(asMap(results[1])['unread']));
          _savedCount = asInt(asMap(results[2])['total']);
        });
      }
    } catch (_) {
      // Badges are non-critical.
    }
  }

  void _onSelect(int index) {
    setState(() => _index = index);
    _refreshCounts();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (_userId != auth.user?.id) {
      _userId = auth.user?.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _refreshCounts());
    }

    final needsAuth = !auth.isLoggedIn;

    return Scaffold(
      body: Column(
        children: [
          WebHeader(notificationUnread: _notificationsUnread),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: [
                const HomeScreen(),
                needsAuth
                    ? const LoginScreen(embedded: true)
                    : const FavouritesScreen(embedded: true),
                const SellScreen(),
                needsAuth
                    ? const LoginScreen(embedded: true)
                    : MessagesScreen(
                        embedded: true,
                        onUnreadChanged: (n) {
                          if (mounted) setState(() => _messagesUnread = n);
                        },
                      ),
                ProfileScreen(
                  embedded: true,
                  notificationUnread: _notificationsUnread,
                  savedCount: _savedCount,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: MobileNav(
        index: _index,
        onSelect: _onSelect,
        onSell: () => _onSelect(2),
        messagesUnread: _messagesUnread,
        savedCount: _savedCount,
        loggedIn: auth.isLoggedIn,
      ),
    );
  }
}
