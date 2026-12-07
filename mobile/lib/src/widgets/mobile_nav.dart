import 'package:flutter/material.dart';

import '../theme.dart';
import 'message_circle_icon.dart';

/// Bottom navigation matching the web's MobileNav: Home, Saved, center Sell, Messages, Account.
class MobileNav extends StatelessWidget {
  const MobileNav({
    super.key,
    required this.index,
    required this.onSelect,
    required this.onSell,
    this.messagesUnread = 0,
    this.savedCount = 0,
    this.loggedIn = false,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onSell;
  final int messagesUnread;
  final int savedCount;
  final bool loggedIn;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64 + MediaQuery.paddingOf(context).bottom,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Brand.line)),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
            child: Row(
              children: [
                _NavItem(
                  label: 'Home',
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  active: index == 0,
                  onTap: () => onSelect(0),
                ),
                _NavItem(
                  label: 'Saved',
                  icon: Icons.favorite_border_rounded,
                  activeIcon: Icons.favorite_rounded,
                  active: index == 1,
                  badge: savedCount,
                  badgeColor: Brand.brand700,
                  onTap: () => onSelect(1),
                ),
                const Expanded(child: SizedBox()),
                _NavItem(
                  label: 'Messages',
                  active: index == 3,
                  badge: messagesUnread,
                  badgeColor: Brand.danger,
                  customIcon: const MessageCircleIcon(color: Brand.muted),
                  customActiveIcon: const MessageCircleIcon(
                    color: Brand.brand700,
                  ),
                  onTap: () => onSelect(3),
                ),
                _NavItem(
                  label: loggedIn ? 'Account' : 'Sign in',
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  active: index == 4,
                  onTap: () => onSelect(4),
                ),
              ],
            ),
          ),
          Positioned(
            top: -18,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: onSell,
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Brand.accent500,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x24000000),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.add_rounded,
                        size: 26,
                        color: Brand.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Sell',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Brand.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.activeIcon,
    this.customIcon,
    this.customActiveIcon,
    this.badge = 0,
    this.badgeColor = Brand.danger,
  });

  final String label;
  final IconData? icon;
  final IconData? activeIcon;
  final Widget? customIcon;
  final Widget? customActiveIcon;
  final bool active;
  final VoidCallback onTap;
  final int badge;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                active
                    ? (customActiveIcon ??
                          Icon(activeIcon, size: 22, color: Brand.brand700))
                    : (customIcon ?? Icon(icon, size: 22, color: Brand.muted)),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? Brand.brand700 : Brand.muted,
                  ),
                ),
              ],
            ),
            if (badge > 0)
              Positioned(
                right: 18,
                top: 8,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  height: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
