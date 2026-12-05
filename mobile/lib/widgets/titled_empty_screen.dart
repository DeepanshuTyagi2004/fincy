import 'package:flutter/material.dart';

import '../app/theme/tokens.dart';
import 'entrance.dart';
import 'fincy_scaffold.dart';
import 'glass_panel.dart';
import 'states.dart';

/// A tab screen that has a title and one glass card saying what is coming.
/// Shown for features that have no data yet, so nothing is invented.
class TitledEmptyScreen extends StatelessWidget {
  const TitledEmptyScreen({
    super.key,
    required this.title,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.icon,
  });

  final String title;
  final String emptyTitle;
  final String emptyMessage;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      Space.screen,
      Space.s16,
      Space.screen,
      FincyContentInset.of(context) + Space.s16,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Entrance(
          index: 0,
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ),
        const SizedBox(height: Space.s16),
        Entrance(
          index: 1,
          child: GlassPanel(
            child: SizedBox(
              height: Sizes.emptyCardHeight,
              child: EmptyState(
                icon: icon,
                title: emptyTitle,
                message: emptyMessage,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
