import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../theme.dart';

/// A chosen search location. Both null means "All Nigeria".
typedef PickedLocation = ({String? state, String? city});

String locationLabel(String? state, String? city) {
  if (city != null && city.isNotEmpty) return '$city, $state';
  if (state != null && state.isNotEmpty) return state;
  return 'All Nigeria';
}

/// Bottom sheet mirroring the web header's location picker: search a city or
/// region, or pick All Nigeria. Returns null when dismissed.
Future<PickedLocation?> showLocationPicker(
  BuildContext context, {
  String? state,
  String? city,
}) {
  return showModalBottomSheet<PickedLocation>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _LocationSheet(state: state, city: city),
  );
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet({this.state, this.city});

  final String? state;
  final String? city;

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  final _query = TextEditingController();
  List<String> _states = const [];
  Map<String, List<String>> _cities = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = asMap(await context.read<ApiClient>().get('/locations'));
      if (!mounted) return;
      setState(() {
        _states = (data['states'] is List ? data['states'] as List : const [])
            .map((e) => e.toString())
            .toList();
        _cities = asMap(data['cities']).map(
          (key, value) => MapEntry(
            key,
            (value is List ? value : const [])
                .map((e) => e.toString())
                .toList(),
          ),
        );
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load locations. Check your connection.';
        });
      }
    }
  }

  void _pick(String? state, String? city) =>
      Navigator.of(context).pop<PickedLocation>((state: state, city: city));

  @override
  Widget build(BuildContext context) {
    final term = _query.text.trim().toLowerCase();
    final states = _states
        .where((s) => s.toLowerCase().contains(term))
        .toList();
    final cities = term.isEmpty
        ? const <({String name, String region})>[]
        : _cities.entries
              .expand((e) => e.value.map((name) => (name: name, region: e.key)))
              .where(
                (c) =>
                    c.name.toLowerCase().contains(term) ||
                    c.region.toLowerCase().contains(term),
              )
              .take(20)
              .toList();
    final current = locationLabel(widget.state, widget.city);

    Widget option(String label, VoidCallback onTap, {bool selected = false}) {
      return ListTile(
        dense: true,
        title: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: Brand.ink,
          ),
        ),
        trailing: selected
            ? const Icon(Icons.check_rounded, color: Brand.brand600, size: 20)
            : null,
        onTap: onTap,
      );
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: Brand.muted,
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Location',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _query,
                autofocus: false,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search by city or region',
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      children: [
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Brand.danger),
                            ),
                          ),
                        option(
                          'All Nigeria',
                          () => _pick(null, null),
                          selected: current == 'All Nigeria',
                        ),
                        if (states.isNotEmpty) ...[
                          heading('Regions'),
                          for (final s in states)
                            option(
                              s,
                              () => _pick(s, null),
                              selected:
                                  widget.state == s &&
                                  (widget.city ?? '').isEmpty,
                            ),
                        ],
                        if (cities.isNotEmpty) ...[
                          heading('Cities'),
                          for (final c in cities)
                            option(
                              '${c.name}, ${c.region}',
                              () => _pick(c.region, c.name),
                              selected:
                                  widget.city == c.name &&
                                  widget.state == c.region,
                            ),
                        ],
                        if (term.isNotEmpty && states.isEmpty && cities.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'No matching city or region',
                              style: TextStyle(color: Brand.muted),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
