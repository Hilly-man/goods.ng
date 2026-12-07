import 'package:flutter/material.dart';

import '../../theme.dart';
import '../../widgets/common.dart';

class SellerSection extends StatelessWidget {
  const SellerSection({
    super.key,
    required this.title,
    this.trailing,
    required this.child,
  });

  final String title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: webCard(),
            child: child,
          ),
        ],
      ),
    );
  }
}

class SellerStatTile extends StatelessWidget {
  const SellerStatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.hint,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData? icon;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: webCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Brand.muted,
                      ),
                    ),
                  ),
                  if (icon != null) Icon(icon, size: 16, color: Brand.brand500),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: const TextStyle(fontSize: 10.5, color: Brand.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class SellerActionTile extends StatelessWidget {
  const SellerActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.accent = false,
    this.trailingText,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool accent;
  final String? trailingText;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: webCard(),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent ? Brand.accent500 : Brand.brand50,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 20, color: Brand.brand800),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Brand.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (badge > 0)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Brand.danger,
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
                if (trailingText != null)
                  Text(
                    trailingText!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Brand.brand700,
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
        ),
      ),
    );
  }
}

class SellerBalanceRow extends StatelessWidget {
  const SellerBalanceRow({
    super.key,
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: strong ? 13 : 12.5,
              color: strong ? Brand.ink : Brand.muted,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: strong ? 16 : 12.5,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.tone});

  final String label;
  final String tone; // neutral | info | good | warn | bad

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      'good' => (Brand.brand50, Brand.brand800),
      'warn' => (Brand.amber50, Brand.amber800),
      'bad' => (const Color(0xFFFEF2F2), const Color(0xFFB91C1C)),
      'info' => (Brand.sky50, Brand.sky700),
      _ => (const Color(0xFFF3F4F6), Brand.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

String payoutStatusTone(String? status) => switch (status) {
  'paid' => 'good',
  'failed' || 'rejected' => 'bad',
  'pending' || 'approved' || 'processing' => 'warn',
  _ => 'neutral',
};

String verificationTone(String? status) => switch (status) {
  'approved' => 'good',
  'rejected' => 'bad',
  'pending' => 'warn',
  _ => 'neutral',
};

void showSellerError(BuildContext context, Object error) {
  showSnack(context, '$error', error: true);
}
