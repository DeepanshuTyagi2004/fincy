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
  });

  final SplitType type;
  final String payerId;
  final Set<String> out;
  final Map<String, int> inputs;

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
  );
}
