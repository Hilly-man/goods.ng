import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_cards.dart';
import '../widgets/web_header.dart';

class SearchFilters {
  const SearchFilters({
    this.category,
    this.state,
    this.city,
    this.conditions = const {},
    this.minPrice,
    this.maxPrice,
    this.brand,
    this.postedWithin,
    this.sort = 'relevance',
    this.premium = false,
    this.verified = false,
    this.negotiable = false,
    this.bnpl = false,
    this.protected = false,
    this.withPhotos = false,
  });

  final String? category;
  final String? state;
  final String? city;
  final Set<String> conditions;
  final String? minPrice;
  final String? maxPrice;
  final String? brand;
  final String? postedWithin;
  final String sort;
  final bool premium;
  final bool verified;
  final bool negotiable;
  final bool bnpl;
  final bool protected;
  final bool withPhotos;

  int get activeCount {
    var n = 0;
    if (category != null) n++;
    if (state != null) n++;
    if (city != null) n++;
    n += conditions.length;
    if (minPrice != null || maxPrice != null) n++;
    if (brand != null) n++;
    if (postedWithin != null) n++;
    if (premium) n++;
    if (verified) n++;
    if (negotiable) n++;
    if (bnpl) n++;
    if (protected) n++;
    if (withPhotos) n++;
    return n;
  }

