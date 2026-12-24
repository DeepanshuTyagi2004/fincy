# Mono: a new look for Fincy

Local HTML, CSS and JS. No build step, no network. Nothing here is used by the app yet.

## Design studio: every screen, four options each

Open `studio.html` in a desktop browser. Left: every screen, dialog, banner, note, notification and component. Middle: the live options of the selected one, four or more. Right: a clickable phone. Picking an option changes the phone at once. Clicking around the phone moves the list with it.

- Keys: 1 to 4 pick, arrows move through the list.
- "Screen style" sets every screen you have not picked yet to one family: 1 open, 2 silk, 3 dense, 4 one thing at a time.
- Paper, ink, category colours, numbers, corners and components change every screen.
- Picks are kept in the browser. "Copy my choices" gives a text list to paste into a chat.

- **Components in action.** Picking a component takes the phone to a page that uses it and outlines it for a moment. The pages are listed at the end of `screens/parts.js`.
- **Mix and match** (on every item) builds a new option from parts of the others. On screens, dialogs and sheets: tap a part on the phone, then the part you want in any option. On components: choose where each part of the look comes from.
- **Add an idea** saves a description of an option you want. It waits beside the others until someone draws it.
- **Copy my choices** and **Paste choices** carry picks, mixes and ideas as text. Everything is also kept in the browser. Picks are matched by name first, so they survive reordering. A mix points at places inside an option, so changing that option's structure can break the mix.

- **New** lists only the options drawn from the owner's ideas. **Use all new** picks all of them at once; it can be undone.

To draw an idea, add another option with `fresh: true` to the end of the item's `alts` in its `screens/` file (never reorder options, saved picks depend on it), and add the idea's key to `studio/drawn.js`. The studio shows any number of options.

## Two pages beside the studio

- `studio/dates.js`: the one date picker (`pickDate`, `dateGrid`, `ui.dateChip`). Use it wherever a date is chosen.
- `cards.html`: four silk designs for the card that asks. The silk follows the month's spending; each card gets a random colour. In the studio they are options 5 to 8 of "The card that asks"; option 9, the one in use, deals all four at random.
- `graphs.html`: one December drawn eight ways, each with the screen it would fit.

Files: `studio/mix.js` (mixes, for the studio and the phone), `parts-css.js` (the looks of every component), `studio/kit.js` and `kit.css` (colours, parts, the silk), `more.js` (calculator, line chart, rolling digits, swipe to answer, payment picker, random colours), `templates.js` (dialog, banner, note and state families), `phone.js` (navigation), `screens/*.js` (the designs), `manifest.json` (every page), `BRIEF.md` (rules for adding a screen), `audit.mjs` (draws and checks every option; it needs a hidden Chrome on port 9477 and prints the command).

## The first prototype: Home only

Open `index.html`: wide screens show the black and the white theme side by side, phones open `home.html`. The owner approved this look on 2026-12-23.

## The rules of the look

- **Black and white carry the frame.** Pure black or pure white page here; the studio uses creamy paper instead of white. Ink text, hairlines. No cards around things that only inform, no glow, no dots, no orbs, no teal.
- **Silk elsewhere** takes the colour of its spending category. Screens that are not about spending (sign-in, privacy, splits, Premium, help) share one plain silk, brass by default. In code, write the category with a tilde (`'~Food'`) to get it. The studio offers four plain silks under "Silk away from spending".
- **Colour means a category** outside asking cards and groups, which get random colours. Each spending category has a pigment (`PIGMENT` in `data.js`). It shows when you pick a day on the wave, in the calendar bars and in the silk. Merchant logos keep their own colours.
- **The wave is the month.** One line per payment, longer for a bigger one (compressed scale). Drag across it: the big number becomes that day.
- **One inverted card asks.** Sorting, linked payments and balance gaps share one stack, on the opposite colour to the page. Its silk is very quiet and takes a random colour that stays with that payment (#227). Right is yes, left is later.
- **Type:** Geist, already in the app. Light (300) and tight for amounts and questions, medium (500) for labels.

## What differs from Home today

- The wave replaces the month calendar card (#117, #154). The calendar opens from the icon above the wave.
- Add and Split move to the + button; the row of buttons is gone (#154). Spent and Received are two words, not a swap button.
- Today's deck (#146) becomes a plain list by day. Just paid, linked suggestions and balance gaps become one stack.

## Not real

Sample data. Insights, Budgets, Splits, adding and splitting only show a note. Answering a linked or balance question does not change the totals.
