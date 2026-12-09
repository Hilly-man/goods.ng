import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../theme.dart';
import 'app_image.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 14, color: Brand.muted),
                  ),
                ),
            ],
          ),
        ),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Brand.brand700,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: Brand.brand700,
                  ),
                ],
              ),
            ),
          ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class PriceText extends StatelessWidget {
  const PriceText(
    this.price, {
    super.key,
    this.size = 15,
    this.compactAbove = false,
    this.color,
  });

  final String price;
  final double size;
  final bool compactAbove;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      money(price, compactAbove: compactAbove),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: color ?? Brand.brand800,
      ),
    );
  }
}

/// Price with the pre-slash price struck through and the discount, when the seller has cut the price.
class SlashedPrice extends StatelessWidget {
  const SlashedPrice({
    super.key,
    required this.price,
    this.compareAtPrice,
    this.discountPercent,
    this.size = 15,
  });

  final String price;
  final String? compareAtPrice;
  final int? discountPercent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final was = num.tryParse(compareAtPrice ?? '');
    final now = num.tryParse(price) ?? 0;
    if (was == null || was <= now) return PriceText(price, size: size);
    // One line only: cards in fixed-height grids have no room for a second.
    return Row(
      children: [
        Flexible(
          child: PriceText(price, size: size, color: Brand.danger),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            money(compareAtPrice!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: size * 0.72,
              color: Brand.muted,
              decoration: TextDecoration.lineThrough,
            ),
          ),
        ),
        if ((discountPercent ?? 0) > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Brand.danger,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '-$discountPercent%',
              style: TextStyle(
                fontSize: size * 0.62,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ConditionTag extends StatelessWidget {
  const ConditionTag(this.condition, {super.key, this.extra});

  final String condition;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Brand.canvas,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        extra ?? conditionLabel(condition),
        style: const TextStyle(
          fontSize: 11,
          color: Brand.muted,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.level, this.compact = false});

  final String? level;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!isVerified(level)) {
      // Unverified sellers can list, but buyers are always told so (and contact details stay hidden).
      return Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6, vertical: 2),
        decoration: BoxDecoration(
          color: Brand.amber50,
          border: Border.all(color: Brand.amber200),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.gpp_maybe_outlined,
              size: 13,
              color: Brand.amber800,
            ),
            const SizedBox(width: 2),
            Text(
              'Not verified',
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w600,
                color: Brand.amber800,
              ),
            ),
          ],
        ),
      );
    }
    final business = level == 'business_verified';
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6, vertical: 2),
      decoration: BoxDecoration(
        color: Brand.sky50,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_rounded, size: 14, color: Brand.sky700),
          if (!compact) ...[
            const SizedBox(width: 2),
            Text(
              business ? 'Verified business' : 'Verified',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Brand.sky700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFDE68A), Color(0xFFFEF9C3)],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Color(0xFFFCD34D)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.workspace_premium_rounded,
            size: 12,
            color: Brand.premiumDark,
          ),
          if (!compact) ...[
            const SizedBox(width: 2),
            const Text(
              'Premium',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Brand.premiumDark,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class SellerAvatar extends StatelessWidget {
  const SellerAvatar({
    super.key,
    this.name,
    this.logoUrl,
    this.size = 44,
    this.tintKey,
  });

  final String? name;
  final String? logoUrl;
  final double size;
  final String? tintKey;

  @override
  Widget build(BuildContext context) {
    final tint = tintFor(tintKey ?? name ?? 'goods');
    final hasLogo = logoUrl != null && logoUrl!.isNotEmpty;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: tint.bg),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasLogo
          ? AppImage(
              url: logoUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholderIcon: Icons.storefront,
            )
          : Text(
              sellerInitials(name),
              style: TextStyle(
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
                color: tint.fg,
              ),
            ),
    );
  }
}

class MetaText extends StatelessWidget {
  const MetaText(this.text, {super.key, this.icon, this.color, this.size = 12});

  final String text;
  final IconData? icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      color: color ?? Brand.muted,
      fontWeight: FontWeight.w400,
    );
    if (icon == null) {
      return Text(
        text,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size + 1.5, color: color ?? Brand.muted),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            text,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Brand.brand700,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 14),
            Text(
              message!,
              style: const TextStyle(color: Brand.muted, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Brand.brand50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                color: Brand.brand700,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Brand.muted,
                height: 1.45,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Brand.brand50,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Brand.brand700, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Brand.muted,
                  height: 1.45,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dark toast matching the web's toast component.
void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline_rounded : Icons.info_outline_rounded,
              size: 18,
              color: error ? const Color(0xFFFCA5A5) : Brand.accent400,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Brand.ink,
      ),
    );
}

Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: message == null
          ? null
          : Text(message, style: const TextStyle(height: 1.45, fontSize: 14)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: Brand.danger)
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<String?> showPrompt(
  BuildContext context, {
  required String title,
  String? hint,
  String? initialValue,
  String confirmLabel = 'Save',
  TextInputType keyboardType = TextInputType.text,
  String? helper,
}) async {
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: keyboardType,
            decoration: InputDecoration(hintText: hint),
          ),
          if (helper != null) ...[
            const SizedBox(height: 8),
            Text(
              helper,
              style: const TextStyle(fontSize: 12, color: Brand.muted),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}
