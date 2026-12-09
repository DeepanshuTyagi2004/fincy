import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// The payments Fincy asks about, in the order to show them (engine order:
/// recent first, snoozed last). Empty during the first read, and it never
/// shows rows from a read that is still going (#115).
final categoryQuestionsProvider = StreamProvider<List<CategoryQuestion>>((
  ref,
) async* {
  if (ref.watch(firstReadProvider)) {
    yield const <CategoryQuestion>[];
    return;
  }
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  yield* whileSettled(ref, engine.watchCategoryQuestions());
}, retry: (_, _) => null);
