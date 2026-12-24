# Brief: designing screens for the Fincy studio

You are a product designer who writes HTML. For every item id you are given, design **four real alternatives**. They appear in `../studio.html` next to a clickable phone. The owner picks one of each.

Fincy is a personal finance app for India. It reads bank SMS on the phone, works out payments, asks a few questions, and splits bills with friends. The owner loves the look of CRED and ElevenLabs and approved the look in `../home.html`. They reject: teal, dots, dot-matrix, orbs, orbit rings, glows.

## The look

- Paper and ink. Two themes: paper (cream, brown-black ink) and ink (near black). Never write a colour yourself: no hex, no rgb, no `white` or `black`. Use `var(--page) --ink --soft --faint --line --raised --press --danger --hot` and `ui.dye(category)`, which sets `--dye` (safe as text on the page), `--dye1` deep, `--dye2` bright, `--dye-ink` (text on `--dye`). On `--dye2` or bare silk, text is `#140a04`: that is the one hex allowed.
- Colour means a spending category. Do not decorate with it. Silk (`ui.ask`, `ui.silk`) is for things that ask, celebrate or lead a page: at most one or two on a screen.
- Large light numbers, tight tracking (`.num`, `.say`). Labels 15px or 13px. Nothing below 12px. No all-caps, no letter-spaced labels, no emoji, no numbers like 01/02, no gradient text, no coloured left edges, no shadows.
- Space and hairlines separate things. Do not put every block in a card. Vary rhythm: one thing leads, the rest is quiet.
- Everything lines up to the 20px page margin. Touch targets are at least 44px high.
- One `full` button in a view.

## The four directions

Keep this order for every item so the columns read as families. Each must differ in **structure**, not only in styling: another order, another focal point, another way to do the task.

1. **Wave**: the approved look. Open typography, hairlines, plenty of space, one inverted asking card at most.
2. **Silk**: a coloured silk panel or inverted card leads. Bigger, more emotional.
3. **Index**: dense and exact, like a printed ledger. Tables, ruled lines, small bars, everything visible at once.
4. **Stage**: one thing at a time. A huge focal point, centred or full height, details tucked away or swiped to.

Give each alternative its own plain name (one to three words: what it is, not "Wave" again) and a note of one short sentence saying what makes it different for the user.

## How to write an item

Read `kit.js` (all of `ui`), `kit.css`, `fixtures.js`, `../data.js`, `templates.js` and `screens/home.js` (the example) first. Then write only your own file in `screens/`.

```js
screen('milestones', {
  title: 'Milestones', group: 'Insights',      // group: the rail heading you were given
  from: 'profile',                              // the page Back goes to when opened directly
  // tab: 'Insights',                           // only for the four main tabs; draws the bottom bar
  alts: [
    { name: 'Ledger line', note: 'Done above, still to come below.',
      css: `.mark { height: 2px; }`,            // scoped to this alternative by nesting. No prefixes needed
      html: () => `${ui.top('Milestones')}…`,   // returns the page. Called at each draw
      mount(el, { go, open, close, back, say }) {} },  // optional, for behaviour the kit lacks
    …three more
  ],
});
sheet('filter-sheet', { title: 'Filter', group: 'Payments', over: 'transactions', alts: [...] });  // html is only the inside; the sheet, title and close button are drawn for you. alt.head replaces the title; alt.tall or item.tall makes it 90% high
```

- `define({id, kind: 'dialog'|'banner'|'os', ...})` exists too, but dialogs, banners, short notes and error pages come from `templates.js` and are **already covered by `basics.js`**. Do not define those. To open one use its id: see the list below.
- `alt.cls: 'full'` removes the page padding (then leave 54px at the top for the status bar). `alt.cls: 'fixed'` makes the page a non-scrolling flex column.
- `ui.foot(html)` pins buttons to the bottom. It must be a direct child of the page.
- Use kit pieces for every button, switch, segment, tab, chip, field, search, row, tile, section title, page header, meter, keypad, chart and calendar, so the owner's component picks reach your screen. Write your own markup only for what the kit does not have.
- Behaviour comes from attributes: `data-go="id"`, `data-open="id"`, `data-back`, `data-close`, `data-say="Saved"`, `data-act="hide|theme|paper|ink"`. `ui.btn`, `ui.row`, `ui.ib` and `ui.fact` take `{go, open, back, close, say}`. `ui.seg`/`ui.tabs` with `{label, show}` switch `ui.panel(name, html, first)`. `data-one="group"` makes chips exclusive.
- **Everything that looks tappable must do something real**: go to the right screen, open the right sheet, or change on the spot. Only use ids from the lists. Saving goes back or forward and says so.
- Data: use `PAYMENTS`, `spentRows`, `BY_CATEGORY`, `spentOn()`, `PEOPLE`, `GROUPS`, `SPLITS`, `BUDGETS`, `RECURRING`, `MONTHS`, `BANKS`. Totals on screen must be worked out from them or agree with them. Today is Wednesday 23 December 2026, 9:41.
- Money goes through `money()` or `ui.num()`, never typed, so that hiding amounts works.
- Top-level names in your file are global to all files. Prefix helpers with your file name (`splitsHead`).
- Short, plain words. A button says what it does ("Save split", not "Submit"). Sentence case. Use the app's own words where they are good: read the real screen in `mobile/lib/features/` and its strings in `mobile/lib/l10n/app_en.arb`, and cover what the real screen does. Leave out debug things.

