# Two-stage pull to refresh

Date: 2026-12-09. Decision #123 (refines #115).

## Why

The owner wants a quick refresh that only checks new messages, and a hard refresh that re-reads and re-sorts everything, chosen by how far they pull.

## Today

`FincyRefresh` (`mobile/lib/widgets/fincy_refresh.dart`) wraps Flutter's `RefreshIndicator`, and every top-level screen passes `ref.read(catchUpProvider).pull()`. `CatchUp.pull` (`mobile/lib/app/catch_up.dart`) is already incremental: `ImportController.start()` (SMS catch-up from the cursor, a backfill it resumes, and a rescan only after a parser update), `NotificationAccess.sync()` (drain), and `GmailSync.catchUpInBackground()` (since the last sync). The engine then classifies the whole ledger, and the glow shows during the read.

## Design

1. **Gesture (look decided in #124; supersedes the spinner look below).** The whole page slides down as one piece; a glowing accent wave line sits along the bottom of the opened space, right on the page top, with one line of text above it ("Pull more to re-read everything" / "Release to re-read everything"). On release the page slides back at once and only the read glow on the top border shows progress. Mockup: `docs/design/refresh/two-stage-refresh-wave.html` (glowing-line style).
   Earlier text, kept for the thresholds and callbacks: `FincyRefresh` becomes a two-stage pull, keeping the accent spinner and surface:
   - Stage 1 (Flutter's normal trigger distance) shows a hint under the indicator: "Pull further to re-read all messages".
   - Pulling past stage 2 (a token, roughly twice the stage-1 distance) changes the hint to "Release to re-read all messages" and fires one light haptic.
   - Releasing between 1 and 2 calls `onRefresh`; releasing past 2 calls `onHardRefresh`.
   - Without `onHardRefresh` it behaves as today.
   - Reduced motion and 200% text are respected, and the hint is announced to screen readers.
2. **Hard refresh.** `CatchUp.hardRefresh()` is single-flight, like `pull`.
   - It runs the SMS full re-read, Gmail `rescan()` when linked, and the notification drain, then the engine classifies the whole ledger.
   - For the SMS re-read, `ImportController` gains a `rereadAll()` that runs the engine rescan of the whole inbox even when `needsRescan()` is false.
   - Then, as with `pull`, it waits for settled, up to `pullRefreshCap`; the glow carries on after that.
   - Nothing is deleted; user decisions stay.
3. **Limit.**
   - A full re-read runs at most once every 10 minutes. The start time is stored in `KeyStore`, like `catch_up_last_run`.
   - Inside that window, a deep pull runs `pull()` and shows a snack: "Everything was re-read a few minutes ago. Checked for new messages."
   - When a hard refresh starts, a snack says "Re-reading all your messages. Numbers update when it's done."
4. **Screens.** Every screen that uses `FincyRefresh` or calls `catchUpProvider.pull()` passes `onHardRefresh: () => catchUp.hardRefresh(...)`: Home, Insights, Transactions, Calendar, Budgets, Profile and Splits where it reads messages.
5. **Settings.** Settings › Re-read messages uses `hardRefresh()` too. It is wired after the settings fix round merges, because another change is open on that page.

## Not changing

The engine's classify, the settled snapshot (#115), the 15-minute auto catch-up, and what a short pull reads.
