import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'account_data_screen.dart';

import '../config.dart';
import '../core/formatters.dart';
import '../navigation.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'auth/login_screen.dart';
import 'become_seller_screen.dart';
import 'edit_profile_screen.dart';
import 'favourites_screen.dart';
import 'flex/flex_hub_screen.dart';
import 'my_listings_screen.dart';
import 'notifications_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.notificationUnread = 0,
    this.savedCount = 0,
    this.embedded = false,
  });

  final int notificationUnread;
  final int savedCount;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.isLoggedIn) {
      return const LoginScreen(embedded: true);
    }

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
      children: [
        const Text(
          'My account',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        _AccountCard(auth: auth),
        const SizedBox(height: 12),
        _MenuCard(
          children: [
            _MenuRow(
              icon: Icons.receipt_long_outlined,
              label: 'My orders',
              onTap: () => openOrders(context),
            ),
            _MenuRow(
              icon: Icons.favorite_border_rounded,
              label: 'Saved items',
              badge: savedCount,
              badgeColor: Brand.brand700,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FavouritesScreen()),
              ),
            ),
            _MenuRow(
              icon: Icons.event_available_outlined,
              label: 'Goods Flex',
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const FlexHubScreen())),
            ),
            _MenuRow(
              icon: Icons.notifications_none_rounded,
              label: 'Notifications',
              badge: notificationUnread,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _MenuCard(
          children: [
            if (auth.isSeller)
              _MenuRow(
                icon: Icons.storefront_outlined,
                label: 'Seller dashboard',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const _MyListingsProxy()),
                ),
              )
            else
              _MenuRow(
                icon: Icons.storefront_outlined,
                label: 'Start selling',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BecomeSellerScreen()),
                ),
              ),
            if (auth.isSeller)
              _MenuRow(
                icon: Icons.inventory_2_outlined,
                label: 'My listings',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyListingsScreen()),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _MenuCard(
          children: [
            _MenuRow(
              icon: Icons.person_outline_rounded,
              label: 'Edit profile',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              ),
            ),
            _MenuRow(
              icon: Icons.shield_outlined,
              label: 'Security',
              onTap: () => _showSecurity(context),
            ),
            _MenuRow(
              icon: Icons.manage_accounts_outlined,
              label: 'Your data & account',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AccountDataScreen()),
              ),
            ),
            _MenuRow(
              icon: Icons.support_agent_rounded,
              label: 'Help & support',
              onTap: () =>
                  launchUrl(Uri.parse('mailto:${AppConfig.supportEmail}')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            if (!await showConfirm(
              context,
              title: 'Sign out?',
              confirmLabel: 'Sign out',
              destructive: true,
            )) {
              return;
            }
            await auth.logout();
            if (context.mounted) showSnack(context, 'Signed out');
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: Brand.danger,
            minimumSize: const Size.fromHeight(46),
          ),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text('Sign out'),
        ),
        const SizedBox(height: 18),
        const Text(
          'Goods.ng · v1.0.0',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Brand.muted),
        ),
      ],
    );

    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('My account')),
      body: body,
    );
  }

  void _showSecurity(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Security'),
        content: const Text(
          'Your session uses short-lived access tokens with rotating refresh tokens. '
          'To change your password, use “Forgot password” on the sign-in screen. '
          'Two-factor authentication is managed from the web app.',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _MyListingsProxy extends StatelessWidget {
  const _MyListingsProxy();

  @override
  Widget build(BuildContext context) => const MyListingsScreen();
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.auth});

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    final user = auth.user!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: webCard(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Brand.brand100,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: user.avatarUrl != null
                    ? Image.network(
                        AppConfig.media(user.avatarUrl),
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Text(
                          sellerInitials(user.fullName),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Brand.brand800,
                          ),
                        ),
                      )
                    : Text(
                        sellerInitials(user.fullName),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Brand.brand800,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Brand.muted),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (user.seller != null)
                          _Pill(
                            label: 'Seller',
                            icon: Icons.storefront_outlined,
                            bg: Brand.brand50,
                            fg: Brand.brand700,
                          ),
                        if (user.emailVerified)
                          const _Pill(
                            label: 'Email verified',
                            icon: Icons.mark_email_read_outlined,
                            bg: Brand.sky50,
                            fg: Brand.sky700,
                          ),
                        if (user.phoneVerified)
                          const _Pill(
                            label: 'Phone verified',
                            icon: Icons.phone_android_outlined,
                            bg: Brand.sky50,
                            fg: Brand.sky700,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                ),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: Brand.brand700,
                ),
                tooltip: 'Edit profile',
              ),
            ],
          ),
          if (user.seller != null) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => openSeller(context, user.seller!.slug),
              child: Row(
                children: [
                  const Icon(
                    Icons.storefront_outlined,
                    size: 18,
                    color: Brand.brand700,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      user.seller!.storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    verificationLabel(user.seller!.verificationLevel),
                    style: const TextStyle(fontSize: 11, color: Brand.muted),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Brand.muted,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
  });

  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: webCard(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 50),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.badgeColor = Brand.danger,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Brand.brand700),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (badge > 0)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Brand.muted,
            ),
          ],
        ),
      ),
    );
  }
}
