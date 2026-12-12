import 'package:fincy/features/splits/split_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final at = DateTime(2026, 12, 11, 10);

  SplitDraft draft({
    int total = 1000,
    List<String> ids = const ['me', 'a', 'b'],
    List<int>? shares = const [400, 300, 300],
    String payerId = 'me',
    String? meUserId = 'u-me',
    String? groupId,
    String? note = 'dinner',
  }) => buildSplitDraft(
    total: total,
    ids: ids,
    shares: shares,
    payerId: payerId,
    meUserId: meUserId,
    groupId: groupId,
    note: note,
    at: at,
  );

  test('payer me: server gets every Fincy share', () {
    final d = draft();
    expect(d.block, isNull);
    expect(d.server!.paise, 1000);
    expect(d.server!.payerUserId, 'u-me');
    expect(d.server!.note, 'dinner');
    expect(
      [for (final s in d.server!.shares) (s.userId, s.paise)],
      [('u-me', 400), ('a', 300), ('b', 300)],
    );
    expect(d.local, isEmpty);
  });

  test('zero rows are dropped', () {
    final d = draft(shares: [500, 500, 0]);
    expect(d.server!.shares.map((s) => s.userId), ['u-me', 'a']);
    expect(d.local, isEmpty);
  });

  test('draft with pending person blocked needsJoin', () {
    final d = draft(ids: ['me', 'a', 'p-1']);
    expect(d.block, SplitBlock.needsJoin);
    expect(d.server, isNull);
    expect(d.local, isEmpty);
  });

  test('needsJoin also for only pending people, a pending payer or no id', () {
    expect(
      draft(ids: ['me', 'p-1', 'p-2'], shares: [400, 300, 300]).block,
      SplitBlock.needsJoin,
    );
    expect(
      draft(ids: ['me', 'p-1'], shares: [0, 1000]).block,
      SplitBlock.needsJoin,
    );
    expect(
      draft(ids: ['me', 'a', 'p-1'], payerId: 'p-1').block,
      SplitBlock.needsJoin,
    );
    expect(
      draft(ids: ['me', 'a', 'p-1'], payerId: 'a').block,
      SplitBlock.needsJoin,
    );
    // The meUserId check does not come first.
    expect(
      draft(ids: ['me', 'p-1'], meUserId: null).block,
      SplitBlock.needsJoin,
    );
  });

  test('other payer, my share 0, no group is blocked', () {
    final d = draft(payerId: 'a', ids: ['me', 'a'], shares: [0, 1000]);
    expect(d.block, SplitBlock.zeroShareNeedsGroup);
    expect(d.server, isNull);
  });

  test('other payer, my share 0, in a group: no me row', () {
    final d = draft(
      payerId: 'a',
      ids: ['me', 'a'],
      shares: [0, 1000],
      groupId: 'g1',
    );
    expect(d.block, isNull);
    expect(d.server!.payerUserId, 'a');
    expect(d.server!.groupId, 'g1');
    expect(d.server!.shares.map((s) => s.userId), ['a']);
  });

  test('other payer with my share keeps the me row', () {
    final d = draft(payerId: 'a', ids: ['me', 'a'], shares: [500, 500]);
    expect(d.server!.shares.map((s) => s.userId), ['u-me', 'a']);
  });

  test('shares null is not adding up', () {
    expect(draft(shares: null).block, SplitBlock.notAddingUp);
  });

  test('nobody: only me, or everyone else at 0', () {
    expect(draft(ids: ['me'], shares: [1000]).block, SplitBlock.nobody);
    expect(draft(shares: [1000, 0, 0]).block, SplitBlock.nobody);
    expect(draft(ids: ['me'], shares: null).block, SplitBlock.nobody);
  });

  test('meUserId null and a server request needed: needsAccount', () {
    final d = draft(meUserId: null);
    expect(d.block, SplitBlock.needsAccount);
    expect(d.server, isNull);
    expect(d.local, isEmpty);
  });

  test('meUserId null with a non-me payer: needsAccount', () {
    final d = draft(
      meUserId: null,
      payerId: 'a',
      ids: ['me', 'a'],
      shares: [500, 500],
    );
    expect(d.block, SplitBlock.needsAccount);
    expect(d.local, isEmpty);
  });

  test('withTicket keeps the request and adds the ticket', () {
    final r = draft().server!.withTicket('t1');
    expect(r.ticket, 't1');
    expect(r.paise, 1000);
    expect(r.shares, hasLength(3));
    expect(r.toJson()['ticket'], 't1');
  });
}
