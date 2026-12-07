import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../state/auth_controller.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'seller_common.dart';

class SellerReviewsScreen extends StatefulWidget {
  const SellerReviewsScreen({super.key});

  @override
  State<SellerReviewsScreen> createState() => _SellerReviewsScreenState();
}

class _SellerReviewsScreenState extends State<SellerReviewsScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final slug = context.read<AuthController>().user?.seller?.slug;
    if (slug == null) {
      setState(() {
        _loading = false;
        _error = 'Seller profile unavailable';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson(
        '/sellers/$slug/reviews',
        query: {'page_size': 50},
      );
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _reply(Map<String, dynamic> review) async {
    final controller = TextEditingController();
    final reply = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reply to review'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(
            hintText: 'Write a public reply…',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Post reply'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reply == null || reply.isEmpty || !mounted) return;
    try {
      await context.read<ApiClient>().post(
        '/reviews/${review['id']}/reply',
        body: {'reply': reply},
      );
      if (mounted) showSnack(context, 'Reply posted');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading reviews…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final d = _data ?? const {};
    final reviews = asMapList(d['items']);
    final summary = asMap(d['summary']);
    final average = asString(summary['average']) ?? '0';
    final count = asInt(summary['count']);
    final distribution = asMap(summary['distribution']);

    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: webCard(),
            child: Row(
              children: [
                Column(
                  children: [
                    Text(
                      average,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    Row(
                      children: List.generate(5, (i) {
                        final value = double.tryParse(average) ?? 0;
                        return Icon(
                          i < value.round()
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          size: 14,
                          color: Brand.premium,
                        );
                      }),
                    ),
                    Text(
                      '$count reviews',
                      style: const TextStyle(fontSize: 11, color: Brand.muted),
                    ),
                  ],
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    children: [
                      for (var stars = 5; stars >= 1; stars--)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 10,
                                child: Text(
                                  '$stars',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Brand.muted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: count == 0
                                        ? 0
                                        : (asInt(distribution['$stars']) /
                                                  count)
                                              .clamp(0, 1),
                                    minHeight: 6,
                                    backgroundColor: Brand.line,
                                    valueColor: const AlwaysStoppedAnimation(
                                      Brand.premium,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '${asInt(distribution['$stars'])}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Brand.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (reviews.isEmpty)
            Container(
              decoration: webCard(),
              child: const EmptyView(
                title: 'No reviews yet',
                subtitle:
                    'Completed orders can leave reviews. They will appear here.',
                icon: Icons.star_border_rounded,
              ),
            )
          else
            for (final review in reviews)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: webCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Row(
                          children: List.generate(5, (i) {
                            return Icon(
                              i < asInt(review['rating'])
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              size: 14,
                              color: Brand.premium,
                            );
                          }),
                        ),
                        const Spacer(),
                        Text(
                          timeAgo(asDate(review['created_at'])),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Brand.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Text(
                          asString(review['reviewer']) ?? 'Buyer',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (asBool(review['is_verified_purchase'])) ...[
                          const SizedBox(width: 6),
                          const StatusPill(
                            label: 'Verified purchase',
                            tone: 'info',
                          ),
                        ],
                      ],
                    ),
                    if ((asString(review['title']) ?? '').isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        asString(review['title'])!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if ((asString(review['comment']) ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        asString(review['comment'])!,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Color(0xD90F1611),
                        ),
                      ),
                    ],
                    if ((asString(review['seller_reply']) ?? '')
                        .isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Brand.brand50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your reply',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Brand.brand700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              asString(review['seller_reply'])!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _reply(review),
                          child: const Text('Reply'),
                        ),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