  SearchFilters copyWith({
    String? category,
    String? state,
    String? city,
    Set<String>? conditions,
    String? minPrice,
    String? maxPrice,
    String? brand,
    String? postedWithin,
    String? sort,
    bool? premium,
    bool? verified,
    bool? negotiable,
    bool? bnpl,
    bool? protected,
    bool? withPhotos,
    bool clearCategory = false,
    bool clearState = false,
    bool clearCity = false,
    bool clearPrice = false,
    bool clearBrand = false,
    bool clearPosted = false,
  }) => SearchFilters(
    category: clearCategory ? null : (category ?? this.category),
    state: clearState ? null : (state ?? this.state),
    city: clearCity ? null : (city ?? this.city),
    conditions: conditions ?? this.conditions,
    minPrice: clearPrice ? null : (minPrice ?? this.minPrice),
    maxPrice: clearPrice ? null : (maxPrice ?? this.maxPrice),
    brand: clearBrand ? null : (brand ?? this.brand),
    postedWithin: clearPosted ? null : (postedWithin ?? this.postedWithin),
    sort: sort ?? this.sort,
    premium: premium ?? this.premium,
    verified: verified ?? this.verified,
    negotiable: negotiable ?? this.negotiable,
    bnpl: bnpl ?? this.bnpl,
    protected: protected ?? this.protected,
    withPhotos: withPhotos ?? this.withPhotos,
  );
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
    this.initialPremium = false,
    this.initialVerified = false,
    this.initialSort = 'relevance',
    this.embedded = false,
    this.initialState,
    this.initialCity,
  });

  final String initialQuery;
  final String? initialCategory;
  final bool initialPremium;
  final bool initialVerified;
  final String initialSort;
  final bool embedded;
  final String? initialState;
  final String? initialCity;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late SearchFilters _filters = SearchFilters(
    category: widget.initialCategory,
    premium: widget.initialPremium,
    verified: widget.initialVerified,
    sort: widget.initialSort,
    state: widget.initialState,
    city: widget.initialCity,
  );
  late String _query = widget.initialQuery;

  List<ProductCard> _items = const [];
  List<Category> _categories = const [];
  int _total = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCategories();
      _search();
    });
  }

  Future<void> _loadCategories() async {
    try {
      final data = await context.read<ApiClient>().get('/categories');
      if (mounted) {
        final categories = asMapList(data).map(Category.fromJson).toList()
          ..sort((a, b) => b.listingCount.compareTo(a.listingCount));
        setState(() => _categories = categories);
      }
    } catch (_) {
      // Filters still work without category options.
    }
  }

  Map<String, dynamic> get _queryParams => {
    'q': _query,
    'category': _filters.category,
    'state': _filters.state,
    'city': _filters.city,
    'condition': _filters.conditions.toList(),
    'min_price': _filters.minPrice,
    'max_price': _filters.maxPrice,
    'brand': _filters.brand,
    'posted_within': _filters.postedWithin,
    'sort': _filters.sort,
    'premium': _filters.premium ? true : null,
    'verified': _filters.verified ? true : null,
    'negotiable': _filters.negotiable ? true : null,
    'bnpl': _filters.bnpl ? true : null,
    'protected': _filters.protected ? true : null,
    'with_photos': _filters.withPhotos ? true : null,
    'page': 1,
    'page_size': 100,
  };

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson(
        '/products',
        query: _queryParams,
      );
      final page = PageResult.fromJson(data, ProductCard.fromJson);
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _total = page.total;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  String get _heading {
    if (_query.isNotEmpty) return 'Results for “$_query”';
    final slug = _filters.category;
    if (slug != null) {
      for (final category in _categories) {
        if (category.slug == slug) return category.name;
        for (final child in category.children) {
          if (child.slug == slug) return child.name;
        }
      }
      return 'All ads';
    }
    return 'All ads';
  }

  int get _sortCount =>
      (_filters.sort != 'relevance' ? 1 : 0) +
      (_filters.postedWithin != null ? 1 : 0);

  Future<void> _openFilters() async {
    final result = await Navigator.of(context).push<SearchFilters>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => FiltersPage(
          filters: _filters,
          categories: _categories,
          total: _total,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => _filters = result);
      _search();
    }
  }

  void _setSort(String sort) {
    setState(() => _filters = _filters.copyWith(sort: sort));
    _search();
  }

  void _setPosted(String? days) {
    setState(
      () => _filters = days == null
          ? _filters.copyWith(clearPosted: true)
          : _filters.copyWith(postedWithin: days),
    );
    _search();
  }

  @override
  Widget build(BuildContext context) {
    final view = context.watch<ListingViewController>();
    final content = Column(
      children: [
        WebHeader(
          showBack: true,
          initialQuery: _query,
          onSearchSubmitted: (q) {
            setState(() => _query = q);
            _search();
          },
          locationState: _filters.state,
          locationCity: _filters.city,
          onLocationChanged: (loc) {
            setState(
              () => _filters = _filters.copyWith(
                state: loc.state,
                city: loc.city,
                clearState: loc.state == null,
                clearCity: loc.city == null,
              ),
            );
            _search();
          },
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
            children: [
              Text(
                _heading,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),
              _FilterButton(
                count: _filters.activeCount + _sortCount,
                onTap: _openFilters,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ResultsPill(
                      total: _total,
                      title: _query.isNotEmpty ? '“$_query”' : 'all ads',
                    ),
                  ),
                  const SizedBox(width: 6),
                  _ViewButton(controller: view),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _SortPill(value: _filters.sort, onChanged: _setSort),
                  const SizedBox(width: 6),
                  _PostedPill(
                    selected: _filters.postedWithin,
                    onChanged: _setPosted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_loading)
                const SizedBox(
                  height: 320,
                  child: LoadingView(message: 'Searching listings…'),
                )
              else if (_error != null)
                SizedBox(
                  height: 320,
                  child: ErrorView(message: _error!, onRetry: _search),
                )
              else if (_items.isEmpty)
                Container(
                  decoration: webCard(),
                  child: EmptyView(
                    title: 'No ads match your search',
                    subtitle:
                        'Try fewer filters, a different spelling, or search all of Nigeria.',
                    icon: Icons.search_off_rounded,
                    actionLabel: _filters.activeCount > 0
                        ? 'Clear all filters'
                        : null,
                    onAction: _filters.activeCount > 0
                        ? () {
                            setState(
                              () =>
                                  _filters = SearchFilters(sort: _filters.sort),
                            );
                            _search();
                          }
                        : null,
                  ),
                )
              else
                ProductMasonry(
                  items: _items,
                  view: view.isList,
                  onOpen: (p) => openProduct(context, p.slug),
                ),
            ],
          ),
        ),
      ],
    );

    if (widget.embedded) return Scaffold(body: SafeArea(child: content));
    return Scaffold(body: content);
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Brand.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.tune_rounded, size: 18, color: Brand.brand700),
            const SizedBox(width: 6),
            const Text(
              'Filters',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: Brand.brand700,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultsPill extends StatelessWidget {
  const _ResultsPill({required this.total, required this.title});

  final int total;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Brand.line.withValues(alpha: 0.6)),
      ),
      child: Text.rich(
        TextSpan(
          style: const TextStyle(fontSize: 12.5, color: Brand.muted),
          children: [
            TextSpan(
              text: '$total',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Brand.ink,
              ),
            ),
            const TextSpan(text: ' results for '),
            TextSpan(
              text: title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Brand.ink,
              ),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _PillShell extends StatelessWidget {
  const _PillShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Brand.line),
      ),
      child: child,
    );
  }
}

