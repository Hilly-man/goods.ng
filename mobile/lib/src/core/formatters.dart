import 'package:intl/intl.dart';

final NumberFormat _wholeNaira = NumberFormat.currency(
  locale: 'en_NG',
  symbol: '₦',
  decimalDigits: 0,
);

final NumberFormat _decimalNaira = NumberFormat.currency(
  locale: 'en_NG',
  symbol: '₦',
  decimalDigits: 2,
);

/// Formats API money strings ("1234.00") as naira, hiding ".00" for whole amounts.
String money(String? value, {bool compactAbove = false}) {
  if (value == null || value.isEmpty) return '₦0';
  final parsed = num.tryParse(value);
  if (parsed == null) return '₦$value';
  if (compactAbove && parsed >= 1000000) {
    return '₦${trimNumber(parsed / 1000000)}m';
  }
  if (compactAbove && parsed >= 100000) {
    return '₦${trimNumber(parsed / 1000)}k';
  }
  final hasKobo = parsed != parsed.roundToDouble();
  return hasKobo ? _decimalNaira.format(parsed) : _wholeNaira.format(parsed);
}

String trimNumber(num n) {
  final fixed = n.toStringAsFixed(1);
  return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
}

String conditionLabel(String? value) => switch (value) {
  'brand_new' => 'Brand new',
  'foreign_used' => 'Foreign used',
  'nigerian_used' => 'Nigerian used',
  'refurbished' => 'Refurbished',
  _ => 'Used',
};

String verificationLabel(String? value) => switch (value) {
  'unverified' => 'Unverified',
  'phone' => 'Phone verified',
  'identity_verified' => 'ID verified',
  'business_verified' => 'Business verified',
  _ => 'Verified',
};

bool isVerified(String? value) =>
    value == 'identity_verified' ||
    value == 'business_verified' ||
    value == 'phone';

String sellerInitials(String? name) {
  if (name == null || name.trim().isEmpty) return 'G';
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty) return 'G';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

String timeAgo(DateTime? date) {
  if (date == null) return '';
  final diff = DateTime.now().difference(date.toLocal());
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
  return DateFormat('d MMM').format(date.toLocal());
}

String chatTime(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  final now = DateTime.now();
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return DateFormat('HH:mm').format(local);
  }
  return DateFormat('d MMM').format(local);
}

String dateLabel(DateTime? date) {
  if (date == null) return '';
  return DateFormat('d MMM yyyy, HH:mm').format(date.toLocal());
}

String orderStatusLabel(String? status) => switch (status) {
  'pending_payment' => 'Awaiting payment',
  'awaiting_seller' => 'Awaiting seller',
  'processing' => 'Processing',
  'dispatched' => 'Dispatched',
  'delivered' => 'Delivered',
  'awaiting_buyer_confirmation' => 'Confirm delivery',
  'completed' => 'Completed',
  'cancelled' => 'Cancelled',
  'refunded' => 'Refunded',
  'disputed' => 'Disputed',
  _ => (status ?? '').replaceAll('_', ' '),
};

String negotiationStatusLabel(String? status) => switch (status) {
  'open' => 'Offer pending',
  'accepted' => 'Offer accepted',
  'declined' => 'Declined',
  'withdrawn' => 'Withdrawn',
  'expired' => 'Expired',
  'converted' => 'Ordered',
  _ => (status ?? '').replaceAll('_', ' '),
};

String roleLabel(String? role) => role == 'seller' ? 'Seller' : 'Buyer';

String shortName(String? name, {int max = 18}) {
  if (name == null) return '';
  return name.length <= max ? name : '${name.substring(0, max - 1)}…';
}
