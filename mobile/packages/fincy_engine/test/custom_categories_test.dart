import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/categories/custom_categories.dart'
    show deleteCustomCategory;
import 'package:fincy_engine/src/store/database.dart'
    show PatternCandidatesCompanion;
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<CustomCategory> make([String name = 'Pets']) =>
      engine.createCategory(name: name, icon: 'pets', colorIndex: 2);

  Future<void> expectProblem(
    Future<Object?> call,
    CategoryProblem problem,
  ) async {
    await expectLater(
      call,
      throwsA(
        isA<CategoryException>()
            .having((e) => e.problem, 'problem', problem)
            .having((e) => e.toString(), 'text', contains('$problem')),
      ),
    );
  }

  test('creates a category with a custom id, in creation order', () async {
    final a = await make('  Pets   and  vets ');
    final b = await make('Gym');
    expect(a.id, matches(RegExp(r'^custom:[0-9a-f-]{36}$')));
    expect(a.name, 'Pets and vets');
    expect(a.icon, 'pets');
    expect(a.colorIndex, 2);
    expect(isCustomCategory(a.id), isTrue);
    expect(isCustomCategory('food'), isFalse);
    expect((await engine.customCategories()).map((c) => c.id), [a.id, b.id]);
    expect((await engine.watchCustomCategories().first).map((c) => c.name), [
      'Pets and vets',
      'Gym',
    ]);
  });

  test('refuses an empty, long or duplicate name', () async {
    await make('Pets');
    await expectProblem(make('   '), CategoryProblem.empty);
    await expectProblem(make('x' * 25), CategoryProblem.tooLong);
    expect((await make('y' * 24)).name, hasLength(24));
    await expectProblem(make('pETs'), CategoryProblem.duplicate);
    await expectProblem(
      engine.createCategory(
        name: 'FOOD',
        icon: 'pets',
        colorIndex: 0,
        reservedNames: {'Food'},
      ),
      CategoryProblem.duplicate,
    );
    expect(maxCategoryNameLength, 24);
  });

  test('renames and restyles; its own name is not a duplicate', () async {
    final a = await make('Pets');
    final b = await make('Gym');
    await engine.updateCategory(
      a.id,
      name: 'pets',
      icon: 'cake',
      colorIndex: 4,
    );
    final stored = (await engine.customCategories()).first;
    expect((stored.name, stored.icon, stored.colorIndex), ('pets', 'cake', 4));
    await expectProblem(
      engine.updateCategory(b.id, name: 'PETS', icon: 'x', colorIndex: 0),
      CategoryProblem.duplicate,
    );
    await expectProblem(
      engine.updateCategory('custom:nope', name: 'A', icon: 'x', colorIndex: 0),
      CategoryProblem.unknown,
    );
  });

  test('the registry never gets a custom category', () {
    expect(registryCategory('custom:abc'), isNull);
    expect(registryCategory('food'), 'food');
  });

  group('delete', () {
    Future<int> spend(String label, String category) => engine.addManualExpense(
      amount: const Paise(10000),
      occurredAt: DateTime.utc(2026, 12, 1),
      label: label,
      category: category,
    );

    Future<String> categoryOf(int id) async =>
        (await engine.watchLedger().first)
            .firstWhere((e) => e.id == id)
            .category;

    test('moves payments, rules and a budget to Other by default', () async {
      final c = await make();
      final id = await spend('Vet', c.id);
      expect(await categoryOf(id), c.id);
      await engine.upsertRule('vet clinic', c.id);
      await engine.setBudget(category: c.id, monthlyPaise: 500000);
      final other = await spend('Misc', 'other');
      await engine.setCategory(other, c.id);
      expect(await categoryOf(other), c.id);
      await engine.deleteCategory(c.id);
      expect(await engine.customCategories(), isEmpty);
      expect(await categoryOf(id), 'other');
      expect(await categoryOf(other), 'other');
      expect((await engine.rules()).map((r) => r.category), ['other']);
      final budgets = await engine.budgets();
      expect(budgets.single.category, 'other');
      expect(budgets.single.monthlyLimit.value, 500000);
    });

    test('moves to a chosen category and keeps the target budget', () async {
      final c = await make();
      final id = await spend('Vet', c.id);
      await engine.setBudget(category: c.id, monthlyPaise: 500000);
      await engine.setBudget(category: 'food', monthlyPaise: 100000);
      await engine.deleteCategory(c.id, moveTo: ' FOOD ');
      expect(await categoryOf(id), 'food');
      expect((await engine.budgets()).single.monthlyLimit.value, 100000);
    });

    test('can move to another custom category', () async {
      final c = await make();
      final d = await make('Gym');
      final id = await spend('Vet', c.id);
      await engine.deleteCategory(c.id, moveTo: d.id);
      expect(await categoryOf(id), d.id);
    });

    test('moves a pattern answer', () async {
      final c = await make();
      final db = engine.database;
      await db
          .into(db.patternCandidates)
          .insert(
            PatternCandidatesCompanion.insert(
              id: 'p1',
              kind: 'regularPayee',
              category: Value(c.id),
              status: 'confirmed',
              evidence: 3,
              factsJson: '{}',
              updatedAt: DateTime.utc(2026, 12, 1),
            ),
          );
      await deleteCustomCategory(db, c.id);
      final row = await db.select(db.patternCandidates).getSingle();
      expect(row.category, 'other');
    });

    test('refuses an unknown category or target', () async {
      final c = await make();
      await expectProblem(
        engine.deleteCategory('custom:nope'),
        CategoryProblem.unknown,
      );
      await expectProblem(
        engine.deleteCategory(c.id, moveTo: c.id),
        CategoryProblem.unknown,
      );
      await expectProblem(
        engine.deleteCategory(c.id, moveTo: ' '),
        CategoryProblem.unknown,
      );
      await expectProblem(
        engine.deleteCategory(c.id, moveTo: 'custom:nope'),
        CategoryProblem.unknown,
      );
      await expectProblem(
        engine.deleteCategory(c.id, moveTo: 'food/cafe'),
        CategoryProblem.unknown,
      );
      expect(await engine.customCategories(), hasLength(1));
    });
  });

  test('wipe clears them', () async {
    await make();
    await engine.wipe();
    expect(await engine.customCategories(), isEmpty);
  });

  test('a new category sorts matching payees at once (#74)', () async {
    await engine.addManualExpense(
      amount: const Paise(5000),
      occurredAt: DateTime.utc(2026, 12, 7, 10),
      label: 'Rahul Pets',
      category: 'other',
    );
    // A hand-added entry carries the user's choice; a bank payee does not.
    await engine.ingest([
      IncomingSms(
        sender: 'AD-HDFCBK',
        body: RawText(
          'Rs 300.00 debited from A/c XX1234 on 05-12-26 to Sharma Pets. UPI '
          'Ref 400000000009',
        ),
        receivedAt: DateTime.utc(2026, 12, 7, 11),
      ),
    ]);
    final category = await make('Pets');
    final entry = (await engine.watchLedger().first).firstWhere(
      (e) => e.amount.value == 30000,
    );
    expect(entry.category, category.id);
  });
}
