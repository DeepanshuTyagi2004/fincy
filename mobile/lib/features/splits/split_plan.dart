import 'split_math.dart' show apportion;

/// How a split is divided between people.
enum SplitType { equal, exact, percent, shares, adjust }

/// What the user chose in the How to split step. `out` holds the ids ticked
/// off in Equally. `inputs` holds, per person id: exact -> paise, percent ->
/// basis points, shares -> weight, adjust -> signed paise.
class SplitPlan {
  const SplitPlan({
    this.type = SplitType.equal,
    this.payerId = 'me',
    this.out = const {},
    this.inputs = const {},
    this.typed = const {},
    this.among,
    this.owedBy,
  });

  final SplitType type;
  final String payerId;
  final Set<String> out;
  final Map<String, int> inputs;

  /// Exact and percent: the people whose amount was typed. It stays put while
  /// the others share what is left.
  final Set<String> typed;

  /// The people the amounts were chosen over; null while nobody chose. Someone
  /// added later has no share they were given.
  final Set<String>? among;

  /// Set by a quick choice ("owed everything"): the person who owes the whole
  /// amount, with everyone else at 0. The form fills `inputs` from the
  /// current amount each time, so the choice follows an amount that changes.
  /// Changing the inputs or the type by hand clears it.
  final String? owedBy;

  SplitPlan copyWith({
    SplitType? type,
    String? payerId,
    Set<String>? out,
    Map<String, int>? inputs,
    Set<String>? typed,
    Set<String>? among,
  }) => SplitPlan(
    type: type ?? this.type,
    payerId: payerId ?? this.payerId,
    out: out ?? this.out,
    inputs: inputs ?? this.inputs,
    typed: typed ?? this.typed,
    among: among ?? this.among,
    owedBy: inputs != null || (type != null && type != this.type)
        ? null
        : owedBy,
  );

  /// The plan for [total] over [ids] as they are now. An "owed everything"
  /// choice is worked out again. Exact and percent: typed rows stay, and the
  /// others share what is left of the total equally.
  SplitPlan rebased(int total, List<String> ids) {
    final who = owedBy;
    if (who != null && type == SplitType.exact && ids.contains(who)) {
      return SplitPlan(
        type: type,
        payerId: payerId,
        out: out,
        inputs: {for (final id in ids) id: id == who ? total : 0},
        among: among,
        owedBy: who,
      );
    }
    final target = switch (type) {
      SplitType.exact => total,
      SplitType.percent => 10000,
      _ => null,
    };
    if (target == null || inputs.isEmpty) return this;
    final free = [
      for (final id in ids)
        if (!typed.contains(id)) id,
    ];
    var sum = 0, fixed = 0;
    for (final id in ids) {
      sum += inputs[id] ?? 0;
      if (typed.contains(id)) fixed += inputs[id] ?? 0;
    }
    // With every row typed nothing moves: the meter shows the difference.
    if (free.isEmpty || (sum == target && ids.every(inputs.containsKey))) {
      return this;
    }
    final rest = apportion(
      target > fixed ? target - fixed : 0,
      List.filled(free.length, 1),
    );
    return copyWith(
      inputs: {
        for (final id in ids)
          if (typed.contains(id)) id: inputs[id] ?? 0,
        for (final (i, id) in free.indexed) id: rest[i],
      },
    );
  }
}
