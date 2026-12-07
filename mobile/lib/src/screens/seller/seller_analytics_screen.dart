import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/models.dart';
import '../../navigation.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'seller_common.dart';

class SellerAnalyticsScreen extends StatefulWidget {
  const SellerAnalyticsScreen({super.key});

  @override
  State<SellerAnalyticsScreen> createState() => _SellerAnalyticsScreenState();
}

class _SellerAnalyticsScreenState extends State<SellerAnalyticsScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson(
        '/sellers/me/analytics',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading analytics…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final d = _data ?? const {};
    final views = asMapList(d['views_by_day']);
    final contacts = asMapList(d['contacts_by_day']);
    final top = asMapList(d['top_products']);
    final totalViews = views.fold<int>(
      0,
      (sum, item) => sum + asInt(item['views']),
    );
    final totalContacts = asMapList(
      asMap(d['contacts_by_channel']),
    ).fold<int>(0, (sum, item) => sum + asInt(item['value']));
    final maxViews = views.fold<int>(
      1,
      (max, item) => asInt(item['views']) > max ? asInt(item['views']) : max,
    );

    return RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: SellerStatTile(
                  label: 'Views (${asInt(d['days'], 30)}d)',
                  value: '$totalViews',
                  icon: Icons.visibility_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SellerStatTile(
                  label: 'Direct contacts',
                  value: '$totalContacts',
                  icon: Icons.phone_outlined,
                ),
              ),
            ],
          ),
          if (!asBool(d['premium']))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Brand.brand50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'You are seeing the basic analytics view. Premium sellers get advanced listing analytics and daily breakdowns.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.brand800,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          SellerSection(
            title: 'Listing views per day',
            child: views.isEmpty
                ? const Text(
                    'No views recorded yet.',
                    style: TextStyle(fontSize: 13, color: Brand.muted),
                  )
                : SizedBox(
                    height: 130,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final item in views)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 1.5,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    '${asInt(item['views'])}',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      color: Brand.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Container(
                                    height:
                                        (asInt(item['views']) / maxViews) * 95 +
                                        4,
                                    decoration: BoxDecoration(
                                      color: Brand.brand600,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    (asString(item['date']) ?? '')
                                        .split('-')
                                        .last,
                                    style: const TextStyle(
                                      fontSize: 8,
                                      color: Brand.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          if (contacts.isNotEmpty)
            SellerSection(
              title: 'Contacts per day',
              child: Column(
                children: [
                  for (final item in contacts)
                    SellerBalanceRow(
                      label: asString(item['date']) ?? '',
                      value: '${asInt(item['contacts'])} contacts',
                    ),
                  const SizedBox(height: 6),
                  for (final entry in asMap(d['contacts_by_channel']).entries)
                    SellerBalanceRow(
                      label: entry.key.toString(),
                      value: '${asInt(entry.value)}',
                    ),
                ],
              ),
            ),
          SellerSection(
            title: 'Top listings',
            child: top.isEmpty
                ? const Text(
                    'No listing activity yet.',
                    style: TextStyle(fontSize: 13, color: Brand.muted),
                  )
                : Column(
                    children: [
                      for (final product in top)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: InkWell(
                            onTap: () => openProduct(
                              context,
                              asString(product['slug']) ?? '',
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        asString(product['title']) ?? 'Listing',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${asInt(product['views'])} views · ${asInt(product['enquiries'])} chats · ${asInt(product['favourites'])} saves',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Brand.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: Brand.muted,
                                ),
                              ],
                            ),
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
