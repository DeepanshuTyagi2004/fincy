import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'search_field.dart';

/// Whether [text] holds every word of [query], whatever the case, the order
/// and the commas of an amount.
bool matchesSearch(String text, String query) {
  String plain(String s) => s.toLowerCase().replaceAll(',', '');
  final hay = plain(text);
  return plain(query).split(RegExp(r'\s+')).every(hay.contains);
}

/// A search field over a list that can grow long. It shows from [minimum]
/// entries on; a shorter list is quicker to read than to search.
///
/// `ListSearch(items: rules, text: (r) => r.payee, builder: (context, shown) => Column(...))`
class ListSearch<T> extends StatefulWidget {
  const ListSearch({
    super.key,
    required this.items,
    required this.text,
    required this.builder,
    this.hint,
    this.minimum = defaultMinimum,
  });

  static const int defaultMinimum = 8;

  final List<T> items;

  /// Everything of an entry one could search by: names, amounts, dates as
  /// they are shown.
  final String Function(T item) text;

  /// Builds the list from the entries that match, never none of a non-empty
  /// [items].
  final Widget Function(BuildContext context, List<T> shown) builder;

  /// "Search" when null.
  final String? hint;
  final int minimum;

  @override
  State<ListSearch<T>> createState() => _ListSearchState<T>();
}

class _ListSearchState<T> extends State<ListSearch<T>> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final query = _query.text.trim();
    // Kept while something is typed: the list may shrink under the search.
    if (items.length < widget.minimum && query.isEmpty) {
      return widget.builder(context, items);
    }
    final l10n = AppLocalizations.of(context);
    final shown = query.isEmpty
        ? items
        : [
            for (final item in items)
              if (matchesSearch(widget.text(item), query)) item,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FincySearchField(
          fieldKey: const ValueKey('list-search'),
          controller: _query,
          hint: widget.hint ?? l10n.listSearchHint,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Space.s12),
        if (shown.isEmpty && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s24),
            child: Semantics(
              liveRegion: true,
              child: Text(
                l10n.listSearchNone(query),
                key: const ValueKey('list-search-none'),
                textAlign: TextAlign.center,
                style: FincyType.p.copyWith(color: context.fincyColors.soft),
              ),
            ),
          )
        else
          widget.builder(context, shown),
      ],
    );
  }
}
