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
    this.owedBy,
  });

  final SplitType type;
  final String payerId;
  final Set<String> out;
  final Map<String, int> inputs;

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
  }) => SplitPlan(
    type: type ?? this.type,
    payerId: payerId ?? this.payerId,
    out: out ?? this.out,
    inputs: inputs ?? this.inputs,
    owedBy: inputs != null || (type != null && type != this.type)
        ? null
        : owedBy,
  );

  /// The same plan with an "owed everything" choice worked out for [total]
  /// over [ids]; any other plan comes back as it is.
  SplitPlan rebased(int total, List<String> ids) {
    final who = owedBy;
    if (who == null || type != SplitType.exact || !ids.contains(who)) {
      return this;
    }
    return SplitPlan(
      type: type,
      payerId: payerId,
      out: out,
      inputs: {for (final id in ids) id: id == who ? total : 0},
      owedBy: who,
    );
  }
}