class _SortPill extends StatelessWidget {
  const _SortPill({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  static const _labels = {
    'relevance': 'Most relevant',
    'newest': 'Newest first',
    'price_asc': 'Lowest price',
    'price_desc': 'Highest price',
  };

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (context) => _labels.entries
          .map((e) => PopupMenuItem(value: e.key, child: Text(e.value)))
          .toList(),
      child: _PillShell(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.swap_vert_rounded,
              size: 15,
              color: Brand.brand700,
            ),
            const SizedBox(width: 3),
            Text(
              _labels[value] ?? 'Sort',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const Icon(Icons.expand_more_rounded, size: 15, color: Brand.muted),
          ],
        ),
      ),
    );
  }
}

class _PostedPill extends StatelessWidget {
  const _PostedPill({required this.selected, required this.onChanged});

  final String? selected;
  final ValueChanged<String?> onChanged;

  static const _labels = {
    null: 'Any time',
    '1': 'Last 24 hours',
    '7': 'Last 7 days',
    '30': 'Last 30 days',
  };

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String?>(
      initialValue: selected,
      onSelected: onChanged,
      itemBuilder: (context) => _labels.entries
          .map(
            (e) => PopupMenuItem<String?>(value: e.key, child: Text(e.value)),
          )
          .toList(),
      child: _PillShell(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.schedule_rounded, size: 15, color: Brand.brand700),
            const SizedBox(width: 3),
            Text(
              _labels[selected] ?? 'Any time',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const Icon(Icons.expand_more_rounded, size: 15, color: Brand.muted),
          ],
        ),
      ),
    );
  }
}

class _ViewButton extends StatelessWidget {
  const _ViewButton({required this.controller});

  final ListingViewController controller;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: controller.toggle,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Brand.line),
        ),
        alignment: Alignment.center,
        child: Icon(
          controller.isList ? Icons.grid_view_rounded : Icons.view_list_rounded,
          size: 19,
          color: Brand.ink,
        ),
      ),
    );
  }
}

class FiltersPage extends StatefulWidget {
  const FiltersPage({
    super.key,
    required this.filters,
    required this.categories,
    required this.total,
  });

  final SearchFilters filters;
  final List<Category> categories;
  final int total;

  @override
  State<FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<FiltersPage> {
  late SearchFilters _filters = widget.filters;
  late final TextEditingController _min = TextEditingController(
    text: widget.filters.minPrice ?? '',
  );
  late final TextEditingController _max = TextEditingController(
    text: widget.filters.maxPrice ?? '',
  );
  Map<String, List<String>> _cities = const {};
  List<String> _brands = const [];
  bool _allCategories = false;
  bool _allBrands = false;

  static const _conditions = {
    'brand_new': 'Brand new',
    'foreign_used': 'Foreign used',
    'nigerian_used': 'Nigerian used',
    'refurbished': 'Refurbished',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOptions());
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    final api = context.read<ApiClient>();
    try {
      final results = await Future.wait<dynamic>([
        api.get('/locations'),
        api.get('/products/brands'),
      ]);
      if (!mounted) return;
      final cities = asMap(asMap(results[0])['cities']);
      setState(() {
        _cities = cities.map(
          (key, value) => MapEntry(
            key,
            (value is List ? value : const [])
                .map((e) => e.toString())
                .toList(),
          ),
        );
        _brands = (results[1] is List)
            ? (results[1] as List).map((e) => e.toString()).toList()
            : const [];
      });
    } catch (_) {
      // Optional filter data.
    }
  }