Fits in 390 x 844 without sideways scrolling; also check 360 wide. Long names must not break a row.

## All ids you can link to

Pages and sheets: see `manifest.json`. Dialogs: `dlg-sign-out dlg-sign-out-all dlg-delete-account dlg-unlink-gmail dlg-delete-entry dlg-open-linked dlg-remove-budget dlg-delete-category dlg-remove-person dlg-leave-group dlg-delete-group dlg-delete-split dlg-delete-settlement dlg-statement-password dlg-alerts-sms dlg-alerts-access dlg-start-fresh dlg-forget-rule dlg-clear-inbox dlg-unlink-group dlg-contacts dlg-push`. Pages: `st-empty-home st-no-sms st-startup-error st-key-error st-offline st-unreachable st-not-found st-loading st-insights-error st-budgets-error st-splits-error st-patterns-error st-statement-scan st-statement-unreadable st-statement-nothing`. Premium gates open `paywall`.

## Check your work

`node --check screens/<file>.js`, then run the audit for your file only (under a minute; it may wait its turn, at most three run at once):

    node docs/design/mono/studio/audit.mjs <file>

It draws every alternative in both themes, fails on errors, missing ids, sideways overflow, small targets, tiny text and raw colours, and writes contact sheets to the folder it prints. **Open those images with Read and look at them.** Fix what looks crowded, empty, misaligned, clipped or the same as its neighbour. Then run it again with `--only id,id` for what you changed. Finish with one full run at 0 failures; a `WARN ... does nothing?` is fine only if your `mount` handles that button. A shared hidden browser is already running; do not start or stop servers or browsers you did not start. Do not commit, do not touch other files.

## Round two: options drawn from the owner's ideas (2026-12-23)

The owner picked an option for almost every item and wrote ideas for some. Each idea becomes **one more option at the end of that item's `alts`** (option 5, unless the item already has more). Never renumber, rename or reorder the existing ones: saved picks point at them.

- Start from the option the owner picked and keep what they liked about it. Add what they asked for so that it looks designed in, not bolted on. Finish the whole interaction: every state, empty results, long names, going back, undo.
- Mark it `fresh: true`. Name it by what is new (one to three words), with a one-sentence note.
- If the current option on another page would now contradict the idea (a wrong promise, a link to something removed), correct it there too.
- Scan to pay does not exist in the app. Fincy never sends or receives money: it only records.

Shared pieces in `../studio/more.js` (read it first), all behaving on their own once their HTML is on the page:

- `ui.keypad()` with `ui.amount()` on the same view is a calculator when the owner picks the "Calculator" pad: a side key opens ÷ × − +, the line above the amount shows every step with its `=`, and the `amount` event always carries the result in paise. Leave about 30px free above the amount for that line. Test with `'c-keypad': 5`.
- `ui.curve(points, {h, dye, slots, limit, on, ticks, area})`: smooth line chart. Tap, drag or arrow keys move a dotted line from point to point, with a label above. Sends `point` with the index.
- `ui.bars(values, on, {h})`: three new looks (options 5, 6, 7). Use it for every column chart so the pick applies.
- `ui.odo(63, 'n44', '%')` and `setOdo(el, 64)`: digits that roll.
- `swipeAnswer(card, {yes, no, keep})` and `ui.swipeHint('yes', 'later')`: right is yes, left is no, buttons do the same. Every swipe also needs a visible button that does the same.
- `payPicker(host, {rows, many, picked, kinds, hint, tall, sub, onPick, onChange})`: search, filters (date with a calendar, category, amount) and days, like All transactions.
- `ui.photo(url)`, `choosePhotos(done, many)`, `GROUP_PHOTOS` (`goa`, `flat`), class `onphoto` for words on a photo.
- `GROUP_SILK[id]` and `randomSilk()`: every group has its own silk; a new group gets a random one.
- `showPayments(label, rows)` (in `screens/payments.js`): opens All transactions with only these payments and a filter chip that clears it.
- In a function called `mount(el, ctx)`, el is the page. Elements you add later with `data-go`, `data-open`, `data-say` work at once; a canvas added later needs `Silk.soon()`; a `ui.curve` added later needs `wireCurve(el)`.
