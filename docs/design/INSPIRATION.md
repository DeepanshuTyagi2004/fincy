# Design inspiration: dark and light themes

Reference shots from Dribbble, collected on 2026-12-05 to help choose Fincy's brand colour, typeface and screen patterns (`UI_RULES.md` §2, STATUS "Waiting on owner").

## Where the images are

The images are third-party, copyrighted work. This repo is public, so they are **not committed**. They live in `docs/design/inspiration/{dark,light}/`, which is git-ignored. Each file name ends with the Dribbble shot ID, and the tables below link every shot, so the set can be rebuilt on another machine.

Do not copy these designs. Use them for direction (layout patterns, density, colour mood) and build Fincy's own design on its tokens.

## How they were picked

- Source: Dribbble search ("finance app dark mode", "finance app light mode", "expense tracker app", "budget app", "fintech app", "banking app ui", "personal finance app", "money management app", "finance app dark and light"), about 300 shots.
- Kept: shots from about 2025 onward (shot ID 25.5M and up), ranked by likes, then reviewed visually.
- Dropped: crypto and trading, web dashboards, marketing renders with no usable screens.
- Bias: screens Fincy needs (balance and month summary, transaction list, category breakdown, budgets, insights, add expense, split the bill).

## Dark theme

| File | Shot | Designer | Why it is here |
|---|---|---|---|
| `dark/01-shakuro-banking` | [Finance Mobile Banking App UI Design](https://dribbble.com/shots/26139144) | Shakuro | Calm near-black UI, clear day-grouped transaction list, minimal detail screen |
| `dark/02-tino-fintech` | [Fintech mobile app](https://dribbble.com/shots/25962506) | Tino | Has a **split the bill** screen, savings progress, teal accent on dark |
| `dark/03-ayesha-riaz-finance` | [Finance Mobile App Design](https://dribbble.com/shots/26264024) | Ayesha Riaz | Overview and statistics with General / Expenses / Income tabs, single teal accent |
| `dark/04-conceptzilla-lime-analytics` | [Mobile Banking App](https://dribbble.com/shots/25775903) | Conceptzilla | Bold lime-on-black analytics, category share list with percentages |
| `dark/05-payro-dark` | [Payro - Personal Finance App, Dark Mode](https://dribbble.com/shots/27624196) | see shot | Radial category chart, activity feed, goals rings, insights; very close to Fincy's scope |
| `dark/06-sikka-dark` | [Sikka - Personal Finance App, Dark Mode](https://dribbble.com/shots/27632406) | see shot | Dark pair of `light/08`; category budget bars, numpad add-expense, orange accent |
| `dark/07-personal-finance-purple` | [Personal Finance & Digital Banking App](https://dribbble.com/shots/27900733) | see shot | Purple gradient dark, income vs expense summary, area chart |
| `dark/08-agilie-banking-dark` | [Banking App](https://dribbble.com/shots/27534938) | Agilie Team | Dark pair of `light/11`; strict monochrome, spending bars, transaction detail |
| `dark/09-odama-ai-finance` | [Fincy - AI Finance Mobile App](https://dribbble.com/shots/27277816) | Odama | Navy dark, statistics with stacked category bar. **Note: this concept uses the name "Fincy"** |
| `dark/10-design-monks-banking` | [Banking App UI](https://dribbble.com/shots/26402889) | Design Monks LLC | Deep green dark with lime card, quick actions grid |
| `dark/11-paynova-green` | [Paynova - Finance Mobile App](https://dribbble.com/shots/27579051) | Murad Hossain | Olive-green dark, AI companion framing, spend chart with lime highlight |
| `dark/12-nexux-personal-finance` | [Personal Finance App](https://dribbble.com/shots/27784323) | Nexux Lab | Monochrome dark, spending overview with category donut segments |

## Light theme

| File | Shot | Designer | Why it is here |
|---|---|---|---|
| `light/01-tino-gamified` | [Gamified Finance App](https://dribbble.com/shots/26427219) | Tino | Playful: savings levels, badges, AI forecast, spending analysis by category |
| `light/02-tino-personal-finance` | [Personal Finance App](https://dribbble.com/shots/26634046) | Tino | Warm off-white, statistics with income / outcome, savings goals |
| `light/03-ai-insights` | [Fintech Mobile App — Finance & AI Insights](https://dribbble.com/shots/27652166) | see shot | Soft grey-blue, income / expense cards, AI insight card, history list |
| `light/04-taras-migulko-fintech` | [Fintech app](https://dribbble.com/shots/27803580) | Taras Migulko | Very minimal monochrome, money health score, large numpad send screen |
| `light/05-mostahid-expense-tracker` | [Expense Tracker App](https://dribbble.com/shots/27020063) | MD Mostahid | Purple header, expenses report donut, budgets and goals list |
| `light/06-ascii-ai-finance` | [Personal AI Finance Mobile App UI](https://dribbble.com/shots/27744860) | ASCII STUDIO | Lavender light, analytics with spending breakdown ring and category list |
| `light/07-mostahid-finance-management` | [Finance Management Mobile App](https://dribbble.com/shots/25528955) | MD Mostahid | Pink pastel, budget per category, income vs expense charts |
| `light/08-sikka-light` | [Sikka – Fintech Mobile App](https://dribbble.com/shots/27610510) | Suhayel Ahmed Nasim | Light pair of `dark/06`; activity list, category budgets, add expense |
| `light/09-lazyinterface-budget` | [Ai Budget tracker app design](https://dribbble.com/shots/27621412) | LazyInterface UI UX Team | Budget left-to-spend, colour-coded category rows with spent / limit |
| `light/10-fireart-expense-tracker` | [Expense Tracker Mobile App](https://dribbble.com/shots/27712728) | Fireart Studio | Indigo accent, insight screen with category breakdown, add-expense form |
| `light/11-agilie-banking-light` | [Banking App](https://dribbble.com/shots/27514797) | Agilie Team | Light pair of `dark/08`; same layout, shows a clean theme switch |
| `light/12-alamin-personal-finance` | [Personal Finance Mobile App UI](https://dribbble.com/shots/27538440) | Alamin Hossen | Mint tint, net worth line chart, spending by category gauge |

## Patterns across the set

These are observations, not decisions. Agree them before they go into `UI_RULES.md` or the tokens.

- **One accent colour per app.** Dark sets use a single vivid accent on near-black (lime, teal, orange, green, purple). Light sets mostly use purple or indigo, or stay monochrome.
- **Dark backgrounds are layered, not flat.** Near-black page, slightly lighter cards, one more step for raised elements.
- **Light backgrounds are tinted, not pure white.** Off-white, warm grey or a faint brand tint, with white cards on top.
- **Large balance or month figure at the top**, with a period switcher (week / month / year) as a segmented control.
- **Category breakdown** as a donut or radial chart plus a ranked list with amounts and percentages.
- **Budgets** as one progress bar per category, showing spent and limit.
- **Transactions** grouped by day, with a merchant icon, category and signed amount.
- **Big-number numpad** for entering amounts (add expense, send, split).
- **Insight cards** in plain language ("AI insights", forecasts).
- **Rounded cards** (about 20-28 px radius) and pill chips; bottom navigation, often with a centre action button.
- **Theme pairs** (`06`/`08` Sikka, `08`/`11` Agilie) show the same layout working in both themes with only the tokens changing, which is the approach `UI_RULES.md` already takes.
