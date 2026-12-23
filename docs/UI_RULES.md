# Fincy — UI Rules

How the app's screens are built and styled. Read this before writing or reviewing any UI code in `mobile/lib/`. It adds to `CODING_RULES.md`; where they overlap, both apply.

## 1. Design language

Fincy has **its own design system built on Flutter's Material 3** (`DECISIONS.md` #35).

- **One Fincy look on Android and iPhone.** The same colours, type, spacing, shapes and components on both.
- **Platform behaviour stays native.** Back navigation (iOS swipe back, Android predictive back), scroll physics, text selection, date and time pickers, haptics and system bars behave the way each platform's users expect. Use Flutter's adaptive APIs (`.adaptive` constructors, `ThemeData.platform`-aware defaults) instead of hand-rolled platform checks.
- **The design system is followed from day one.** No screen ships with one-off styling "to fix later".

## 2. Design tokens: one source of truth

Every visual value comes from the theme. Tokens live in `mobile/lib/app/theme/`:

| Token | Where | Rule |
|---|---|---|
| Colours | `ColorScheme` plus a `FincyColors` `ThemeExtension` (`fincy_colors.dart`), pigments in `pigments.dart` | Widgets read `context.fincyColors`. Never `Color(0x…)` or `Colors.*` in features. |
| Typography | `TextTheme` roles, plus `FincyType.n74…n24`, `say48/34/26`, `heading`, `body`, `p`, `s`, `amount` | Widgets use a named style. Never `TextStyle(fontSize: …)` in features; adjust with `copyWith` only for weight or colour from tokens. |
| Spacing | `Space` constants on a 4-point scale, plus `Space.minTarget`, `buttonHeight` | Padding, gaps and margins use `Space.*`. No other numbers. |
| Radius, sizes | `Radii`, `Sizes` (icon, tile, stroke and max-width values) | Shapes and dimensions come from tokens or component themes, not per widget. |
| Boxes, opacity, fades | `FincyColors.litCard` / `litSelected` / `litButton` (`LitStyle`), `LitTokens`, `Opacities`, `HeroFade` | Boxes are flat fills from these, never a literal. No glow, no backdrop blur. |
| Motion | `FincyDurations`, `FincyCurves`, `FincyStagger`, `FincyMotion` (`fincy_motion.dart`) | No ad-hoc durations or curves. |
| Icons | One icon set, sizes from tokens | No mixing icon families. |

### Mono: how to use it (#232)

Two themes, ink (dark: black page, white ink) and paper (light: cream page, brown-black ink). Source: `docs/design/mono`. **Colour only means a spending category, or the random colour of an asking card or a group.** No teal, glows, orbs or dots. Logos keep their colours.

- **Colours** (`context.fincyColors`): `page`, `text` (the ink, also the fill of the primary control), `soft` (secondary text), `faint` (ticks and outlines, never text), `line`, `raised` (cards, sheets), `press` (tiles, pressed), `danger`; the inverted asking card uses `ask`, `askInk`, `askSoft`, `askLine`. Old names (`bg`, `surface`, `text2`, `accent`, `txn.*`, …) still compile with the new values; prefer the new ones. `ink` is legacy near-black for scrims and shadows, not the text ink.
- **Category colour:** `context.fincyColors.category(pick)` gives `dye` (marks and text on the page), `onDye` (on a dye fill), `tint` (tile behind a dye icon), `deep`, `bright`. `Pigments.of(pick)` is the theme-free pair for silk. A user's category keeps its chosen slot.
- **Silk** (`widgets/silk.dart`): `Silk(pigment:, flow:, heights:, cover:, child:)`. It fills its parent, or sits behind `child`; clip it to the card's corners outside. No pigment means the plain brass silk of screens not about spending. `flow: SilkFlow.plain` for screens and tiles (`cover: true` for no fade). The asking card uses a dealt flow and `heights: spendingHeights(dailyPaise)`: this month's daily spend up to today, the category's own when it has 8 or more payments, else all spending. It follows `ambientMotionProvider`, and stays still with no `ProviderScope`, under reduced motion, when covered and off screen.
- **Dealt colours** (`app/dealt.dart`): `ref.watch(dealtProvider('payment:$id'))` gives `.pigment` and `.flow` for an asking card, dealt at random and kept. A group: call `(await ref.read(dealDeckProvider.future)).of('group:$id', keep: true)` when it is made, and read `groupDealtProvider('group:$id')`.
- **PaperGrain** is already over the whole app (`app.dart`). Do not add it to a screen.
- **Radii:** `Radii.card` 28, `Radii.control` 24, `Radii.tile` 12.

- **Light and dark themes exist from day one**, both built from the same tokens. Every screen works in both.
- **Contrast:** text meets WCAG AA (4.5:1 for body text, 3:1 for large text and icons) in both themes.
- **Typeface:** one family, bundled with the app as an asset (no runtime font downloads: the app must work offline and send nothing it does not need to). Money uses tabular figures (`FontFeature.tabularFigures()`) so amounts line up.
- **Need a new value?** Add a token first, then use it. A value that exists only in one widget is a bug.
- **No magic numbers (owner rule).** In `lib/widgets/` and `lib/features/` the only raw numeric literals allowed are `0`, `1` and `double.infinity`. Every other number is a named token or a named constant. `test/app/no_raw_style_test.dart` enforces this (raw colours, `fontSize:`, durations, radii, sizes, insets).
- **Exception: `SafeArea` in `FincyBottomSheet`.** A modal route sits outside `FincyScaffold`, so the sheet applies the bottom inset itself (`SafeArea(top: false)`). No other widget places `SafeArea`.

## 3. Shared components

