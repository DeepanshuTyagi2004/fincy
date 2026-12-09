# Linked deck cards, group page, Home calendar and habit tiles

Date: 2026-12-09. Decisions #116 to #119. Mockups: `docs/design/linked/round-2.html` (approved: section 1, M2, K2).

## Why

The owner found the linked-payment cards too tall (every payment with a checkbox on the card), the pink net colour unpleasant, the Home month calendar too heavy, and only one habit tile on Insights.

## What changes

1. **Silver for linked payments (#116).** `TxnColors.linked` becomes `#C9C9CF` (dark) and `#5F5F68` (light). Every place that used the pink picks this up through the token.
2. **Deck card (#116).** On the Linked payments list, each suggestion is a collapsed card that looks like a small stack: link icon tile, "Linked? · {date range}", the person, the net on the right with "net of N", one chip per payment (received in teal with +, paid in plain text with −), and a chevron. No checkboxes and no buttons on the card. Tapping it opens the group page.
3. **Group page (#118).** `LinkedGroupPage` for a suggestion:
   - **Header:** avatar with initials in a silver ring, the person, the net (large, silver), and a caption: "net received/paid · N payments · {date range}".
   - **Totals:** two cells, Received and Paid.
   - **Payments:** "Payments in this group" with Select all or Deselect all. Each payment is a row with a checkbox, "Received from X" or "Paid to X", day, date and time, a source tag (UPI, SMS, Email or the channel the engine knows), and the amount.
   - **Live totals:** unticking a payment dims it, strikes through its amount, and updates the net, totals and button live.
   - **Bottom bar:** "Keep separate" and "Club N payments"; disabled as "Pick 2 or more" below 2.
   - **Clubbed group:** keeps its current behaviour (Unclub, edit members) in the same visual style.
4. **Home and Insights card (#118).** `LinkSuggestionSection` becomes a header row ("Linked payments?" and "See all N"), then a horizontal, swipeable row of small deck cards: date range and count, person, net. Tapping a card opens its group page; "See all" opens the list. Hidden when there are no suggestions.
5. **Home calendar (#117).** `MonthCalendarCard` becomes design M2:
   - **Header:** month name and month total.
   - **Grid:** a header row M T W T F S S, then one row per week of the month labelled with its date span ("1–6", "7–13"). Each row has seven dots the size of the Your habits heatmap (no dot before the 1st or after the last day), lit by spend level, today ringed and future days dimmed, and the week's total at the end ("–" for weeks not started).
   - **Below:** a "Busiest day: {weekday d Mon} · {amount}" pill, hidden when nothing was spent.
   - **Tap:** still opens the full calendar.
   - **Masking:** amounts respect amount masking.
   - **Full-screen calendar:** unchanged.
6. **Habit tiles (#119).** `PatternsSection` on Insights caps questions and automatic rows at 5 as now, and habit tiles separately at 4. View all shows everything.

## Not changing

The engine and its data, the full-screen calendar page, the clubbed-transaction tile apart from its colour, and the sorting of suggestions.
