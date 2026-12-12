# Splits, full: split drawer, groups, people, invites, photos, spend share, tab order

Date: 2026-12-12. Branch: `feat/splits-full`. Decisions: #175-#181 (owner), building on #17, #25, #41-#43, #65, #143, #167, #168, #171.

The owner asked for this to run autonomously ("order approved, implement everything"). Calls marked **(Claude's call)** were made without a further question and can be changed later.

## Intent

Fincy already sees the payments. Splitting one should take a swipe and a tap or two, from wherever the payment is seen. Splits must cover what Splitwise covers: groups, one-to-one splits, every split type, notes and photos, editing, and settling up. A split also changes what the user "spent". If the user paid ₹5,000 for dinner and their share is ₹1,000, the month counts ₹1,000. Fincy also shows how much the user is owed.

People join on purpose. A Fincy user is added to a group only after accepting an invite. A person who is not on Fincy is invited to install it first, and splits with them start once they join (#177).

## Goals

Part A (splits core):

- **Swipe to split.** Swipe left on any debit row in any transaction list, or on the amount card of the transaction page. The split drawer opens on that payment (#176).
- **One split drawer.** It is used everywhere: swipe, "Split this", the + chooser, Just paid, Today's cards and the payment notification popup. It holds:
  - group or people choice, with recent ones first;
  - amount (prefilled, editable);
  - the payment date (prefilled, editable);
  - paid by and how to split;
  - an optional note and up to 4 photos;
  - Save.
- **Fewest taps for the common case.** "You paid, split equally with a recent group" takes swipe, tap the group, Save.
- **Two-person quick choices.** With exactly 2 people, four one-tap choices sit at the top of "how":
  - You paid, split equally
  - You are owed the full amount
  - {Name} paid, split equally
  - {Name} is owed the full amount

  "More ways" opens exact, %, shares and +/-.
- **Groups.** Name, photo (camera or gallery), and a random orb when there is no photo. Any member can rename the group, change its photo, add members (by invite) and remove members. A member can leave. A group can be deleted once everyone in it is settled.
- **Edit and delete.** A split can be edited or deleted, with any group member allowed in a group, or any participant outside one. Others see it updated, or see "deleted by {name}".
- **Split detail.** Tapping an expense shows its split, note, photos, who added it and when, plus Edit and Delete.
- **Spend share.** A payment the user paid and split counts only the user's share in:
  - this month's spend (Home);
  - budgets;
  - Insights and Compare;
  - the transaction page, which shows "Your share ₹1,000 of ₹5,000".
- **Owed this month.** The Splits tab and Home show "Owed to you" (what others owe the user now, across groups and people). They also show "Lent this month" (others' shares of splits the user paid this month).

Part B (people and invites):

- **Add a person** from three sources:
  - people the user already splits with;
  - the phone's contacts, through the system contact picker, with no contacts permission;
  - typing a phone number.

  Fincy checks whether the number is on Fincy.
- **Inviting someone on Fincy.** Adding a Fincy user to a group, or to one-to-one splits, sends them an invite. They get a push notification and an in-app card naming the group and who added them. They accept or reject.
- **Inviting someone not on Fincy.** The person adding them sees "Invite to Fincy". It offers SMS, WhatsApp, another app or "Copy message". SMS and WhatsApp open prefilled to that contact. Other apps get the share sheet. The message reads: greeting, inviter's name, download link.
- **Push notifications** (FCM, Android and iOS) for:
  - invites;
  - invite accepted;
  - a split added, edited or deleted that involves the user;
  - a settle-up recorded with the user.

  A Settings toggle turns split notifications off.

Part C (tab order):

- Settings › Appearance › Tab order lets the user drag the four tabs (Home, Insights, Budgets, Splits) into any order. The default is today's order. The app opens on the first tab in the user's order (Claude's call).

## Non-goals

- Usage-based suggestions, guides and tours (#175: later).
- Detailed onboarding for invited non-users (owner: "later"). The invite link opens today's download page.
- Multiple payers, itemised splits, currencies, recurring splits.
- Simplified debts (netting across people). Balances stay pairwise, as today.
- Moving money. Settle up records a payment and never pays.
- Adjusting spend for splits someone else paid. Only payments the user made are reduced to their share. Later, a settle-up payment the user sends may need marking as a transfer.

## Anti-goals

- A person added to a group, or charged in a split, without having agreed. This covers Fincy users who have not accepted an invite and people who are not on Fincy at all.
- Uploading the user's address book, or any number the user did not pick. No "select all" in invites (App Store 5.1.2).
- Storing or logging a non-user's phone number on the server (#177, DPDP).
- Photos readable by anyone outside the group or split.
- A spend total that silently changes because the backend is unreachable. The share used for spend is stored on the phone (#95).
- A swipe that fights scrolling, the iOS back swipe or the existing tap-to-open.

## Constraints

- Docs to follow: `CODING_RULES.md`, `UI_RULES.md`, `SECURITY.md`, `GOOGLE_PLAY_COMPLIANCE.md` and `COMMON_FOOTSHOTS.md`. Money is integer paise everywhere. Dates follow the IST rules in COMMON_FOOTSHOTS.
- Free-tier daily split limit (#65) counts **new** splits only. Edit and delete do not count.
- Tests only: unit, widget and backend integration (#32). Backend coverage stays at 100%.
- Backend shape: MikroORM `defineEntity` plus hand-written SQL migrations, listed in `db/migrations/index.ts` and `db/orm.ts`. Use zod `.strict()`, `HttpError`, and the Postgres-backed `rateLimit`.
- Mobile shape: Riverpod, go_router, drift engine at `mobile/packages/fincy_engine`. Settings persist in `KeyStore`. `FincyBottomSheet` is the shared sheet.

## Approaches considered

1. **Split drawer from the existing form (picked).** The quick split popup (`split_form.dart`, host popup, inside `FincyBottomSheet`) already has the compact header, the choosers, the "how" line and the pinned Save, plus all 5 split types. The plan:
   - add a third host, `sheet`, for in-app use;
   - add date, note and photos;
   - add the two-person quick choices;
   - route every in-app entry to it.

   The full-screen `NewSplitPage` stays only as the deep-link fallback. It has one form and one set of rules.
2. **New full-screen split wizard.** Rejected. #176 asks for a drawer, and it would be a second form to keep consistent.
3. **Splitwise-style separate "Add expense" screen per group.** Rejected. It starts from the group, not the payment (#42).

Photos:

1. **Upload through the backend into a storage port (picked).** `POST /v1/files` takes the bytes (≤ 5 MB, JPEG, PNG or WebP, checked by magic bytes). The backend checks access and stores them through a `BlobStore` port:
   - disk adapter for development and tests (`backend/var/blobs`);
   - S3 adapter (ap-south-1, private bucket, SSE) for production.

   `GET /v1/files/:id` checks access again and streams the file. It is one code path, every read is access-checked, and S3 is never public.
2. **Presigned S3 URLs.** Faster for big files, but it needs S3 in development and a second access path. Rejected for now. The port lets it come later.

Push:

1. **Firebase Cloud Messaging (picked).** Firebase is already in the app (Auth) and the backend (`firebase-admin`). One API covers Android and iOS (via APNs).
2. **Own WebSocket or polling.** No background delivery. Rejected.

Spend share:

1. **Store the user's share on the phone as a user decision, applied in the engine's effective amount (picked).** `UserDecisions` survive full re-reads (#123). The engine's `effectiveAmountPaise` already feeds budgets, so month totals, budgets and Insights all read one number. The phone needs no backend to show spend (#95).
2. **Ask the backend for shares at render time.** Breaks #95 and needs the network for spend. Rejected.

## Design

### Backend (Part A)

Schema (one migration per concern):

- `splits`:
  - add `occurred_on date not null default current_date` (the payment date, IST day);
  - add `deleted_at timestamptz null` and `deleted_by uuid null`;
  - add `updated_by uuid null`;
  - raise `note` to 1000 characters.
- `groups`: add `photo_file_id uuid null` and `deleted_at timestamptz null`.
- `group_members`: add `left_at timestamptz null`. A removed member keeps their history. Membership checks use `left_at is null`. Re-adding clears it (Claude's call: history survives).
- `files`:
  - `id`, `owner_id`, `kind` (group_photo or split_photo), `storage_key`, `content_type`, `bytes`;
  - `group_id null` and `split_id null` (what it is attached to);
  - `created_at`.

  Unattached files older than 24 h are purged by a pg-boss job. Deleting a split or a group removes its files from the store.
- `split_files`: not needed, because `files.split_id` covers it.

API (all behind `requireAuth`, zod-validated):

- `POST /splits`: add `occurredOn` (YYYY-MM-DD, not in the future by more than one IST day, not before 2000) and `fileIds` (≤ 4, owned by the caller, unattached, kind split_photo).
- `GET /splits/:id`: returns participants, group, note, `occurredOn`, files, createdBy, updatedBy and deleted.
- `PATCH /splits/:id`: same body as create minus the ticket, all fields optional except that shares and paise travel together. Rules: in a group, any current member; outside a group, any participant. Validation is the same as create. It does not count against the daily limit.
- `DELETE /splits/:id`: soft delete, same permission. Balances exclude deleted splits.
- `GET /splits?groupId=&withUserId=&before=&limit=`: newest first by (`occurred_on`, `created_at`), cursor `before`, limit ≤ 50. Group detail stops embedding every expense and uses this list (pagination, STATUS line 122).
- `PATCH /groups/:id`: `{name?, photoFileId?|null}`, any member.
- `DELETE /groups/:id/members/:userId`: any member removes any member, including themselves (leave). Returns 409 `balance_not_settled` if that member's balance in the group is not zero (as in Splitwise). The last member leaving deletes the group.
- `DELETE /groups/:id`: any member, only when every pairwise balance in the group is zero (409 `balance_not_settled` otherwise). Soft delete.
- `GET /balances/summary?month=YYYY-MM`: returns
  - `owedToYouPaise`: the sum of positive nets;
  - `youOwePaise`;
  - `lentThisMonthPaise`: others' shares of non-deleted splits the user paid with `occurred_on` in that IST month;
  - `borrowedThisMonthPaise`.
- `POST /files` (raw body, `Content-Type` image/*, ≤ 5 MB, rate limit 30/min per user) returns `{id}`. `GET /files/:id` streams the file if the caller may see it:
  - owner;
  - group photo: a current member of that group, or a user with a pending invite to it;
  - split photo: a participant, or a current member of the split's group.

  Otherwise it returns 404. It sends `Cache-Control: private, max-age=31536000, immutable`, because files never change and a new photo gets a new id.
- Group create now takes `memberUserIds` as **invites** (Part B), not direct members.

### Backend (Part B)

- `group_member_invites`:
  - `id`, `group_id` (null means a one-to-one connection request), `inviter_id`, `invitee_id`;
  - `status` (pending, accepted, rejected or cancelled), `created_at`, `responded_at`;
  - unique pending per (group, invitee) and per (inviter, invitee) when group is null.
- `connections`: `user_a < user_b`, `created_at`, unique pair. `requireConnected` becomes "shares a current group **or** is connected".
- `POST /people/lookup {phone}` normalises to E.164 (+91 default) and reads `users.phone_e164` for a live account. It returns `{onFincy:true, userId, name, orbHue}` or `{onFincy:false}`. It never stores or logs the number: the request logger must not log this body, and the test checks it. Rate limits: 20/min and 200/day per user (anti-enumeration).
- `POST /groups/:id/invites/users {userId}`: any member, returns the invite. It is a no-op if the user is already a member or has a pending invite. A rejected invite can be re-sent after 24 h (Claude's call: stops nagging).
- `POST /connections {userId}`: a one-to-one request, invite with a null group. It is a no-op if already connected or sharing a group.
- `GET /invites`: the caller's pending incoming invites with group name and photo id, inviter name and hue, and created time. It also returns the outgoing pending invites the caller sent, so a group page can show "Invited, waiting".
- `POST /invites/:id/accept` and `/reject`: invitee only, pending only. Accept adds a `group_members` row (clearing `left_at`) or a `connections` row. It enforces the 50-member cap (409 `group_full`). `DELETE /invites/:id` lets the inviter or any member cancel.
- ~~Join by code (`/groups/join`) is unchanged: typing the code is consent.~~ Superseded by #183 (2026-12-12): join by code is removed; people join only by creating a group or accepting an invite.
- **Push.**
  - `push_tokens` (`user_id`, `device_id`, `token`, `platform`, `updated_at`, unique device). `PUT /me/push-token {deviceId, token, platform}`; `DELETE` on sign-out. Account deletion wipes the tokens.
  - A `PushPort` (`send(userIds, message)`) has a firebase-admin `messaging().sendEachForMulticast` adapter and a recording fake in tests. Sends go through a pg-boss job (`push.send`) with retry, so a request never waits on FCM. Tokens FCM reports as unregistered are deleted.
  - Messages carry `data: {kind, inviteId?, groupId?, splitId?}` plus a notification title and body: "{inviter} added you to {group}", "{name} added ₹{amount} in {group}" and similar. There are no amounts in the title if the user has hidden amounts (Claude's call: the body only carries the amount).
- `users`: add `split_push boolean default true`, set through `PATCH /me`. Sends skip users who turned it off.

### Mobile (Part A)

- **Swipe.** New `SwipeToSplit` widget wrapping `TransactionRow` (debit rows only; not credits, not linked group rows, not excluded transfers). A horizontal drag to the left:
  - reveals a teal "Split" action;
  - past 30% of the row width, or on a fling, it gives a light haptic and opens the drawer;
  - the row springs back.

  Vertical drags pass to the list. Rightward drags do nothing, which keeps the iOS back swipe and Android edge-back clear. The transaction page wraps the amount card the same way. Semantics: a custom action "Split" for screen readers.
- **Drawer.** `showSplitDrawer(context, SplitNewArgs)` runs `showFincyBottomSheet` with `SplitForm(host: SplitFormHost.sheet)`. The sheet host reuses the popup layout:
  - `SplitPopupHeader` with the amount;
  - choosers: recent groups first, then people, then "+ Person";
  - `SplitHowRow`;
  - new rows: date ("Today" or "12 Dec", tap opens the date picker, limited to not-future, prefilled from the payment) and "Add note or photo" (expands to a note field and up to 4 photo thumbs, from camera or gallery via `image_picker`, resized to 1600 px and JPEG quality 80 before upload);
  - `SplitPinnedBar`.

  Uploads start when a photo is picked. Save waits for pending uploads, then sends `fileIds`. All in-app entry points open the drawer instead of pushing `Routes.splitNew`:
  - transaction page "Split this" and the More sheet;
  - the + chooser;
  - Just paid;
  - Today's cards;
  - the group page "Add expense".

  The notification popup keeps host popup with the same new rows.
- **Two-person quick choices** at the top of `SplitHow` when `people.length == 2` and the plan starts equal. Each choice sets the payer and plan in one tap and returns to the form. The default stays "You paid, split equally". The four existing presets are folded into these.
- **Link to the payment.** After a successful save from a transaction (`txnId` set) where the payer is the user, the app records `engine.setSplitShare(txnId, splitId, mySharePaise)`. Edit updates it; delete clears it. If the payer is someone else, nothing is linked.
- **Engine.** A new `UserDecisions` kind `split_share`, with value `<mySharePaise>:<splitId>`. The classifier sets `effectiveAmountPaise = mySharePaise` for that transaction, and `monthSummary`, `budgetUsage` and `summarizePeriod` read the effective amount. Check each: `monthSummary` sums `amountPaise` today and must switch. `LedgerEntry` gains `myShare` (`Paise?`) and `splitId` (`String?`). The decision survives re-reads and wipes like every user decision.
- **Transaction page.** It shows "Your share ₹X of ₹Y · {group or person}" under the amount when `myShare` is set. Tapping it opens the split detail.
- **Groups.** `GroupPage` header shows the photo (`GroupAvatar`: the photo if set, else `Orb(id: groupId)`, whose hue is stable from the id, giving the "random orb") and the name. The settings icon opens `GroupSettingsSheet`:
  - rename;
  - photo (take, choose or remove);
  - members list with remove (confirm dialog; blocked with a clear message if their balance is not zero);
  - pending invites with cancel;
  - "Add people";
  - leave group;
  - delete group (only when settled).

  The expense list pages through `GET /splits`, and a tap opens `SplitDetailSheet` with photos full screen on tap, Edit (the drawer prefilled) and Delete (confirm). New group (`NewGroupPage`) gains a photo picker and sends members as invites.
- **Images.** `FilesRepository`:
  - `upload(bytes)` returns `id`;
  - `bytes(id)` caches in the app cache dir by id;
  - `GroupAvatar` and `SplitPhotoThumb` use `Image.memory`.

  The split snapshot (#167) keeps group photo ids so the popup can draw cached avatars.
- **Owed this month.**
  - The Splits tab header gets two figures: "Owed to you ₹X" (with "You owe ₹Y" shown only if not zero) and "Lent this month ₹Z", from `/balances/summary`.
  - Home shows a small "Owed to you ₹X" chip under the month total when X > 0, and tapping it opens Splits. When the backend is unreachable, the chip hides and Splits shows its usual "can't reach Fincy" state (#95).

### Mobile (Part B)

- **Add person sheet** (`AddPersonSheet`) has search over known people (server people plus saved non-users) and two actions:
  - "Pick from contacts" uses `flutter_native_contact_picker` (pinned version) for one contact, then a number chooser if it has several.
  - "Type a number" takes a name and phone.

  A one-line note on the sheet reads: "Fincy checks the number you pick to see if they're on Fincy. Numbers of people not on Fincy stay on your phone." Then `POST /people/lookup`:
  - **On Fincy:** in a group flow, send a group invite. In one-to-one, send a connection request. The person shows as "Invited, waiting" until they accept.
  - **Not on Fincy:** save them to `pending_people` (device only, encrypted, as today) and show the `InviteToFincySheet`.
- **InviteToFincySheet** has SMS (`sms:<number>?body=<text>`), WhatsApp (`https://wa.me/<digits>?text=<text>`), More apps (share sheet via `share_plus`) and Copy message (clipboard plus snackbar). If WhatsApp is not installed, the WhatsApp row falls back to the share sheet. The message reads: "Hi {name}! {me} uses Fincy to split bills and track spending. Join me on Fincy: {link}". The link is the site download page plus `?ref={referralCode}`.
- **Splits with non-users are blocked** (#177). `buildSplitDraft` returns a new block, `needsJoin`, when anyone in the draft is a pending person: "{name} needs to join Fincy first. Invite them." Existing local pending entries stay visible and can still be settled (nothing deleted), but no new ones are created.
- **Invites inbox.**
  - The Splits tab shows an "Invites" card when there are pending incoming invites. Each row shows the group orb or photo, "{inviter} added you to {group}" or "{inviter} wants to split with you", and Accept / Reject.
  - Home shows a slim banner "1 group invite" that opens the same list.
  - Accepting refreshes groups and the split snapshot.
- **Push.**
  - `firebase_messaging`. The token is registered after sign-in and on refresh, and unregistered on sign-out. Android uses the channel "Splits" (default importance).
  - Tapping a notification opens Invites, a group, or a split detail, from the `data` payload. A foreground message refreshes the Splits data and shows the in-app Fincy snackbar instead of a system notification.
  - Settings › Notifications gets a "Split updates" toggle (`PATCH /me splitPush`).
  - iOS needs the Push Notifications capability and an APNs key in Firebase. That is owner console work, listed in STATUS.

### Mobile (Part C)

- `tabOrderProvider`: a list of branch indices persisted in `KeyStore` (`tab_order`). The default is `[0,1,2,3]`, and invalid stored data falls back to the default.
- `FincyNavBar` renders tabs in that order around the + slot. A tap calls `goBranch(branchIndex)`; router branches stay fixed. The selected highlight maps branch to position.
- The initial location is the first tab's branch.
- `TabOrderPage` (Settings › Appearance › "Tab order") is a `ReorderableListView` of the four tabs with drag handles, plus "Reset to default".

### Compliance and docs

- **Android:**
  - no `READ_CONTACTS` and no `READ_MEDIA_*`;
  - the photo picker comes through `image_picker`;
  - the camera is used through `image_picker`'s system camera intent, so no `CAMERA` permission is needed (keep it stripped).
- **iOS:**
  - add `NSPhotoLibraryUsageDescription`;
  - keep `NSCameraUsageDescription` and update its text for receipts and group photos;
  - no contacts key (`CNContactPickerViewController`, out of process);
  - Push Notifications capability and `remote-notification` background mode.
- Update `GOOGLE_PLAY_COMPLIANCE.md`:
  - contacts picker without the permission;
  - photos, camera and FCM;
  - Data safety (Phone number, collected ephemerally for lookup; Photos; Device or other IDs for the FCM token).
- Update `SECURITY.md`:
  - files access rules;
  - S3 private;
  - no phone logging;
  - lookup rate limits;
  - push token handling.
- Add the counsel question to STATUS "Waiting on owner": is storing nothing about non-users enough under DPDP, and is the privacy-policy text right?
- Add to `COMMON_FOOTSHOTS.md`:
  - the share is a decision, not a stored total;
  - `monthSummary` must use the effective amount;
  - no select-all invites.

## Left to the builder

- Exact animation curves, the reveal colour and copy polish within `UI_RULES.md`.
- The S3 adapter's SDK details (`@aws-sdk/client-s3`), tested against a fake client. The disk adapter is the default when `BLOB_BUCKET` is unset.
- How the classifier threads `split_share` into `effectiveAmountPaise`, keeping one source of truth.
- Splitting `split_form.dart` into smaller files if it grows past `CODING_RULES.md` limits.