Reusable widgets live in `mobile/lib/widgets/`. Feature screens (`lib/features/`) compose them and do not restyle them.

Start with: `FincyScaffold` (safe areas, app bar, background), `AmountText` (money display), `FincyButton` variants, `ListRow`, `SectionHeader`, `EmptyState`, `ErrorState`, `LoadingState`, `FincyBottomSheet`.

- **Shared pieces for days and silk:** a heading over one day's payments is `DayHeading` (`lib/widgets/day_heading.dart`; `dayLabel` gives Today, Yesterday, else weekday and date, with the year when it is not this one). The rows under it pass `TransactionRow(underDay: true)` and show a time, not a date. A day's payments in the Calendar and the day sheet are `DayPayments` (`lib/features/calendar/day_payments.dart`). A full-width panel on silk is `SilkPanel` (`lib/widgets/silk_panel.dart`).
- **Every box is a `FincyCard`** (`lib/widgets/fincy_card.dart`, #80; `GlassPanel` is its old name): cards, list groups, chips, pills, round icon buttons, text fields, sheets and pinned action bars (`flatBottom`). `selected: true` is the selected or primary box (teal ring and glow); `onTap` makes it one tap target. Never hand-build a `BoxDecoration` box in a feature. Segmented controls use `FincySegmented`.
- **Swipe down always dismisses a bottom sheet** (#175): drag the handle or title, or pull down with the content at the top; past a third of the height or a fast fling it leaves, else it springs back. `FincyBottomSheet` does it for every sheet (`onDismiss`, else `FincySheetDismiss`, else pop; the popup's frame supplies its close).
- **One snackbar** (#140): every message goes through `showFincySnack(messenger, message, {actionLabel, onAction, duration, showClose})` (`lib/features/shell/fincy_snack.dart`), never `showSnackBar` or `SnackBar(` directly (a test fails if `SnackBar(` appears outside that file). It is a raised `FincyCard` (`raised: true`: `surface2` to `surface` gradient and a soft shadow), radius `Radii.small`, floating `ShellTokens.snackGap` (= the side margins) above the home indicator, or above the floating nav on a tab (`FincyScaffold` publishes the nav height in `FincySnackLift` and the snack pads by it; never add a per-screen lift), `bodyMedium` at most 3 lines, an optional accent action with a 48 dp target (Undo), 4 s (6 s with an action). The action hides the snackbar before it runs, and a new snack hides the one showing, so snacks never queue. A swipe sideways (either way) or down dismisses it. While it shows it publishes its height in `fincySnackClearance`; every pinned bottom bar (Full view pills, transaction and add-expense buttons, profile and linked bars, budget and paywall bars) is wrapped in `FincyBottomBar` (same file), which rises by it (animated, instant under reduced motion) so the snack never covers the buttons; never pad by the clearance in a screen.
- **Text inside a box:** inner padding `FincyCard.inset` (20 across, 16 down); a number and its label share one left edge; row labels left, amounts right with tabular figures; icons vertically centred on their text.

- **Numbers and graphs (Mono, `lib/widgets/`):** `AmountCalc`, `AmountPad`, `AmountReadout`, `showAmountCalculator` and `AmountCalculatorButton` (every typed amount); `showFincyDatePicker` and `showFincyDateRangePicker` (the only date pickers); `RollingNumber`, `ThreadMeter`, `SilkColumns`, `FincyMonthGrid`, `MonthWave`, `DragLineChart`, `ShareArc`; `AskingCard`, `AskingButton` and `AskingStack` (on `SwipeDeck`, tone `plain`). Sizes and motion: `theme/number_tokens.dart`.
- A new visual pattern used twice becomes a component.
- Components take semantic inputs (`AmountText(paise, kind: AmountKind.spend)`), not styling inputs.

## 4. Text, money and dates

- **One formatter for money** (`mobile/lib/app/format.dart`): rupee sign plus Indian grouping. Paise show only when they are not zero (`₹1,00,000`, `₹1,00,000.50`) and are never rounded, so a total reads the same on every screen. Compact figures on charts (`formatRupeesCompact`) are the exception. Input is integer paise from the engine; never `double`.
- **Spend and income are never shown by colour alone.** Pair colour with a sign or label (`−₹250`, `+₹1,000`, "Spent", "Received").
- **One formatter for dates and times**, shown in Indian Standard Time (the engine stores UTC).
- **All user-facing text goes through Flutter localisation** (`flutter gen-l10n`, ARB files), English only for now. No string literals in widgets. This keeps text consistent and makes Indian languages possible later.
- **Tone:** plain, short, specific. Same word for the same thing everywhere (one term per concept, e.g. always "Spent", never sometimes "Debited").

### Words that follow the data (2026-12-23)

- **A title, caption, hint, empty state or spoken label over a figure must follow every switch that changes the figure**: Spent or Received, the tab, the period, the platform. Pick it from the same value that picks the number, never a fixed string. Insights: "Month overview", "Spending overview", "Money received".
- Money in is "received", never "spent" or "expense". A payer is not a category.
- Every count uses an ICU plural. A date in another IST year shows its year. `manualBank` ("Manual") is a placeholder and is never shown as a bank.
- Net zero is "Settled up" only when no part is owed; else "Balances cancel out".
- Text sent to other people names the user, never "You".
- Copy never promises something that is not built, and never names a button or page that does not exist on that platform.

## 4a. Transaction rows and the month calendar (#101, #106)

One shared row, `TransactionRow` (`features/transaction/transaction_row.dart`), is used by Home Recent, the transactions list and search results. Mockup: `docs/design/home/transactions-colour-coded.html`.

**Type colours** are tokens in `FincyColors.txn` (`TxnColors`), one set per theme. Each is used as text on the page and card surfaces and meets 4.5:1 there in both themes (`test/features/transaction_row_test.dart` asserts it).

| Type | Token | Dark | Light | Tile | Amount |
|---|---|---|---|---|---|
| Spend | `spend` | `#E4E4E7` | `#27272A` | logo, brand-colour initial, or neutral initial | `−₹189` |
| Received | `received` | `#5CC8B2` | `#096557` | tinted, sender initials | `+₹600` |
| Self-transfer | `transfer` | `#9AA8FF` | `#4350BC` | tinted, swap icon | `↔ ₹6,000` |
| Card bill | `cardBill` | `#F2B866` | `#7F5200` | tinted, card icon | `₹6,177` |
| Check this | `check` | `#FF9F6B` | `#A8420C` | dashed ring, question mark | `₹1,200` |
| Linked (clubbed group, #105) | `linked` | `#FF6FB5` | `#B92A72` | tinted, link icon | `−₹100`, `+₹100` or `Settled · ₹0` |

**Linked payments (#105):** a clubbed group is one row (its anchor; `TxnKind.linked`, label "Linked · {n} payments", net amount in `linked`, "Settled · ₹0" when it nets to nothing) that opens `/linked/:id` (`LinkedGroupPage`). Its other payments never show in Home Recent, the transactions list or the calendar day list. A payment in a suggested group stays a normal row with a small **"Linked?"** chip (`linked` text and icon, a `FincyCard` pill of at least `Sizes.pillHeight`) that opens the same page.

**Linked cards (#116, #118; mockup `docs/design/linked/round-2.html`):** linked payments use the `txn.linked` silver (`#C9C9CF` dark, `#5F5F68` light). **Deck card** (`LinkDeckCard`, the `/linked` list): a collapsed card with two thinner edges peeking below so it reads as a stack: silver link tile, "Linked? · {date range}", the person, the net on the right with "net of N", one chip per payment (received in teal with +, paid in plain text with −) and a chevron; the whole card is one button that opens the group page. **Home and Insights** (`LinkSuggestionSection`): "Linked payments?" with "See all N", then a sideways-scrolling row of small deck cards (date range · count, person, net); a card opens its group page; the row hides when there is nothing to show; it sits under the Home calendar and on Insights directly below Top spends. **Group page** (`LinkedGroupPage`, widgets in `linked_group_widgets.dart`): hero (initials in a silver ring, person, the net large in silver, a caption "net received|paid · N payments · {dates}"), Received and Paid cells, "Payments in this group", one `LinkedPaymentRow` per payment (day, time, a source tag UPI/SMS/Email/Notification/Manual, amount) and a sticky bottom bar. Suggestion: the whole row toggles a 48 dp checkbox; an unticked payment dims and its amount is struck through; net, totals, caption and **Club N payments** follow the ticks; **Club** is disabled as "Pick 2 or more" under 2; Select all / Deselect all; **Keep separate** is the ghost. Clubbed group: rows open their payment, a close button takes one out (down to one unclubs), **Unclub** and **Add payment** sit in the bar.

**Dark or light brand tile:** a brand-coloured spend tile with luminance below `TxnTokens.darkBrandLuminance` (Apple, GitHub, Uber, Zara, Notion, Steam black), or above `TxnTokens.lightBrandLuminance` on the light theme, gets the same hairline ring as a neutral tile (`Border.all(color: colors.line, width: TxnTokens.ringWidth)`), so it does not vanish into the page.

**Row anatomy:** 54 dp round tile, 14 dp gap, then the payee (`EntryDisplay.payeeLabelText`, never "Unknown payee") over the type word in the type colour plus "· time or date", then the amount in the type colour. Spend and received differ by type word, sign and colour, never hue alone. The row is one tap target of at least 76 dp that grows with text size; the payee and type word truncate, the amount scales down.

**Original logo on a spend tile (#114):** a merchant with a file in `assets/merchants/logos/full/` (`bundledFullLogos`, `merchantFullLogoAsset`) shows its own full-colour logo, drawn untinted, and it wins over the one-colour mark below. The logo is a `TxnTokens.tileFullLogo` square fitted inside the circle (`BoxFit.contain`) on `FullLogo.bg` when the manifest sets one (white for a multicolour mark), else on the brand colour. An opaque square app icon (`bleed`) fills the whole circle (`ClipOval`). The ring rule below uses the tile colour actually drawn. A file that fails to load falls back to the initial. Logos are bundled (never fetched), at most 40 KB, SVG or PNG of at least 160 px; `tool/gen_full_logos.dart` refuses unsafe SVGs and records each source in `assets/merchants/LICENSE.md`.

**Tile fallback for a spend:** the merchant's bundled one-colour logo (`merchantLogoAsset`), an SVG glyph (`TxnTokens.tileLogo`, padded inside the tile) tinted with the same ink colour as the initial (`ColorFilter.mode(ink, BlendMode.srcIn)`) on the brand tile, never a fetched image; a file that fails to load falls back to the initial at once then its initial on `merchantColor` (white or near-black initial, whichever has more contrast) then its initial on a neutral colour from `TxnColors.neutralTiles`, chosen by `stableHash` (FNV-1a, never `String.hashCode`) of the payee so a payee keeps its colour. A name with no letter shows the type icon.

**Month calendar (Home card, #117, design M2):** `MonthCalendarCard` (`features/calendar/`) shows the month name and its spend, an M T W T F S S header, then one row per Monday-first week labelled with its date span ("1–6", "7–13"; a one-day week shows "1"), seven dots the size of a habits-heatmap dot (no dot outside the month), lit in the five habits heat levels (`heatLevelColors`, `heatLevel`), today ringed and days to come dimmed, and the week's total at the row end ("–" before the week starts; `CalendarTokens.weekLabelWidth`, `weekTotalWidth`). A "Busiest day" pill in the habits Peak style sits below and hides when nothing was spent. The whole card is one button that opens `/calendar` on this month. **Full-screen calendar:** `CalendarPage` fills the width with the same grid, each cell showing the date, a dot and a compact amount (`₹1.2k`) inside a `FittedBox(scaleDown)`, so 320 dp at 200% text scale never overflows. Swipe or use the arrows to change month (back to 120 months, never past the current one); tap a day to ring it and list its transactions below with `TransactionRow` ("No spending" when the day is empty); the current month opens with today chosen. `/calendar?m=YYYY-MM&d=DD` opens a month and day. Both show the settled snapshot during a read (#115) and the reading state during the first read (#95); the Home card also hides its figure while amounts are hidden. Colours come from `context.fincyColors`; sizes from `CalendarTokens`.

**Charts are tappable (#106):** every data chart opens its most specific view, and a new chart must too. Habits heatmap cell: the transactions list for that weekday and two-hour band over the same three months; Trends bar: the calendar for that month; Compare day column: the calendar for that day; Compare ring card: the spend list for the period shown; Compare category row: that category's spend for the period; Habits salary-week column: spend in that week of the latest salary cycle; Save more gauge: every payment behind the tips; Budgets gauge and category row (dot bar): this month's spend for that budget's category (overall: all spend); Insights totals: this month's calendar; payee strip bar: the calendar for that day. Use `ChartTap` (`widgets/chart_tap.dart`) for a chart drawn as one block: it resolves the tap to the nearest bar or cell from its position (`slotOf`), so a small mark needs no 48 dp target of its own, and gives a screen reader a button with a hint ("Opens the calendar" or "Opens these payments"). A chart made of separate columns wraps each in `Semantics(button: true)` and a `GestureDetector`. Links come from `Routes.calendarOf` and `Routes.transactionsFiltered` (`from`/`to` IST days, `category`, `weekday` 1-7, `band` 0-11, `spentOnly`). The list shows the slice as a chip with a close icon (48 dp) that clears it.

**Lists of payments (#133):** a card, tip or chart never shows its own payments page. It opens `/transactions` with the filter applied (`Routes.transactionsFiltered`; the payments behind a habit, pattern or Save more card go as `ids` with the card's `title`, shown on the removable chip), so the list has day groups, search and filters like See all.

**Top spends (Insights):** each row uses `TxnTile` (built from the `TopSpend`'s `merchantId`, `merchantColor` and payee, so the tile falls back exactly as above) and the spend amount in `txn.spend`. A tap opens the payment when there is one, else the transactions list.

## 4b. Your patterns cards (#96, #107, #109)

Design B3 (`docs/design/patterns/futuristic-options.html`, without the teal left edge). Shared by Insights, the patterns page and Your habits (`features/insights/pattern_rows.dart`); never copy a card into a screen. Sizes live in `PatternTokens`; colours come from `context.fincyColors`, so light theme works with no hard-coded hexes.

- **Section header (Insights only):** "Your patterns" with a "View all ›" text action (accent colour, `SectionHeader.actionColor`) on the same line, always shown, opening `Routes.insightsPatterns`. The patterns page has no link. There is no "View all" button under the list.
- **Card surface (`_PatternSurface`):** the lit card gradient (`litCard.top` to `bottom`), a 1 px `line` border, radius `PatternTokens.radius` (22; 16 for an auto row, `Radii.card` for a habit tile).
- **`PatternAskCard`** (a pattern waiting for an answer), inner padding 16. Row 1: a 40 dp lit tile (accent 12% fill, accent 35% border, category icon in accent) and a column with a grey uppercase 10 sp tag ("Detected · Goes to {category}", or "Detected · {kind}" with no category) over the title (`titleMedium`, 600). Under a hairline: three readouts (`patternReadouts`: Count, Typical or Amount, Window; 10 sp labels, 15 sp semibold tabular values). One amount (min equals max) shows "₹250", never "₹250-250". A recurring payment has no Window; a kind with no payment facts has no readouts. Bottom row: seven weekday dots with M T W T F S S under them (accent for `rule.weekdays`) on the left; on the right a 32 dp outlined circular ✕ (`pattern-not-this`) and a 32 dp outlined accent pill "✓ Yes" or "✓ Pick category" (`pattern-yes`), each inside a 48 dp touch target with a Semantics label. Yes with no category opens the picker; ✕ dismisses.
- **Large text** (from `TextScaling.stackButtons`) and 320 dp: the readouts become a wrapping flow and the bottom row wraps, so the buttons drop below the dots. No fixed heights, no overflow. Cards are separated by `Space.s12` (`PatternCardStack`).
- **`PatternAutoRow`** (confirmed or turned off): the same surface, compact: title, facts ("40 payments · 6-9pm"), a category pill and a `Switch`. The switch (or the row) asks before turning off; a turned-off row shows a "Turned off" pill and a disabled switch.
- **`HabitTile`**: the same surface with the figure as `DotDigits` in the accent (`patternFigure`: count, orders a week or the day part's share; a decimal point draws as "2.5") and the habit sentence under it; two to a row, one at large text.

## 4c. User categories (#111)

A user can make categories (`features/categories/category_editor.dart`): a name (24 characters, counter under the field, empty and duplicate names refused under the field), one of about 30 outlined Material icons (`kCategoryIcons`) and one of 8 colours (`CategoryPalette`, one list per theme, each 3:1 on the card surface; the category stores the slot, not the colour). The colour tints the icon wherever the category is shown with an icon (`categoryColor`); built-in categories keep the plain ink colour.

- **Where:** Settings > Categories (`CategoriesSection`: "Your categories" with edit and delete per row and a "New category" button, then the built-in ones, then the rules link) and a "New category" row or chip in every picker that assigns a category: the category sheet (transaction detail, patterns), Add expense, New budget (a free plan only gets the category, a budget per category is Premium) and the rules add and edit pickers. Filters and Compare list the user's categories but do not offer "New category".
- **Built-in ones (#222):** `kCategories` has 29 keys, in the same order as the engine's `categoryKeys` (`test/app/categories_test.dart`), each with its own icon; Other stays last.
- **Always use** `allCategories()`, `categoryLabel`, `categoryIcon` and `categoryColor`, never `kCategories` alone, so a user's category shows everywhere a built-in does.
- **Delete** asks where its payments go ("Move them to", default Other); its rules, pattern answers and budget move with them.
- **Layout:** the editor and the delete sheet are `FincyBottomSheet`s, wrap at 320 dp and grow at 200% text (`test/features/custom_categories_test.dart`).

### Subcategories (#224)

- **Picking:** in `CategoryRows` a category with subcategories opens `SubcategoryChips` in place, one category at a time: "Just {category}", each subcategory, "+ Add". One without is picked at once. The quick chips of a Home card and every "Yes" stay one tap; on a sorted payment the chip of its own category carries its subcategory, so a tap never wipes it.
- **A choice is a pick** (`transport/auto`). `categoryLabel`, `categoryIcon` and `categoryColor` accept one, so pass `entry.pick`, not `entry.category`, wherever a payment is named or confirmed. Budgets, tips, patterns and comparisons are about the main category.
- **A deleted subcategory** reads as the plain category and counts as "Not set" (`shownSubcategory`).
- **Managing:** Settings > Categories, tap a category.

## 4d. Reads in progress: snapshot, glow and pull to refresh (#115)

- **Settled snapshot.** While messages are read, screens keep the last settled numbers; they change in one step when the read settles. A screen never gates a total on `settledProvider`: it shows the reading state (`ReadingState`, "Reading your messages") only when `firstReadProvider` is true (the first import, or an empty ledger), and a total provider awaits `untilSettled(ref)` before it reads the engine (ARCHITECTURE.md). Render such a provider with `whenKept` (`app/async_keep.dart`), never plain `when`: a provider that awaits `untilSettled` goes to loading again when it rebuilds during a read, and `when` would swap the content for a spinner; `whenKept` keeps the previous data and shows loading only when there is none (the first read).
- **Progress glow.** `ReadGlow` (`lib/widgets/read_glow.dart`, sizes in `ReadGlowTokens`): a 2.5 dp line in `accent` with a blurred glow, just under the status bar, over every tab and pushed page (placed once in `FincyApp`'s builder; screens never add their own). It shows while any read runs (`readGoingProvider`) and only after `ReadGlowTokens.showDelay`, so a single message being classified does not flicker it. A known `progress` (0 to 1) draws a determinate line; without one a shimmer sweeps across. Reduced motion (or `ambientMotionProvider` off) draws a still line. It never takes touches. A screen reader hears "Updating" once, politely, each time it appears.
- **Pull to refresh.** Every scrollable top-level screen and main detail list (Home, Insights, Budgets, Splits, Transactions, the calendar page, Profile) wraps its scroll view in `FincyRefresh` (`lib/widgets/fincy_refresh.dart`: `RefreshIndicator` in `accent` on `surface2`) with `AlwaysScrollableScrollPhysics`, so a short page can still be pulled. `onRefresh` is `CatchUp.pull()` (Splits also reloads its server data first): it starts a catch-up at once, past the 15-minute gap, and the spinner ends when the read settles or after 10 s, while the glow carries on.

## 4e. Just paid cards and Full view (#135-#140, #200, spec `docs/superpowers/specs/2026-12-09-just-paid-cards-design.md`)

- **One question per payee.** Home's "Just paid" section (`JustPaidSection`, after the calendar and Today (#154), hidden when empty; it asks about this IST month and the one before it, #221) and Full view (`/just-paid`, `JustPaidPage`, `Routes.justPaid`) show the same `categoryQuestionsProvider` list. Order: newest to oldest by each payee's latest unsorted payment, then "Later" cards (#200, was #142).
- **Card** (`QuestionCard`): `TxnTile`, payee, bank, method and time, amount, then the guess block (category icon in a lit circle, "Fincy's guess · {reason}", "{Category}?") with two pills, **Change** (lit) and **Yes** (accent outline). 36 dp to look at, 48 dp to touch. No guess: "No guess yet", "What was it?" and one pill, "Pick a category". The guess is a question, never a fact: Yes is the only thing that sorts.
- **Swipe** (`SwipeDeck`): right = Yes, left = Later (back of the stack). The preview in the freed space shows the guessed category in the accent tone (`SwipeTone`, `rightLabelOf`, `rightIconOf`); with no guess, right springs back with "Pick a category first". Swiping is off while a card is flipped. No hint for a blocked Later, a turned card that has a guess, or while another card's pick waits (`blockedHint` returns null).
- **Change** flips the card (`FlipCard`, `lib/widgets/flip_card.dart`; a cross-fade under reduced motion). Home's cards keep both faces laid out (`keepHidden`), so the deck moves straight to the other face's height from the flip's first frame; a face turned away loses focus at the edge (by hand, through a stable `FocusScopeNode`: toggling `ExcludeFocus` or `TickerMode` would lay both faces' content out mid-turn), and the back shows fresh (no typed search) the next time, reset once nothing moves (or after `FincyDurations.l`). Home's decks have no empty row under the cards: the "Pick a category first" row opens under the card only while the hint shows (`SwipeDeck.onHintChanged`, `DeckHeight.footer`); Full view decks keep the row. Compact back on Home: search, four likely chips, "+ New category", "More" and the "Use for every {payee} payment" switch (hidden with no payee). Typing shows up to three matches and then "Create '{text}'", which replaces the New category row while typing and opens the editor with the name filled in (`showCategoryEditor(initialName:)`). More opens the category sheet (`showCategorySheet(guess:, always:)`, search through `matchCategories` and `hasExactCategory` in `category_search.dart`); the transaction detail page gets the same sheet. The scope (Always or Just this payment) is state of the screen, not of `QuestionCard`: the card takes `always` and `onScope`, so a right swipe answers with the scope currently chosen.
- **Answer.** "Always for {payee}" is `upsertRule`, "Just this payment" is `setCategory`; both through `answerQuestion`. The card flies right, a snackbar says what happened and carries **Undo** (`removeRule` or `clearCategory`); a category the user just created is kept.
- **Full view.** Top bar only: close button, a progress line (answered of the count when the page opened) and "{n} cards left" (cards, because one card can hold several payments). The deck is a snapshot taken on open, so answers never reshuffle it; "Later" moves a card to the end. The front shows the shared payment parts (`payment_detail_parts.dart`: `PaymentHero` (the row's own `TxnTile` at `Sizes.heroTile`, so the logo is the same as in the list), `DetailRow`, `PaymentDetailRows`, `ViewOriginalSms`, `PayeeMonth`, also used by the transaction detail page) with the guess block pinned at the bottom; the back is the full picker with every category. Done state: "All caught up" and "Back to Home".
- **Full view parts.** `JustPaidPage` (`just_paid_page.dart`) shows `FullQuestionCard` (front: shared payment parts and the guess block; the whole front scrolls at big text; `PayeeMonth` only when the payment has a payee) with `GuessBlock` and `AnswerPills` (`question_parts.dart`, also used by `QuestionCard`). Its back is `FullCategoryBack`: `CategorySearchField` and `CategoryRows` (`features/categories/category_picker.dart`, shared with the category sheet) plus the scope switch. A card whose payee gets sorted meanwhile (a rule can sort a same-name UPI payee too) leaves the snapshot and the count; "All caught up" counts payments (a whole payee for "Always", one for "Just this payment"). The screen-reader right action of a card with no guess flips it to its choices (`SwipeDeck.onBlockedAction`). On a flipped card (Home and Full view) the reader actions still act: Later sends the card back, Yes takes the guess, and with no guess the deck says "Pick a category first".
- **Tap to open.** A tap on a Home card's front (not the pills, not the back; a drag still swipes) pushes `Routes.justPaidOf(key)` = `/just-paid?q=<key>`: the normal Full view with that question first, the rest in their usual order and all counted. An unknown key (already sorted) opens the normal deck. The front tells a screen reader "Opens in Full view" (`justPaidOpenHint`).
- **Category sheet by direction (#165).** A received payment's sheet lists only the income categories (`kIncomeCategories`, Fincy's guess first), has no scope switch (a note says Fincy remembers the payer), no "Your categories" pills and no New or Create row. A paid payment's sheet is unchanged. A sorted credit shows the pill like a spend and its row says the category. **Unsorted credits show Fincy's guess, unconfirmed (#173):** the row word is muted "{category}?" with a 48 dp check button (`row-confirm-guess`, "Confirm {category}", sets it for this payment, never opens the row); the transaction page shows a "Looks like {category}" pill with a compact "Yes" pill beside it. Both vanish once the category is set. With no guess the word and pill read "Other income", with no button. Spends never get either.
- **Category order and "Your categories" (#152).** Every full category picker lists categories in the order of the user's own use (`categoryOrderProvider`, engine `rankCategoriesByUse`), never a fixed order: the category sheet (transaction detail, Home More drawer, `showCategoryPicker`), the Full view back, the typed matches on the Home back, and the choice lists of Add expense, New budget and the rules sheets. In the sheet, Full view back and `showCategoryPicker` the user's own categories sit under the search field as a small "Your categories" label and ONE row of horizontally scrolling pills (`CustomCategoryPills`, 48 dp, selected like the rows), in the same order, and do not repeat in the list below. Typing hides the row and the results include matching customs. No custom category, no section. The Home back keeps its four chips (no pill row). In the single-list choosers (Add expense, New budget, rules) the user's own categories come first. Left in default order on purpose: the Transactions category filter and the Compare category filter (browsing, not choosing).
- **Layout:** no overflow at 320 dp, 200% text and in both themes; the Full view card scrolls its upper part. Sizes come from tokens, not literals.

### Split this on Just paid cards (#147, 2026-12-10)

- `AnswerPills` has a third pill, **Split**. Compact (Home card): an icon-only pill (`call_split_rounded`, 48 dp target, semantics "Split this", key `pill-split`). Full view: a labelled "Split" pill, equal width with the others; at text scale 1.5 or more (`SortingTokens.bigText`) the large pills stack in a column. It also shows with no guess (Pick and Split). The Home front card is shorter than before: the compact pills sit in one right-aligned row (a missing `widthFactor` had made them 350 dp wide).
- Tapping it runs `splitFromQuestion(context, q)` (`answer_question.dart`): pushes `Routes.splitNew` with the amount, the payee label as note and `txnId`. The card is not answered, and saving the split marks the payment handled (`markHandled(txnId, split)`).

## 4f. Today's transactions and payment popups (#143, #145, #146; spec `docs/superpowers/specs/2026-12-10-payment-alerts-design.md`)

- **`SplitForm`:** (shared by the Split page and the popup; no header or scaffold of its own, so a popup host must give it a bounded height). In the popup its ticket wait is an inline 10 s countdown ("One moment"), and "Not now" there ends the flow (`onDone(cancelled)`). A limit shows "Go unlimited" and "Not now".
- **Split sheet (popup, #168):** `SplitForm(host: popup)` draws one `FincyBottomSheet` (its `pinned` footer stays below the scrolling part; the host caps it at `PopupTokens.maxHeightFraction`). Top to bottom: header "Split {amount} · {payee}" with the Today card's meta line under it, an edit button (the amount becomes a field, default the payment's amount; no note field, the note is the payee) and a close button (`onDone(cancelled)`); Groups and People chips and "Add someone not on Fincy"; the how row (`SplitHowRow`, "Paid by you · split equally"), which swaps the sheet content for `SplitHow` (back keeps the plan); pinned bottom: one line and "Save split" (line and button stack at big text). The line: equal "{n} people · {amount} each"; unequal with you paying "You get back {amount}"; someone else paid "You owe {amount}" or "You're not in this split"; the mismatch in error colour. No loader text: while the people load the chips are placeholders. Popup widgets live in `split_form_popup.dart` (`SplitPopupHeader`, `SplitPinnedBar`, `SplitHowRow`, which the page also uses).
- **Split page:** keeps the amount and note fields; the how row opens `SplitHow` in a `FincyBottomSheet` over the page (the old Equally/Custom control is gone; Custom is the Exact tab). A server `invalid_members` or `not_connected` answer refreshes the split data, shows "People changed. Check and save again." and writes nothing on the device.
- **Today's transactions (Home, #146):** `TodaySection` sits before Just paid. Header: "Today's transactions", the count and the total (masked with hidden amounts). Cards are the Just paid cards: guess and Yes, Change, Split, swipe left for Later (snooze), swipe right is blocked. A payment Fincy already sorted shows one title "{Category} · sorted by Fincy" (or "sorted by you" for a rule or manual category) with a "Looks right" pill and no guess tag. A tap on the "Full view" link opens `/today` at that payment. The section is hidden until the first read finishes and when there is nothing today. At IST midnight a card leaves Today and joins Just paid (`todayRolloverProvider`).
- **`/today` Full view:** same card and pills as Just paid Full view (shared `FullViewLink`, `DeckTopBar`), progress, a done state "All caught up" with the answered count, "Back to Home", Retry on a failed read. It shows loading during the first read.
- **Same list everywhere:** Home, `/today`, the notifications and the popup show the same payments and counts (`REVIEW_CHECKLIST.md` "Consistency across screens").
- **Popups (Android `PopupActivity`, iOS dialog):** a translucent scrim over a bounded card. Scrim tap, Back and the back arrow close without writing. Change shows `CompactCategoryBack` (an answer with a payee writes a rule, else sets the category); Split shows the split sheet above (10 s inline countdown, "Not now" ends the flow). A save shows a check for `FincyDurations.l` (none under reduced motion) and closes; a write failure shows "Could not save. Try again." and stays open. With the app lock on, the unlock prompt comes first and no payment data shows before it passes.
- **Settings:** the "Payment alerts" switch shows on only when the stored flag is on and the OS notification permission is granted. Turning it on without permission stays off with a snackbar "Allow notifications in Settings" and an "Open settings" action.

## 4g. Home order and the month warning line (#154-#158; spec `docs/superpowers/specs/2026-12-10-month-warning-design.md`)

- **Home order:** header, month total card, Add/Split row, month calendar, Today's transactions, Just paid, then links and Recent.
- **Month warning line** (`UncategorisedLine`, `features/sorting/`): one slim full-width line, "{n} payments left to categorise in {period}" (payments, not cards) with a **Categorise** action that opens `/just-paid?from&to` for that period. It is pinned under the screen header (outside the scroll view or a `PinnedHeaderSliver`), so it never scrolls away. It shows only at a count above 0, the same rule as Just paid (the count is the Just paid query for the period), and hides while loading, on error and at 0. At large text the action drops under the message. Screens: Calendar, Transactions (past ranges), Compare, Save more, Habits, Trends. Not on Insights or Budgets.
- **Full view for a period:** the normal Just paid deck, limited to the period, title names it, close returns to the opening screen.

## 4h. Home notices (#160)

Slim notices sit under the Home header, above the month total card, each a `_NoticeBanner` (icon, message, one secondary action button, optional close). In order: SMS permission off (Android, with data), the last catch-up failed, and **Notification access off** (Android, Ready user, payment alerts on, access known to be off; null access shows nothing). The last has a close button (tooltip "Hide for 7 days", 48 dp target) that hides it for 7 days from the time stored under `notif_nudge_dismissed_at` (the live clock (`clockSourceProvider`), never `DateTime.now()`); it then returns while access is still off. "Allow" goes through the same Notification access disclosure as onboarding (a dialog; copy pinned scroll, buttons pinned), then the system screen. The same need shows in Settings, with no close: the Payment alerts subtitle says "Notification access is needed for instant alerts" with Allow (with the SMS need too: SMS line first, access line second, each with its own Allow), and the Notification access row has an "Open Notification access" button in both states. State refreshes on resume (`NotificationAccess.recheck`).

## 5. Edge cases every screen handles

### Safe areas and system bars
- Content never sits under a notch, punch-hole camera, Dynamic Island, status bar, home indicator, or Android navigation bar (gesture or 3-button).
- The app draws edge to edge (Android 15+ enforces it). Backgrounds may extend under system bars; **text and touch targets stay inside the safe area**. `FincyScaffold` does this, so screens use it instead of placing `SafeArea` ad hoc.
- Bottom sheets, floating buttons and bottom bars add the bottom inset.
- Status and navigation bar icon colours follow the theme (light icons on dark backgrounds and vice versa).

### Keyboard
- Text fields scroll into view above the keyboard; the primary action stays reachable.
- The keyboard dismisses on scroll or tapping outside.
- Numeric fields use the numeric keyboard.

### Text size and display size
- Layouts work at system text scale up to **200%** (Android font size, iOS Dynamic Type including accessibility sizes): no clipped or overlapping text, no overflow stripes.
- No fixed heights around text. Rows grow with their content.
- Respect "display size" / zoom settings the same way.

### Screen sizes and orientation
- Works from **320 dp wide** (small phones) to large phones. On wide screens (tablets, foldables unfolded) content is centred with a maximum width (600 dp) rather than stretched.
- Does not break in landscape or Android split-screen; content scrolls rather than overflows.

### Content extremes
- Long merchant names and labels truncate with an ellipsis (or wrap where the design says), never overflow.
- Very large amounts (`₹99,99,99,999.99`) fit without clipping.
- Missing values (no merchant, no account) show a defined placeholder, never `null` or an empty gap.
- Lists use lazy builders and stay smooth from 0 to 10,000+ items.

### Motion that moves or resizes (2026-12-11)
Target: a 120 Hz phone (8 ms a frame). A widget test that pumps 16 ms frames must show each of these.
- **Springs for sizes that can change mid-move.** A height that follows content (a swipe deck's `DeckHeight`, a `Reveal`) moves on the critically damped size spring (`FincySprings` in `fincy_motion.dart`, through `springTo` in `lib/widgets/size_spring.dart`) on an unbounded controller. A new target starts from the current height **and speed** (`controller.velocity`), never from 0 or from rest. No front-loaded curve (`FincyCurves.emphasized`) from rest for a size: it covers half the change in the first frame. Rule of thumb: no frame covers more than a fifth of the change, the motion goes one way only, and it never passes its target unless a new target arrived.
- **Exact target before the move.** Never animate to a guess (a cap, a default) and then correct to a measured size. Measure first (`FlipCard(keepHidden: true)` lays the hidden face out offstage; the deck's next card is laid out behind the top one), or hold the current size (`DeckHeight(height: null)`) until the size is known, then move once. Before any size is known show nothing (`DeckHeight` keeps its box at 0) and show the first known size at once.
- **Extra room is its own motion.** Room that opens under content (the blocked-swipe hint row, `DeckHeight.footer`) moves on its own spring, so the content above keeps its size; never fold it into the content's height.
- **Layers for what does not change.** Anything next to a moving or resizing widget is its own layer (`RepaintBoundary`): `Entrance` items, `SwipeDeck` (a drag repaints only the deck), each `FlipCard` face (a turn moves the layer), `FincyRefresh`'s page (a pull moves it). A per-frame value changes a transform or an opacity over a cached child, never a subtree's paint. Prefer `FadeTransition` (layer opacity) to a rebuilt `Opacity` for a fade driven by an `Animation`.
- **Sections that appear or go.** A section that shows only while it has data (Home's Today and Just paid decks, the linked row, each notice banner, the month warning line `UncategorisedLine`) is wrapped in `Reveal` (`lib/widgets/reveal.dart`): give it the content or null. It grows from 0 and closes to 0 on the same size spring (`FincySprings`, `springTo`) while the content fades, keeps the last content (no taps, focus or semantics) until it has closed, and shows and goes at once under reduced motion. Pass `loading: async.isLoading && !async.hasValue`: while nothing is known it holds what it shows (a month change never closes and reopens the warning line), and the first data after a first load shows at once (no grow-in on top of the screen's entrance). A host that keeps per-section state for a closed section (Home's hint room) resets it when the data empties. Never return `SizedBox.shrink()` for an empty section on a screen people watch change: the page below would jump in one frame.
- **No per-frame builds or layouts of content.** Per-frame state lives in a `ValueNotifier` or controller read by `AnimatedBuilder` wrappers; the content is the cached `child`. Never `setState` per frame in a screen. Never wrap a widget that already animates its own size (a deck) in `AnimatedSize`: it would restart its curve every frame. `Reveal` lays its content out once and changes only the share that shows.

### States
Every screen that shows data has five designed states: **loading, empty, error, content, and permission missing** (SMS or notification access denied on Android, Shortcuts automation not set up on iOS). None is left blank.

### Accessibility
- Touch targets at least **48 × 48 dp**.
- Icons and amounts have screen-reader labels (e.g. "Spent 250 rupees at Swiggy").
- Information is never conveyed by colour alone.
- Animations respect "reduce motion" (`MediaQuery.disableAnimations`).

## 6. Tests

UI is tested with widget tests only, run on the development machine (`CODING_RULES.md` §4; no emulators or devices). For each screen or shared component, cover the edge cases above by overriding `MediaQuery` and the theme:

- notch and home-indicator padding (e.g. top 59, bottom 34) and Android gesture-bar insets,
- text scale 2.0,
- a 320 × 568 dp screen,
- dark theme,
- keyboard open (`viewInsets.bottom`),
- each data state (loading, empty, error, content, permission missing),
- long text and a very large amount.

A test passes only if the screen renders with no layout overflow (`tester.takeException()` is null) and its key content is visible. No golden image tests.

A test in `mobile/test/app/no_raw_style_test.dart` checks that `lib/features/` and `lib/widgets/` contain no raw colours (`Color(0x`, `Colors.`, `Color.fromARGB`), no `fontSize:`, no raw numbers beyond 0, 1 and infinity (insets, durations, radii, sizes) outside `lib/app/theme/`.
