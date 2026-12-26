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
| Boxes, opacity | `FincyColors.litCard` / `litSelected` (`LitStyle`), `LitTokens`, `Opacities` | Boxes are flat fills from these, never a literal. No glow, no backdrop blur. |
| Motion | `FincyDurations`, `FincyCurves`, `FincyStagger`, `FincyMotion` (`fincy_motion.dart`) | No ad-hoc durations or curves. |
| Icons | One icon set, sizes from tokens | No mixing icon families. |

### Mono: how to use it (#232)

Two themes, ink (dark: black page, white ink) and paper (light: cream page, brown-black ink). Source: `docs/design/mono`. **Colour only means a spending category, or the random colour of a group.** Asking cards, dialogs, notices, message bars and silk panels are black and brass (#238). No teal, orbs, rings, dot matrix, glows or dots as decoration. Logos keep their colours.

- **Colours** (`context.fincyColors`): `page`, `text` (the ink, also the fill of the primary control), `soft` (secondary text), `faint` (ticks and outlines, never text), `line`, `raised` (cards, sheets), `press` (tiles, pressed), `danger`; the brass asking card (dark in both themes) uses `ask`, `askInk`, `askSoft`, `askLine`. Old names (`bg`, `surface`, `text2`, `accent`, `txn.*`, …) still compile with the new values; prefer the new ones. `ink` is legacy near-black for scrims and shadows, not the text ink.
- **Category colour:** `context.fincyColors.category(pick)` gives `dye` (marks and text on the page), `onDye` (on a dye fill), `tint` (tile behind a dye icon), `deep`, `bright`. `Pigments.of(pick)` is the theme-free pair for silk. A user's category keeps its chosen slot.
- **Silk** (`widgets/silk.dart`): `Silk(pigment:, flowing:, strength:, ground:, cover:, child:)`. It fills its parent, or sits behind `child`; clip it to the card's corners outside. `flowing: true` is the silk of a card: one of seven flows, picked anew each time it appears (`SilkFlow.next`, never the last one again) and when the app was away, kept while on screen (#238). Without it, the plain silk of screens and tiles (`cover: true` for no fade). It follows `ambientMotionProvider` and holds still under reduced motion, covered or off screen. Do not raise `strength` above the values in `SilkTokens`: `theme_test.dart` checks the words over it.
- **Dealt colours** (`app/dealt.dart`) are for groups only (#239): `draw(avoid:, used:)` gives a colour to show, `keepAs('group:$id', dealt)` stores it when the group is made, and `ref.groupDealt('group:$id')` reads it. Do not derive a provider per key from the deck: it can rebuild during a build when its screen resumes (`test/app/dealt_resume_test.dart`).
- **Big titles** (poster and card headlines) are `PosterText` (`widgets/poster_text.dart`): text scale stops at `FrameTokens.posterMaxScale` and a word too long for its line shrinks instead of breaking.
- **A card in a category's colour** is `CoverCard` (dark ground, the category's silk, light words in both themes, #252), and only for one category or one payment (#246). It is a `SilkPanel` with a `pigment`; a plain one is black and brass.
- **Thin icons:** the tab icons are drawn in `features/shell/nav_glyph.dart`; `FincyIconButton` swaps the heavy Material icons for thinner ones (`thinIcon`), so pass the Material name.
- **PaperGrain** is already over the whole app (`app.dart`). Do not add it to a screen.
- **Radii:** `Radii.card` 28, `Radii.control` 24, `Radii.tile` 12.

- **Light and dark themes exist from day one**, both built from the same tokens. Every screen works in both.
- **Contrast:** text meets WCAG AA (4.5:1 for body text, 3:1 for large text and icons) in both themes.
- **Typeface:** one family, bundled with the app as an asset (no runtime font downloads: the app must work offline and send nothing it does not need to). Money uses tabular figures (`FontFeature.tabularFigures()`) so amounts line up.
- **Need a new value?** Add a token first, then use it. A value that exists only in one widget is a bug.
- **No magic numbers (owner rule).** In `lib/widgets/` and `lib/features/` the only raw numeric literals allowed are `0`, `1` and `double.infinity`. Every other number is a named token or a named constant. `test/app/no_raw_style_test.dart` enforces this (raw colours, `fontSize:`, durations, radii, sizes, insets).
- **Exception: `SafeArea` in `FincyBottomSheet`.** A modal route sits outside `FincyScaffold`, so the sheet applies the bottom inset itself (`SafeArea(top: false)`). No other widget places `SafeArea`.

## 3. Shared components

Reusable widgets live in `mobile/lib/widgets/`. Feature screens (`lib/features/`) compose them and do not restyle them or write a private copy. Read each file's doc comment.

| Job | Parts |
|---|---|
| Frame and headers | `FincyScaffold` (safe areas, background), `FincyScreenHeader`, `SectionHeader`, `DayHeading`, `FirstRunScaffold`, `FullScreenGate`, `StepNumeral` |
| Boxes and silk | `FincyCard`, `SilkPanel` (a full-width panel on silk), `Silk`, `CoverCard`, `LockedCard`, `FincyBanner`, `PaperGrain` |
| Controls | `FincyButton`, `FincyIconButton`, `FincyTabs` (headline words), `FincySegmented`, `FincyToggle`, `FincyChip`, `FincyCheck`, `FincySearchField`, `ListSearch` (over any list that can pass 8 entries, #243), `FincyBadge`, `ControlTap`, `GoogleMark` |
| Lists | `ListRow`, `FincyAppTile`, `SwipeAction`, `AmountText` |
| Asking | `AskingCard`, `AskingButton`, `AskingStack` (on `SwipeDeck`) |
| Amounts and dates | `AmountCalc`, `AmountPad`, `AmountReadout`, `showAmountCalculator`, `AmountField` (every typed amount); `showFincyDatePicker`, `showFincyDateRangePicker` (the only date pickers) |
| Numbers and graphs | `RollingNumber`, `ThreadMeter`, `SilkColumns`, `FincyMonthGrid`, `MonthWave`, `DragLineChart`, `ShareArc`, `ChartTap` (sizes and motion: `theme/number_tokens.dart`) |
| Sheets and states | `FincyBottomSheet`, `ConfirmDialog`, `LoadingState`, `EmptyState`, `ErrorState`, `ReadingState`, `FincyWave`, `ReadGlow`, `FincyRefresh`, `RefreshPill` |
| Choices that open | `DrawerWrap` (a `Wrap` whose items open a full-width drawer under their line) |
| Motion helpers | `Morph`, `MorphSize`, `Reveal`, `Entrance`, `DeckHeight`, `SizeSpring` |

- **Confirmations (#237):** `confirmDestructive(title:, goes:, stays:, note:, permanent:)` for every "are you sure": two short lines, what goes and what stays; `note` only for what they cannot say. The button is red (`FincyButtonKind.danger`) unless `permanent: false`, for things that can be made again.
- **A day's payments:** a heading over one day is `DayHeading` (`dayLabel` gives Today, Yesterday, else weekday and date, with the year when it is not this one). The rows under it pass `TransactionRow(underDay: true)` and show a time, not a date. A day's payments in the Calendar and the day sheet are `DayPayments` (`lib/features/calendar/day_payments.dart`).
- **Every box is a `FincyCard`** (`lib/widgets/fincy_card.dart`, #80): a flat raised fill with no outline or glow. `selected: true` is the chosen box (ink ring); `onTap` makes it one tap target; `flatBottom` squares the bottom corners. Never hand-build a `BoxDecoration` box for a card in a feature. Segmented controls use `FincySegmented`.
- **Swipe down always dismisses a bottom sheet** (#175): drag the handle or title, or pull down with the content at the top; past a third of the height or a fast fling it leaves, else it springs back. `FincyBottomSheet` does it for every sheet (`onDismiss`, else `FincySheetDismiss`, else pop; the popup's frame supplies its close).
- **One snackbar** (#140): every message goes through `showFincySnack(messenger, message, {actionLabel, onAction, duration, showClose})` (`lib/features/shell/fincy_snack.dart`), never `showSnackBar` or `SnackBar(` directly (a test fails if `SnackBar(` appears outside that file). It is an ink bar across the bottom edge, or resting on the nav bar on a tab, at most 3 lines, with an optional underlined action (48 dp target, Undo), for 4 s (6 s with an action). A new snack hides the one showing. A swipe sideways or down dismisses it. A pinned bottom bar is wrapped in `FincyBottomBar`, which rises above the snack (instant under reduced motion); never pad by the clearance in a screen. An answered question uses the island (`showFincyIsland`).
- **Fields and money:** do not set your own `OutlineInputBorder`; the theme's line field is the design. An amount is an `AmountField` in a form, or an `AmountReadout` over an `AmountPad` on its own page; never a `TextField` with the phone's keyboard (#244). Dates use the shared picker.
- **Text inside a box:** inner padding `FincyCard.inset` (20 across, 16 down); a number and its label share one left edge; row labels left, amounts right with tabular figures; icons vertically centred on their text.
- A new visual pattern used twice becomes a component.
- Components take semantic inputs (`AmountText(paise, kind: AmountKind.spend)`), not styling inputs.

## 4. Text, money and dates

- **One formatter for money** (`formatRupees` in `mobile/lib/app/format.dart`, #255): rupee sign, Indian grouping, whole rupees rounded half up (`₹1,00,000`). No amount shows a decimal point. It takes no option for paise, so a screen cannot show them. Add up in paise and format once, at the end. A small cell uses `formatRupeesCompact` (`₹1,234`, `₹123k`, `₹12L`). Only the amount pad and the "left" or "over" line of a split use `formatTypedRupees`, so what was typed is not hidden; a search by amount uses `amountSearchText`. Input is integer paise from the engine; never `double`.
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

One shared row, `TransactionRow` (`features/transaction/transaction_row.dart`), is used by Home Recent, the transactions list and search results. Mockup: `docs/design/home/transactions-colour-coded.html`. From `TextScaling.stackButtons` (1.25) its amount goes under the name, so the name keeps the row's width (#261).

**Type colours** are tokens in `FincyColors.txn` (`TxnColors`), one set per theme, each meeting 4.5:1 on the page and card surfaces. Under Mono they are ink and soft ink only, so the **type word and the sign carry the type**, never colour.

| Type | Tile | Amount |
|---|---|---|
| Spend | logo, brand-colour initial, or neutral initial | `−₹189` |
| Received | sender initials | `+₹600` |
| Self-transfer | swap icon | `↔ ₹6,000` |
| Card bill | card icon | `₹6,177` |
| Check this | question mark | `₹1,200` |
| Linked (clubbed group, #105) | link icon | `−₹100`, `+₹100` or `Settled · ₹0` |

**Linked payments (#105):** a clubbed group is one row (its anchor; `TxnKind.linked`, label "Linked · {n} payments", net amount in `linked`, "Settled · ₹0" when it nets to nothing) that opens `/linked/:id` (`LinkedGroupPage`). Its other payments never show in Home Recent, the transactions list or the calendar day list. A payment in a suggested group stays a normal row with a small **"Linked?"** chip that opens the same page.

**Linked cards (#116, #118):** **Deck card** (`LinkDeckCard`, the `/linked` list): a collapsed card with two thinner edges peeking below so it reads as a stack, with the person, the net and "net of N", one chip per payment (received with +, paid with −) and a chevron; the whole card is one button that opens the group page. **Insights** (`LinkSuggestionSection`): a sideways row of small deck cards, hidden when there is nothing to show. On Home a suggestion is one of the asking cards (§4e). **Group page** (`LinkedGroupPage`, widgets in `linked_group_widgets.dart`): the net large, Received and Paid cells, one row per payment (day, time, source tag, amount) and a sticky bottom bar. Suggestion: the row toggles a 48 dp checkbox; an unticked payment dims and its amount is struck through; net, totals and **Count N as one** follow the ticks; under 2 it reads "Pick 2 or more" and is disabled; **Keep separate** is the ghost, as wide as the other (#259). Clubbed group: rows open their payment, a close button takes one out (down to one takes the group apart), **Count separately** and **Add payment** sit in the bar.

**Dark or light brand tile:** a brand-coloured spend tile with luminance below `TxnTokens.darkBrandLuminance` (Apple, GitHub, Uber, Zara, Notion, Steam black), or above `TxnTokens.lightBrandLuminance` on the light theme, gets the same hairline outline as a neutral tile, so it does not vanish into the page.

**Row anatomy:** the tile, then the payee (`EntryDisplay.payeeLabelText`, never "Unknown payee") over the type word plus "· time or date", then the amount. Spend and received differ by type word and sign. The row is one tap target of at least 76 dp that grows with text size; the payee and type word truncate, the amount scales down.

**Original logo on a spend tile (#114):** a merchant with a file in `assets/merchants/logos/full/` (`bundledFullLogos`, `merchantFullLogoAsset`) shows its own full-colour logo, drawn untinted, and it wins over the one-colour mark below. The logo is a `TxnTokens.tileFullLogo` square fitted inside the circle (`BoxFit.contain`) on `FullLogo.bg` when the manifest sets one (white for a multicolour mark), else on the brand colour. An opaque square app icon (`bleed`) fills the whole circle (`ClipOval`). The ring rule below uses the tile colour actually drawn. A file that fails to load falls back to the initial. Logos are bundled (never fetched), at most 40 KB, SVG or PNG of at least 160 px; `tool/gen_full_logos.dart` refuses unsafe SVGs and records each source in `assets/merchants/LICENSE.md`.

**Tile fallback for a spend:** the merchant's bundled one-colour logo (`merchantLogoAsset`), an SVG glyph (`TxnTokens.tileLogo`, padded inside the tile) tinted with the same ink colour as the initial (`ColorFilter.mode(ink, BlendMode.srcIn)`) on the brand tile, never a fetched image; a file that fails to load falls back to the initial at once then its initial on `merchantColor` (white or near-black initial, whichever has more contrast) then its initial on a neutral colour from `TxnColors.neutralTiles`, chosen by `stableHash` (FNV-1a, never `String.hashCode`) of the payee so a payee keeps its colour. A name with no letter shows the type icon.

**Calendar** (`CalendarPage`, `/calendar`, #106): opened from the calendar button on Home and from Insights. A silk panel holds the month's name with its arrows, the month's spend and the busiest day (hidden when nothing was spent). Under it, `FincyMonthGrid`: each day with its amount and a bar in the colour of its biggest payment. Tap a day to list its payments below (`DayHeading` and `DayPayments`); the last button opens Compare: this month's usual comparison, or a past month against the one before it (#262; the paywall on Free; hidden when no payment is older than the month). Swipe or use the arrows to change month (back to 120 months, never past the current one). `/calendar?m=YYYY-MM&d=DD` opens a month and day; the current month opens with today chosen. A month past the Free cutoff shows `LockedCard` and no amounts. The first read shows the reading state; later reads keep the settled numbers (#115). Sizes from `CalendarTokens`.

**Charts are tappable (#106):** every data chart opens its most specific view, and a new chart must too. Habits heatmap cell: the transactions list for that weekday and two-hour band over the same three months; Trends bar: the calendar for that month; Compare day column: the calendar for that day; Compare card: the spend list for the period shown; Compare category row: that category's spend for the period; Habits salary-week column: spend in that week of the latest salary cycle; Save more meter: every payment behind the tips; Budgets meter and category row: this month's spend for that budget's category (overall: all spend); Insights totals: this month's calendar; payee strip bar: the calendar for that day. Use `ChartTap` (`widgets/chart_tap.dart`) for a chart drawn as one block: it resolves the tap to the nearest bar or cell from its position (`slotOf`), so a small mark needs no 48 dp target of its own, and gives a screen reader a button with a hint ("Opens the calendar" or "Opens these payments"). A chart made of separate columns wraps each in `Semantics(button: true)` and a `GestureDetector`. Links come from `Routes.calendarOf` and `Routes.transactionsFiltered` (`from`/`to` IST days, `category`, `weekday` 1-7, `band` 0-11, `spentOnly`). The list shows the slice as a chip with a close icon (48 dp) that clears it.

**Lists of payments (#133):** a card, tip or chart never shows its own payments page. It opens `/transactions` with the filter applied (`Routes.transactionsFiltered`; the payments behind a habit, pattern or Save more card go as `ids` with the card's `title`, shown on the removable chip), so the list has day groups, search and filters like See all.

**Top spends (Insights):** each row uses `TxnTile` (built from the `TopSpend`'s `merchantId`, `merchantColor` and payee, so the tile falls back exactly as above) and the spend amount in `txn.spend`. A tap opens the payment when there is one, else the transactions list.

## 4b. Your patterns (#96, #107, #109)

Shared by Insights, the patterns page and Your habits (`features/insights/pattern_rows.dart`); never copy a card into a screen. Sizes live in `PatternTokens`.

- **Section header (Insights only):** "Your patterns" with a "View all" text action on the same line, opening `Routes.insightsPatterns`.
- **`PatternAskCard`** (a pattern waiting for an answer): a `ListRow` (category tile, title, facts, chevron) over two buttons, "Yes, {category}" (or "Pick a category") and "Not this", with a line under the card. The row opens a sheet with the readouts (Count, Typical or Amount, Window, days), "See all N payments" and the same answers plus "Change category". The buttons stack at large text.
- **`PatternAutoRow`** (confirmed or turned off): title, facts, category and a switch. The switch (or the row) asks before turning off.
- **Habit cards** (`habitCardsOf`, #120): a large figure and the sentence that says what it counts; a tap opens the payments behind it.

## 4c. User categories (#111)

A user can make categories (`features/categories/category_editor.dart`): a name (24 characters, counter under the field, empty and duplicate names refused under the field), one of about 30 outlined Material icons (`kCategoryIcons`) and one of 8 colours (`CategoryPalette`, one list per theme, each 3:1 on the card surface; the category stores the slot, not the colour). The colour tints the icon wherever the category is shown with an icon (`categoryColor`); built-in categories keep the plain ink colour.

- **Where:** Settings > Categories (`CategoriesSection`: "Your categories" with edit and delete per row and a "New category" button, then the built-in ones, then the rules link) and a "New category" row or chip in every picker that assigns a category: the category sheet (transaction detail, patterns), Add expense, New budget (a free plan only gets the category, a budget per category is Premium) and the rules add and edit pickers. Filters and Compare list the user's categories but do not offer "New category".
- **Built-in ones (#222):** `kCategories` has 29 keys, in the same order as the engine's `categoryKeys` (`test/app/categories_test.dart`), each with its own icon; Other stays last.
- **Always use** `allCategories()`, `categoryLabel`, `categoryIcon` and `categoryColor`, never `kCategories` alone, so a user's category shows everywhere a built-in does.
- **Delete** asks where its payments go ("Move them to", default Other); its rules, pattern answers and budget move with them.
- **Layout:** the editor and the delete sheet are `FincyBottomSheet`s, wrap at 320 dp and grow at 200% text (`test/features/custom_categories_test.dart`).

### Subcategories (#224)

- **Picking (#254):** a category with subcategories has a small arrow. A tap opens `SubcategoryChips` ("Just {category}", each subcategory, "+ Add") in a `SubcategoryBox` right under the line the category is on, one category at a time; a category without any is picked at once. This holds for every picker, the notification popup (`PopupCategory`) included. Lay chips or tiles that can open out in a `DrawerWrap`; never put the subcategories after the whole list. Every "Yes" stays one tap. A sorted payment starts with its own category open and its subcategory chosen, so a tap never wipes it.
- **A choice is a pick** (`transport/auto`). `categoryLabel`, `categoryIcon` and `categoryColor` accept one, so pass `entry.pick`, not `entry.category`, wherever a payment is named or confirmed. Budgets, tips, patterns and comparisons are about the main category.
- **A deleted subcategory** reads as the plain category and counts as "Not set" (`shownSubcategory`).
- **Managing:** Settings > Categories, tap a category.

## 4d. Reads in progress: snapshot, wave and pull to refresh (#115)

- **Settled snapshot.** While messages are read, screens keep the last settled numbers; they change in one step when the read settles. A screen never gates a total on `settledProvider`: it shows the reading state (`ReadingState`, "Reading your messages") only when `firstReadProvider` is true (the first import, or an empty ledger), and a total provider awaits `untilSettled(ref)` before it reads the engine (ARCHITECTURE.md). Render such a provider with `whenKept` (`app/async_keep.dart`), never plain `when`: a provider that awaits `untilSettled` goes to loading again when it rebuilds during a read, and `when` would swap the content for a spinner; `whenKept` keeps the previous data and shows loading only when there is none (the first read).
- **Read progress.** `ReadGlow` (`lib/widgets/read_glow.dart`): a small wave (`FincyWave`) along the top edge of the app, over every tab and pushed page, while a read lasts longer than `ReadGlowTokens.showDelay`. It fills with progress when known, holds still under reduced motion and is announced once.
- **Pull to refresh.** Every scrollable top-level screen and main detail list (Home, Insights, Budgets, Splits, Transactions, the calendar page, Profile) wraps its scroll view in `FincyRefresh` (`lib/widgets/fincy_refresh.dart`: `RefreshIndicator` in `accent` on `surface2`) with `AlwaysScrollableScrollPhysics`, so a short page can still be pulled. `onRefresh` is `CatchUp.pull()` (Splits also reloads its server data first): it starts a catch-up at once, past the 15-minute gap, and the spinner ends when the read settles or after 10 s, while the glow carries on.

## 4e. Home and the asking stack (#135-#140, #200)

- **Home order:** header, notices (§4h), the **Spent** and **Received** headline tabs with the calendar button, the month's number (`HeroCard`, `RollingNumber`) with one line under it (comparison with last month, or what to review, then what is unsure), the month's wave (`MonthWave`), the asking stack, the newest payments by day (`RecentList`, with a link to `/today` while today has something open) and **All payments**. Picking a day on the wave shows that day's number, with "N payments on {day}" (opens the day sheet) and "Whole month". Home has no calendar card, Today section or Just paid section.
- **One stack** (`HomeAskStack`, `AskingStack` on `SwipeDeck`; list from `watchAsks`, `features/sorting/asks.dart`): payment questions, then linked-payment suggestions, then balance gaps. A card is a brass `AskingCard`: who and "N to answer" (opens `/just-paid`), the amount large with the question under it (`AskFigure`), one line of why, then the answers at one text size. Right is yes, left is later.
  - A payment: "Yes, {guess}", Change (the category sheet), Split. With no guess, "Pick a category" and Split, and a right swipe springs back with "Pick a category first". A tap on the card opens the payment's details (#236). Later snoozes the question in the engine.
  - A linked suggestion: Count 4 as one, Keep separate, See payments (#259).
  - A balance gap: Add it, Not now.
- **A guess is a question, never a fact.** Yes is the only thing that sorts. "Always for {payee}" is `upsertRule`, "Just this payment" is `setCategory`, both through `answerQuestion`; the island that follows carries **Undo** (`removeRule` or `clearCategory`). A category the user just created is kept.
- **Full view** (`/just-paid`, `JustPaidPage`): the same questions as a list of `AskRow`, in the order held when the page opened, so an answer never reshuffles it. "Later" moves a question to the end. `?from&to` limits it to a period (the month warning). Done state: "All caught up" and "Back to Home".
- **A payment's page (#247).** `SilkPage` holds `PaymentSilk` (back, More, payee, amount, date) still while its sheet slides over it; the page's `FincyScaffold` has `bleed: true` and no header, except while loading, on an error or when the payment is not found. The silk is `Pigments.groupGround` in the category's colour, brass while there is none, grey for a transfer, and dark in both themes. A spend has no minus there; the screen reader still says it. In the sheet, top to bottom: what Fincy asks (no category, unsure, left out of totals), up to four `RoundAction`s (the first filled), the category, the facts, the split, count and month rows. The round buttons are Split (or Spending on a transfer), Category, SMS and Note, and Link takes a free place. A round button's word is short, so give it a full `label` for screen readers. Everything they do not cover stays in More.
- **Split drawer (#248).** Its groups are `GroupCover` cards like the Splits page's, under the group's photo or its own dealt colour. Back, the title, the pencil and close are one row whose end icons touch the content's margins; under it each step's name starts where its own part of the line starts. The Payment step lists every payment `splittablePayments` allows, `splitPaymentPage` at a time (whole days only), with search and a date range over all of them. Under the search, everyone added before is one row of chips that slides sideways (a picked group's members wrap instead). "Choose from contacts" stands below it and opens the system contact picker, never a list of our own; backing out of it leaves the add-person sheet, where a number can be typed. There is no separate "Add person" here.
- **Category sheet by direction (#165).** A received payment's sheet lists only the income categories (`kIncomeCategories`, Fincy's guess first), has no scope switch (a note says Fincy remembers the payer), no "Your categories" pills and no New or Create row. A paid payment's sheet is unchanged. A sorted credit shows the pill like a spend and its row says the category. **Unsorted credits show Fincy's guess, unconfirmed (#173):** the row word is muted "{category}?" with a 48 dp check button (`row-confirm-guess`, "Confirm {category}", sets it for this payment, never opens the row); the transaction page shows a "Looks like {category}" pill with a compact "Yes" pill beside it. Both vanish once the category is set. With no guess the word and pill read "Other income", with no button. Spends never get either.
- **Category order and "Your categories" (#152).** Every full category picker lists categories in the order of the user's own use (`categoryOrderProvider`, engine `rankCategoriesByUse`), never a fixed order: the category sheet (transaction detail, Home More drawer, `showCategoryPicker`), the Full view back, the typed matches on the Home back, and the choice lists of Add expense, New budget and the rules sheets. In the sheet, Full view back and `showCategoryPicker` the user's own categories sit under the search field as a small "Your categories" label and ONE row of horizontally scrolling pills (`CustomCategoryPills`, 48 dp, selected like the rows), in the same order, and do not repeat in the list below. Typing hides the row and the results include matching customs. No custom category, no section. The Home back keeps its four chips (no pill row). In the single-list choosers (Add expense, New budget, rules) the user's own categories come first. Left in default order on purpose: the Transactions category filter and the Compare category filter (browsing, not choosing).
- **Split from a question** (`splitFromQuestion`) pushes `Routes.splitNew` with the amount, payee label and `txnId`; saving marks the payment handled.
- **Layout:** no overflow at 320 dp, 200% text and in both themes. On the asking card the payee is one line, the answers are one row, and the deck grows to fit its content, so no action is ever below the card's edge.
- **Hide amounts on Home** covers Home, its chooser, Today, Just paid and the category sheet opened from them; a tap on the masked block peeks. Open the sheet with a context below the mask scope.

## 4f. Today and payment popups (#143, #145, #146; spec `docs/superpowers/specs/2026-12-10-payment-alerts-design.md`)

- **`/today`** (`TodayPage`): a silk panel with the date, today's total and two bars, today against a usual day (the median of the month's earlier days). Then the unsorted payments as `AskRow`, then what is already sorted ("sorted by you" or "sorted by Fincy") with Change and Split and one **Looks right** button that marks them all seen (with Undo), then the other payments of the day. When nothing is open it shows a receipt: "All caught up", the day's lines and total, what is not counted, Back to Home and the calendar. It shows loading during the first read.
- **Same list everywhere:** `/today`, the notifications and the popup show the same payments and counts (`REVIEW_CHECKLIST.md` "Consistency across screens"). At IST midnight a payment leaves Today and joins the questions (`todayRolloverProvider`).
- **Popups (Android `PopupActivity`, iOS dialog):** a translucent scrim over a bounded card. Scrim tap, Back and the back arrow close without writing. Change shows `CompactCategoryBack` (an answer with a payee writes a rule, else sets the category); Split shows the split sheet above (10 s inline countdown, "Not now" ends the flow). A save shows a check for `FincyDurations.l` (none under reduced motion) and closes; a write failure shows "Could not save. Try again." and stays open. With the app lock on, the unlock prompt comes first and no payment data shows before it passes.
- **`SplitForm`:** (shared by the Split page and the popup; no header or scaffold of its own, so a popup host must give it a bounded height). In the popup its ticket wait is an inline 10 s countdown ("One moment"), and "Not now" there ends the flow (`onDone(cancelled)`). A limit shows "Go unlimited" and "Not now".
- **Split sheet (popup, #168):** `SplitForm(host: popup)` draws one `FincyBottomSheet` (its `pinned` footer stays below the scrolling part; the host caps it at `PopupTokens.maxHeightFraction`). Top to bottom: header "Split {amount} · {payee}" with the Today card's meta line under it, an edit button (the amount becomes a field, default the payment's amount; no note field, the note is the payee) and a close button (`onDone(cancelled)`); Groups and People chips and "Add someone not on Fincy"; the how row (`SplitHowRow`, "Paid by you · split equally"), which swaps the sheet content for `SplitHow` (back keeps the plan); pinned bottom: one line and "Save split" (line and button stack at big text). The line: equal "{n} people · {amount} each"; unequal with you paying "You get back {amount}"; someone else paid "You owe {amount}" or "You're not in this split"; the mismatch in error colour. No loader text: while the people load the chips are placeholders. Popup widgets live in `split_form_popup.dart` (`SplitPopupHeader`, `SplitPinnedBar`, `SplitHowRow`, which the page also uses).
- **Least amounts (#257):** a split under ₹1, or a share under ₹1 that someone would owe, shows a red line at once and cannot be saved. Pass any net the app adds up itself through `openPaise` (`split_math.dart`), so a few leftover paise never read as "₹0" owed.
- **Split page:** keeps the amount and note fields; the how row opens `SplitHow` in a `FincyBottomSheet` over the page (the old Equally/Custom control is gone; Custom is the Exact tab). A server `invalid_members` or `not_connected` answer refreshes the split data, shows "People changed. Check and save again." and writes nothing on the device.
- **Settings:** the "Payment alerts" switch shows on only when the stored flag is on and the OS notification permission is granted. Turning it on without permission stays off with a snackbar "Allow notifications in Settings" and an "Open settings" action.

## 4g. Month warning line (#154-#158; spec `docs/superpowers/specs/2026-12-10-month-warning-design.md`)

- **`UncategorisedLine`** (`features/sorting/`): one slim full-width line, "{n} payments left to categorise in {period}" (payments, not cards) with a **Categorise** action that opens `/just-paid?from&to`. On Compare, two months that are both over are counted and opened together ("… in Sep 2026 and Nov 2026", `from2&to2`), without the months between them; with the current month in the pair, only the other month counts. It is pinned under the screen header, so it never scrolls away. It shows only at a count above 0 and hides while loading, on error and at 0. At large text the action drops under the message. Its cross hides it on every screen until 12 am IST (#241, `uncategorisedHiddenProvider`). Screens: Calendar, Transactions (past ranges), Compare, Save more, Habits, Trends; not Home, Insights or Budgets.

## 4h. Home notices (#160)

`FincyBanner`s sit under the Home header, above the headline tabs, each inside `Reveal`: SMS permission off (Android, with data), the last catch-up failed, **Notification access off** (Android, Ready user, payment alerts on, access known to be off), split invites, and the "Owed to you" and "You owe" rows (#260; each only above zero; they open the splits overview; hidden while loading or on error). The notification nudge has a close button that hides it for 7 days from the time stored under `notif_nudge_dismissed_at` (`clockSourceProvider`, never `DateTime.now()`). "Allow" goes through the same disclosure as onboarding, then the system screen. The same need shows in Settings, with no close. State refreshes on resume (`NotificationAccess.recheck`).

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
- **Exact target before the move.** Never animate to a guess (a cap, a default) and then correct to a measured size. Measure first (the deck's next card is laid out behind the top one), or hold the current size (`DeckHeight(height: null)`) until the size is known, then move once. Before any size is known show nothing (`DeckHeight` keeps its box at 0) and show the first known size at once.
- **Extra room is its own motion.** Room that opens under content (the blocked-swipe hint row, `DeckHeight.footer`) moves on its own spring, so the content above keeps its size; never fold it into the content's height.
- **Layers for what does not change.** Anything next to a moving or resizing widget is its own layer (`RepaintBoundary`): `Entrance` items, `SwipeDeck` (a drag repaints only the deck), `FincyRefresh`'s page (a pull moves it). A per-frame value changes a transform or an opacity over a cached child, never a subtree's paint. Prefer `FadeTransition` (layer opacity) to a rebuilt `Opacity` for a fade driven by an `Animation`.
- **Nothing changes in one frame (#251).** Pages: `PageMorph` in the theme grows every page from the control touched last (`TapOrigin`), so a plain `GoRoute` or `MaterialPageRoute` needs nothing. Sheets: `FincyBottomSheet` glides to a new height; one that shows several contents gives `page:`, so a new one starts from its top. Content replaced by other content is a `Morph` with a key per state (never round a lazy list or an `Expanded`). Sections that come and go are a `Reveal`.

- **The amount stays above the pad.** A step that opens `AmountPad` brings the amount being typed into view with it (`SplitHow._showPad`).

- **Sections that appear or go.** A section that shows only while it has data (each notice banner, the linked row on Insights, the month warning line `UncategorisedLine`) is wrapped in `Reveal` (`lib/widgets/reveal.dart`): give it the content or null. It grows from 0 and closes to 0 on the same size spring (`FincySprings`, `springTo`) while the content fades, keeps the last content (no taps, focus or semantics) until it has closed, and shows and goes at once under reduced motion. Pass `loading: async.isLoading && !async.hasValue`: while nothing is known it holds what it shows (a month change never closes and reopens the warning line), and the first data after a first load shows at once (no grow-in on top of the screen's entrance). A host that keeps per-section state for a closed section (Home's hint room) resets it when the data empties. Never return `SizedBox.shrink()` for an empty section on a screen people watch change: the page below would jump in one frame.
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
- long text and a very large amount,
- both themes: ink (dark) and paper (light).

A test with a `ProviderScope` overrides `ambientMotionProvider` to false, or the silk keeps `pumpAndSettle` waiting. To look at a screen, `test/support/shoot.dart` renders it to a PNG (`FINCY_SHOTS=<folder> flutter test ...`); compare with its pick in `docs/design/mono/picks/` in both themes.

A test passes only if the screen renders with no layout overflow (`tester.takeException()` is null) and its key content is visible. No golden image tests.

A test in `mobile/test/app/no_raw_style_test.dart` checks that `lib/features/` and `lib/widgets/` contain no raw colours (`Color(0x`, `Colors.`, `Color.fromARGB`), no `fontSize:`, no raw numbers beyond 0, 1 and infinity (insets, durations, radii, sizes) outside `lib/app/theme/`, and no import of the removed orb, ring, dot, flip or flight parts.