  void _applyPrice(String lo, String hi) {
    setState(() {
      _filters = _filters.copyWith(
        minPrice: lo.isEmpty ? null : lo,
        maxPrice: hi.isEmpty ? null : hi,
        clearPrice: lo.isEmpty && hi.isEmpty,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleCategories = _allCategories
        ? widget.categories
        : widget.categories.take(8).toList();
    final visibleBrands = _allBrands ? _brands : _brands.take(8).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Brand.ink,
        title: const Text(
          'Filters',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Brand.ink,
          ),
        ),
        iconTheme: const IconThemeData(color: Brand.ink),
        actions: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          _FilterCard(
            title: 'Categories',
            headerBrand: true,
            children: [
              _CheckRow(
                label: 'All categories',
                checked: _filters.category == null,
                type: _CheckType.radio,
                onTap: () => setState(
                  () => _filters = _filters.copyWith(clearCategory: true),
                ),
              ),
              for (final c in visibleCategories)
                _CheckRow(
                  label: c.name,
                  trailing: '${c.listingCount}',
                  checked: _filters.category == c.slug,
                  type: _CheckType.radio,
                  onTap: () => setState(
                    () => _filters = _filters.copyWith(category: c.slug),
                  ),
                ),
              if (widget.categories.length > 8)
                _ShowMore(
                  expanded: _allCategories,
                  label: 'Show all ${widget.categories.length}',
                  onTap: () => setState(() => _allCategories = !_allCategories),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: 'Location',
            subtitle: _filters.city ?? _filters.state ?? 'All Nigeria',
            children: [
              DropdownButtonFormField<String>(
                initialValue: _filters.state,
                isExpanded: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                  isDense: true,
                ),
                hint: const Text('All Nigeria'),
                items: kNigerianStates
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (value) => setState(() {
                  _filters = value == null
                      ? _filters.copyWith(clearState: true, clearCity: true)
                      : _filters.copyWith(state: value, clearCity: true);
                }),
              ),
              if ((_filters.state ?? '').isNotEmpty &&
                  (_cities[_filters.state] ?? const []).isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _filters.city,
                  isExpanded: true,
                  decoration: const InputDecoration(isDense: true),
                  hint: Text('All of ${_filters.state}'),
                  items: (_cities[_filters.state] ?? const [])
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (value) => setState(() {
                    _filters = value == null
                        ? _filters.copyWith(clearCity: true)
                        : _filters.copyWith(city: value);
                  }),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: 'Price, ₦',
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _min,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: 'min',
                        isDense: true,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('–', style: TextStyle(color: Brand.muted)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _max,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: 'max',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _PricePreset(
                    label: 'Under ₦150k',
                    min: null,
                    max: '150000',
                    filters: _filters,
                    onTap: _applyPrice,
                  ),
                  _PricePreset(
                    label: '₦150k – ₦500k',
                    min: '150000',
                    max: '500000',
                    filters: _filters,
                    onTap: _applyPrice,
                  ),
                  _PricePreset(
                    label: 'Over ₦500k',
                    min: '500000',
                    max: null,
                    filters: _filters,
                    onTap: _applyPrice,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      _min.clear();
                      _max.clear();
                      _applyPrice('', '');
                    },
                    child: const Text(
                      'Clear',
                      style: TextStyle(color: Brand.muted),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _applyPrice(_min.text.trim(), _max.text.trim()),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: 'Condition',
            children: [
              for (final entry in _conditions.entries)
                _CheckRow(
                  label: entry.value,
                  checked: _filters.conditions.contains(entry.key),
                  onTap: () {
                    final next = {..._filters.conditions};
                    next.contains(entry.key)
                        ? next.remove(entry.key)
                        : next.add(entry.key);
                    setState(
                      () => _filters = _filters.copyWith(conditions: next),
                    );
                  },
                ),
            ],
          ),
          if (_brands.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Section(
              title: 'Brand',
              children: [
                _CheckRow(
                  label: 'Any brand',
                  checked: _filters.brand == null,
                  type: _CheckType.radio,
                  onTap: () => setState(
                    () => _filters = _filters.copyWith(clearBrand: true),
                  ),
                ),
                for (final brand in visibleBrands)
                  _CheckRow(
                    label: brand,
                    checked: _filters.brand == brand,
                    type: _CheckType.radio,
                    onTap: () => setState(
                      () => _filters = _filters.copyWith(brand: brand),
                    ),
                  ),
                if (_brands.length > 8)
                  _ShowMore(
                    expanded: _allBrands,
                    label: 'Show all ${_brands.length}',
                    onTap: () => setState(() => _allBrands = !_allBrands),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          _Section(
            title: 'Verified sellers',
            children: [
              _CheckRow(
                label: 'Verified sellers only',
                checked: _filters.verified,
                onTap: () => setState(
                  () => _filters = _filters.copyWith(
                    verified: !_filters.verified,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: 'Deals & payment',
            children: [
              _CheckRow(
                label: 'Protected Checkout',
                checked: _filters.protected,
                onTap: () => setState(
                  () => _filters = _filters.copyWith(
                    protected: !_filters.protected,
                  ),
                ),
              ),
              _CheckRow(
                label: 'Goods Flex (pay small-small)',
                checked: _filters.bnpl,
                onTap: () => setState(
                  () => _filters = _filters.copyWith(bnpl: !_filters.bnpl),
                ),
              ),
              _CheckRow(
                label: 'Negotiable price',
                checked: _filters.negotiable,
                onTap: () => setState(
                  () => _filters = _filters.copyWith(
                    negotiable: !_filters.negotiable,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: 'Photos',
            children: [
              _CheckRow(
                label: 'With photos',
                checked: _filters.withPhotos,
                onTap: () => setState(
                  () => _filters = _filters.copyWith(
                    withPhotos: !_filters.withPhotos,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () {
              setState(() => _filters = SearchFilters(sort: _filters.sort));
              _min.clear();
              _max.clear();
            },
            child: const Text('Clear all filters'),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Brand.line)),
        ),
        padding: EdgeInsets.fromLTRB(
          12,
          10,
          12,
          MediaQuery.paddingOf(context).bottom + 10,
        ),
        child: FilledButton(
          onPressed: () => Navigator.pop(context, _filters),
          child: Text(
            widget.total > 0 ? 'Show ${widget.total} ads' : 'Show results',
          ),
        ),
      ),
    );
  }
}

enum _CheckType { checkbox, radio }

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.checked,
    required this.onTap,
    this.type = _CheckType.checkbox,
    this.trailing,
  });

  final String label;
  final bool checked;
  final VoidCallback onTap;
  final _CheckType type;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: checked ? Brand.brand700 : Colors.white,
                borderRadius: BorderRadius.circular(
                  type == _CheckType.radio ? 999 : 4,
                ),
                border: Border.all(
                  color: checked ? Brand.brand700 : Brand.brand300,
                  width: 1.5,
                ),
              ),
              child: checked
                  ? Icon(
                      type == _CheckType.radio
                          ? Icons.circle
                          : Icons.check_rounded,
                      size: type == _CheckType.radio ? 8 : 13,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 14.5, height: 1.3),
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: const TextStyle(fontSize: 12, color: Brand.muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _PricePreset extends StatelessWidget {
  const _PricePreset({
    required this.label,
    required this.min,
    required this.max,
    required this.filters,
    required this.onTap,
  });

  final String label;
  final String? min;
  final String? max;
  final SearchFilters filters;
  final void Function(String lo, String hi) onTap;

  @override
  Widget build(BuildContext context) {
    final selected = filters.minPrice == min && filters.maxPrice == max;
    return InkWell(
      onTap: () => onTap(min ?? '', max ?? ''),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Brand.brand50 : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? Brand.brand600 : Brand.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? Brand.brand800 : Brand.ink,
          ),
        ),
      ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard({
    required this.title,
    required this.children,
    this.headerBrand = false,
  });

  final String title;
  final List<Widget> children;
  final bool headerBrand;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: webCard(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: headerBrand ? Brand.brand700 : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: headerBrand ? Colors.white : Brand.ink,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatefulWidget {
  const _Section({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: webCard(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Brand.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    _open ? Icons.remove_rounded : Icons.add_rounded,
                    size: 18,
                    color: Brand.muted,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
        ],
      ),
    );
  }
}

class _ShowMore extends StatelessWidget {
  const _ShowMore({
    required this.expanded,
    required this.label,
    required this.onTap,
  });

  final bool expanded;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 32),
        ),
        child: Text(
          expanded ? 'Show less' : label,
          style: const TextStyle(
            fontSize: 13,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}
