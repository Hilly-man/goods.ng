import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_cards.dart';

class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  List<ProductCard> _items = const [];
  int _total = 0;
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
        '/users/me/favourites',
        query: {'page_size': 50},
      );
      final page = PageResult.fromJson(data, ProductCard.fromJson);
      if (mounted) {
        setState(() {
          _items = page.items;
          _total = page.total;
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
    final body = RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          Row(
            children: [
              const Text(
                'Saved items',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const Spacer(),
              if (!_loading && _total > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Brand.brand50,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$_total saved',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Brand.brand700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const SizedBox(
              height: 320,
              child: LoadingView(message: 'Loading saved listings…'),
            )
          else if (_error != null)
            SizedBox(
              height: 320,
              child: ErrorView(message: _error!, onRetry: _load),
            )
          else if (_items.isEmpty)
            Container(
              decoration: webCard(),
              child: const EmptyView(
                title: 'Nothing saved yet',
                subtitle: 'Tap the heart on any listing to save it for later.',
                icon: Icons.favorite_border_rounded,
              ),
            )
          else
            ProductMasonry(
              items: _items,
              onOpen: (p) async {
                await openProduct(context, p.slug);
                _load();
              },
            ),
        ],
      ),
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved items')),
      body: body,
    );
  }
}
