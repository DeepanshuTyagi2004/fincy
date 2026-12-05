# Design: always-available split entry and a better light theme

Date: 2026-12-05. Scope: the design prototype in `docs/design/fincy-theme/` (`prototype.html`, stills, `MOTION.md`, README). Not app code. Decisions: `DECISIONS.md` #41–#44.

## Why

- **Splits:** today a split can only start from Home's Split button, a transaction's "Split this", or the SMS card on the Splits tab, and it always means one bill with one group. The owner wants to start a split instantly from anywhere, into an existing group, a new group, or with people outside any group.
- **Light theme:** the owner found it washed out, flat (white glass on off-white), noisy (dark grey dots) and without an anchor. Dark theme is fine and stays as it is.

## Goals

1. From any tab, a split of a found payment takes **3 taps**: + → payment chip → Save.
2. The same flow covers: an existing group, creating a group on the spot, and one or more people with no group.
3. The flow starts from payments Fincy already found; typing an amount is the fallback.
4. Light theme: one strong anchor per screen, clear card depth, calm dots, while keeping the same layout and tokens structure as dark.

## Non-goals and anti-goals

- No change to the Splits tab layout.
- No change to the dark theme.
- No settle-up or payment flow (Fincy never moves money).
- Anti-goal: making manual amount entry the first thing the user sees.
- Anti-goal: asking for the contacts permission before the user opens the contacts list.

## Approaches considered

| Approach | Trade-off | Chosen |
|---|---|---|
| A. + opens a chooser (Split, Add expense, last payments as chips) | Every split 2–3 taps away; nav bar unchanged; one extra tap for Add expense | **Yes (#41)** |
| B. Dedicated Split button in the nav bar | One tap to start; busier nav; Budgets moves under More | No |
| C. Long-press + to split | Fast but undiscoverable | Dropped |

First step: recent found payments (chosen, #42) vs amount keypad first (makes manual entry the default). People: past people plus phone contacts (chosen, #43) vs past people plus typed phone number only. Light theme: bright glass with an ink hero (chosen, #44) vs all-light pale vs warmer and more colourful.

## The design

### 1. The + chooser

Tapping + (any tab): the scrim fades in, + turns into × (existing 45° turn), and above the nav two glass rows spring up from the button with the overshoot curve, 40 ms apart:

```
 ┌──────────────────────────────────┐
 │ Split a recent payment            │
 │ [BESCOM ₹3,240 · 4:05 PM]         │
 │ [rajesh.k ₹1,200 · 1:15 PM]       │
 │ [Swiggy ₹486 · 9:42 PM]           │
 └──────────────────────────────────┘
   ( ÷ Split )        ( + Add expense )
 [ Home  Insights  ( × )  Budgets  Splits ]
```

- Chips: the last 3 debits Fincy found, newest first. Tap a chip: split sheet opens at step 2 with that payment.
- Split: split sheet opens at step 1. Add expense: the existing Add expense sheet.
- Tap the scrim or ×: chooser folds back into + (reverse order, accelerate curve).

### 2. Split sheet (one sheet, three steps)

One bottom sheet whose height animates between steps. Step dots at the top; a back arrow on steps 2–3. Content slides sideways between steps (shared-axis: 30 px plus fade, 300 ms emphasized).

**Step 1, What are you splitting?** Payments found in the last 7 days (merchant, amount, time, and a hint like "Usually with Flat 302" when Fincy has seen a pattern). Below the list, a quieter row "Type an amount instead" opens the dot-matrix keypad (same as Add expense) with an optional note.

**Step 2, Split with whom?**

```
 Split ₹3,240 · BESCOM electricity
 [ Search name or phone number      ]
 Groups   (Flat 302 ✓) (Goa trip) (+ New group)
 People   (Rohan) (Priya) (Kabir) (Meera) (Dev)
 From contacts   [Allow contacts to find anyone]
 ───────────────────────────────────────────
 4 people · ₹810 each          [ Save split ]
 Adjust shares ›
```

- **Group:** tap a group card; its members are selected. If Fincy has seen the pattern, that group is preselected (this is what makes the 3-tap path work).
- **People, no group:** tap one or more people. They come from people the user split with before, plus phone contacts.
- **Contacts:** a Fincy card explains why ("Find anyone in your contacts. Fincy reads names and numbers only on this phone.") and only then the system permission prompt. Declined: the card becomes "Type a phone number". Allowed: contacts appear under search. People not on Fincy show "Not on Fincy yet · invite by SMS".
- **New group:** "+ New group" or, when 2+ people are picked without a group, a "Save as group" toggle with a name field appears inline. Saving the split also creates the group.
- The footer always shows the result ("4 people · ₹810 each") and **Save split**, so equal splits finish here. "Adjust shares" goes to step 3.

**Step 3, How to split** (optional): Equally / Exact / Percent segmented control; per-person rows; "Paid by" (You by default). Save split.

**Save:** the existing morph (button to circle, check draws), then the island confirmation ("Split saved · Rohan and Priya owe you ₹810"), sheet closes. The Splits tab totals count up to the new value.

### 3. Light theme

Token changes (light only; dark untouched):

| Token | Now | New |
|---|---|---|
| `bg` | `#F4F4F2` | `#EFEFEC` (a step darker so white cards lift) |
| `glass` (cards) | white 55% | white 82% with 1 px `rgba(0,0,0,.06)` border |
| card shadow | one soft shadow | `0 1px 2px rgba(17,17,19,.05), 0 10px 28px rgba(17,17,19,.07)` |
| `dm-on` (lit dots) | `#5C5C64` | `#A3A3AA` |
| `dm-off` | black 7% | black 5% |
| `ink` (new) | none | `#121214` panel colour, with dark-theme glass values inside it |

- **Ink panels:** the Home hero and the Split bill card become dark rounded panels (radius 32) holding the dark-theme fluted sculpture and a dark glass panel with light text. Light mode drops the full-width fluted art behind the Home header; the header sits on the light page.
- **Anchor rule:** at most one ink panel per screen.
- **Dots:** grey-lit dots are lighter; the selected or current item stays teal, so teal reads as the signal.
- **Bubbles, nav, sheets:** white with the new border and shadow; nav shadow slightly stronger.
- Contrast check after the change: all text pairs at least 4.5:1, including light text inside ink panels.

### 4. Deliverables

- `prototype.html`: chooser, split sheet (3 steps, contacts card, new group inline, non-group people), light theme changes.
- Stills: add `09-chooser`, `10-split-who` (and keep the existing 8) in both themes; boards updated.
- `MOTION.md`: chooser, step transition and height animation added to §3.
- README screen list updated.

## Left to the builder

- Exact sample data for payments, people and contacts (Indian names, believable amounts).
- Sheet heights per step, as long as content never clips and the footer stays visible.
- Search behaviour details in the prototype (a simple filter over the sample people is enough).
