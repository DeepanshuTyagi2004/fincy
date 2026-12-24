import 'package:flutter/material.dart';

import '../categories.dart';
import '../payee_tile.dart';
import 'category_tokens.dart';

/// The two silk colours of a category (docs/design/mono, `Ember`).
@immutable
class Pigment {
  const Pigment(this.deep, this.bright);

  final Color deep;
  final Color bright;

  /// The colour ready to paint on [page] in [brightness].
  CategoryTones tones(Brightness brightness, Color page) {
    final paper = brightness == Brightness.light;
    final dye = paper ? deep : bright;
    return CategoryTones(
      deep: deep,
      bright: bright,
      dye: dye,
      tint: Color.lerp(page, dye, Pigments.tintShare)!,
      onDye: paper ? Pigments.onDeep : Pigments.onBright,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Pigment && other.deep == deep && other.bright == bright;

  @override
  int get hashCode => Object.hash(deep, bright);
}

/// A [Pigment] on one theme: three tones ([dye], [deep] or [bright], and the
/// pale [tint]) and the ink that reads on the dye.
@immutable
class CategoryTones {
  const CategoryTones({
    required this.deep,
    required this.bright,
    required this.dye,
    required this.tint,
    required this.onDye,
  });

  final Color deep;
  final Color bright;

  /// Reads on the page: [deep] on paper, [bright] on ink. For bars, icons and
  /// filled marks.
  final Color dye;

  /// A tile behind a [dye] icon: a little [dye] over the page.
  final Color tint;

  /// Text or an icon on a [dye] fill.
  final Color onDye;
}

/// One pigment per category. Ten come from the design (`PIGMENTS` "Ember" in
/// `studio/kit.js`); the app's other categories get their own. No teal.
abstract final class Pigments {
  static const double tintShare = .2;
  static const Color onDeep = Color(0xFFFFFFFF);
  static const Color onBright = Color(0xFF140A04);

  /// The silk of screens that are not about spending ("Brass").
  static const Pigment plain = Pigment(Color(0xFF7A5A2C), Color(0xFFD9BD8C));

  /// The silk of the black and brass cards, dialogs and banners.
  static const Pigment brass = Pigment(Color(0xFF6B4F25), Color(0xFFE6C88F));

  /// The words on those cards, in both themes (`FincyColors.askInk`).
  static const Color onBrass = Color(0xFFFBF3E3);

  /// The words on a `CoverCard` of [pigment]: a plain one is black and brass.
  static Color onCover(Pigment pigment) =>
      pigment == plain ? onBrass : onBright;

  /// A group's card: near black, with a little of its colour in it.
  static Color groupGround(Pigment pigment) =>
      Color.lerp(const Color(0xFF0C0907), pigment.deep, .16)!;

  static const Pigment _food = Pigment(Color(0xFFC92A06), Color(0xFFFF9A5C));
  static const Pigment _groceries = Pigment(
    Color(0xFFB84300),
    Color(0xFFFFB02E),
  );
  static const Pigment _transport = Pigment(
    Color(0xFF1F3DFF),
    Color(0xFF8FB4FF),
  );
  static const Pigment _shopping = Pigment(
    Color(0xFFC70F49),
    Color(0xFFFF8FB0),
  );
  static const Pigment _bills = Pigment(Color(0xFF8A5A00), Color(0xFFFFD45E));
  static const Pigment _rent = Pigment(Color(0xFF8C1420), Color(0xFFF0606A));
  static const Pigment _health = Pigment(Color(0xFFB0144F), Color(0xFFFFA1A1));
  static const Pigment _entertainment = Pigment(
    Color(0xFF8E14BB),
    Color(0xFFF29BFF),
  );
  static const Pigment _subscriptions = Pigment(
    Color(0xFF5B21E6),
    Color(0xFFB79BFF),
  );
  static const Pigment _personal = Pigment(
    Color(0xFF3D3BD1),
    Color(0xFFC7A6FF),
  );
  static const Pigment _travel = Pigment(Color(0xFF0B5FB0), Color(0xFF74C0FF));
  static const Pigment _investments = Pigment(
    Color(0xFF3F6B00),
    Color(0xFFB5D95A),
  );
  static const Pigment _insurance = Pigment(
    Color(0xFF285A8F),
    Color(0xFF8FC0EE),
  );
  static const Pigment _gifts = Pigment(Color(0xFFA81873), Color(0xFFFF87D0));
  static const Pigment _cash = Pigment(Color(0xFF2F6A35), Color(0xFF93D19A));

  /// Built-in spend and income keys, as the engine stores them.
  static const Map<String, Pigment> builtIn = {
    'food': _food,
    'groceries': _groceries,
    'transport': _transport,
    'fuel': Pigment(Color(0xFF7A4A1E), Color(0xFFE0A86A)),
    'shopping': _shopping,
    'rent': _rent,
    'utilities': _bills,
    'subscriptions': _subscriptions,
    'entertainment': _entertainment,
    'travel': _travel,
    'personal_transfer': _personal,
    'health': _health,
    'investments': _investments,
    'phone_internet': Pigment(Color(0xFF2A4A9C), Color(0xFFA9BBF0)),
    'education': Pigment(Color(0xFF5A3FA8), Color(0xFFC3AEFC)),
    'personal_care': Pigment(Color(0xFFA3246B), Color(0xFFFF9FD0)),
    'fitness': Pigment(Color(0xFF46721A), Color(0xFFA6E06A)),
    'home_care': Pigment(Color(0xFF6E5F0F), Color(0xFFD8C562)),
    'household_help': Pigment(Color(0xFF8A3D5C), Color(0xFFE5A3C0)),
    'vehicle': Pigment(Color(0xFF3E5272), Color(0xFFA8BCDC)),
    'kids': Pigment(Color(0xFF7C2FB0), Color(0xFFD7A0FF)),
    'pets': Pigment(Color(0xFF7B4B34), Color(0xFFD9A189)),
    'gifts': _gifts,
    'donations': Pigment(Color(0xFF9A2B2B), Color(0xFFFF9C8F)),
    'insurance': _insurance,
    'loan_emi': Pigment(Color(0xFF6A2A6E), Color(0xFFD193D6)),
    'taxes_fees': Pigment(Color(0xFF5F5640), Color(0xFFC9BD9C)),
    'cash': _cash,
    'other': Pigment(Color(0xFF5C5750), Color(0xFFC9C3B8)),
    'salary': _investments,
    'refund': _travel,
    'interest': _insurance,
    'cashback': _gifts,
    'investment_returns': _investments,
    'from_people': _personal,
    'other_income': _cash,
  };

  /// The pigments a user's own category can have, by the colour slot it
  /// stores (`CategoryPalette`).
  static const List<Pigment> custom = [
    _food,
    _bills,
    _transport,
    _groceries,
    _shopping,
    _travel,
    _investments,
    _entertainment,
  ];

  static const int customSlots = CategoryPalette.length;

  /// The pigment of a category key or a pick with a subcategory. A user's own
  /// category has the colour chosen for it; an unknown one gets a colour
  /// derived from its key, so it never changes by itself.
  static Pigment of(String pick) {
    final category = pick.split('/').first;
    final slot = CustomCategories.of(category)?.colorIndex;
    return builtIn[category] ??
        custom[(slot ?? stableHash(category)) % custom.length];
  }
}
