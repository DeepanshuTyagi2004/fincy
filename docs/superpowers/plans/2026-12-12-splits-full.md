# Splits, full: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Split any payment from a swipe in a fast bottom drawer, with full Splitwise features, group management, photos, people and invites with push, your-share spend accounting, and a user-set tab order.

**Architecture:** Extend the backend `splits` module (Express 5, MikroORM, Postgres) with edit, delete, list, group management, member invites and connections, file storage behind a `BlobStore` port, and FCM push behind a `PushPort` driven by pg-boss. On the phone, reuse the quick-split form (`split_form.dart`) as an in-app drawer (`SplitFormHost.sheet`). Record the user's share as an engine `UserDecision`, so every on-phone total reads the same effective amount.

**Tech Stack:**
- Backend: Express 5, MikroORM 7, Postgres, zod 4, pg-boss, firebase-admin (messaging), `@aws-sdk/client-s3` (new).
- Mobile: Flutter, Riverpod 3, go_router 17, drift (engine), `image_picker` (existing), `share_plus` (existing), `url_launcher` (existing).
- New mobile packages: `flutter_native_contact_picker` (pinned) and `firebase_messaging`.

**Spec:** `docs/superpowers/specs/2026-12-12-splits-full-design.md` (decisions #175-#181). Implementers read the spec section their task names.

## Global Constraints

- Read `docs/CODING_RULES.md` before any code. Read `docs/UI_RULES.md` before any `mobile/lib` UI. Read `docs/COMMON_FOOTSHOTS.md` (money, dates, privacy) before engine or backend money code.
- **Money:** integer paise only, no doubles. Shares sum exactly to the total.
- **Dates:** a split's `occurredOn` is an IST calendar day `YYYY-MM-DD`. "This month" means the IST month.
- **Backend:**
  - Migrations are hand-written SQL, named `Migration<YYYYMMDDHHMMSS>_<name>.ts`, and appended to `backend/src/db/migrations/index.ts`.
  - New entities are appended to `backend/src/db/orm.ts`.
  - Bodies use zod `.strict()` with `parse()` giving 400 `bad_request`, plus `HttpError(status, code)`.
  - Coverage must stay at 100% (`backend/vitest.config.ts`).
- **Mobile:**
  - Every new user-visible string goes in `mobile/lib/l10n/app_en.arb`.
  - No `dynamic`.
  - Sheets use `showFincyBottomSheet` / `FincyBottomSheet` (`mobile/lib/widgets/fincy_bottom_sheet.dart`).
  - The coverage gate is `dart run tool/check_coverage.dart`.
- **Privacy:**
  - The server never stores and never logs a looked-up phone number.
  - No `READ_CONTACTS` and no `READ_MEDIA_*` on Android.
  - No address-book upload, and no "select all".
- **Free daily limit** (`FREE_DAILY_SPLITS=3`, ticket to 5) counts creates only. Edit and delete never touch `split_counters`.
- **Tests:** run only your own task's test files. The controller runs the full `npm test` from the root once per wave. No emulator, device or app run (#32).
- **Commits:** one per task, conventional message, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

### Wire contract (backend and mobile agree on this exactly)

```
SplitDto = { id, groupId|null, paise, note|null, payerUserId, createdBy, updatedBy|null,
             occurredOn:"YYYY-MM-DD", createdAt:ISO, deleted:bool, deletedBy|null,
             shares:[{userId,paise}], fileIds:[uuid] }
POST   /v1/splits                body + occurredOn?:"YYYY-MM-DD" (default IST today), fileIds?:uuid[≤4], note ≤1000   -> 201 SplitDto
GET    /v1/splits/:id            -> SplitDto (deleted ones too; 404 if caller may not see)
PATCH  /v1/splits/:id            {paise?,shares?,payerUserId?,note?|null,occurredOn?,fileIds?}; paise+shares together -> SplitDto
DELETE /v1/splits/:id            -> 204
GET    /v1/splits?groupId=|withUserId=&before=&limit=   -> {items:SplitDto[], nextBefore:string|null}  (non-deleted, newest first by occurredOn desc, createdAt desc, id desc; limit default 20, max 50)
GET    /v1/balances/summary?month=YYYY-MM -> {owedToYouPaise, youOwePaise, lentThisMonthPaise, borrowedThisMonthPaise}
GET    /v1/groups                -> [{id,name,createdAt,memberCount,photoFileId|null}]
GET    /v1/groups/:id            -> {id,name,createdAt,photoFileId|null,members:[{userId,name,orbHue}],
                                     pendingInvites:[{inviteId,userId,name,orbHue}], expenses:SplitDto[≤20], nextBefore, balances}
PATCH  /v1/groups/:id            {name?, photoFileId?:uuid|null} -> group detail
DELETE /v1/groups/:id/members/:userId -> 204 | 409 balance_not_settled
DELETE /v1/groups/:id            -> 204 | 409 balance_not_settled
POST   /v1/files                 raw image/jpeg|png|webp ≤5 MB, header X-File-Kind: group_photo|split_photo -> 201 {id}
GET    /v1/files/:id             -> bytes, Cache-Control: private, max-age=31536000, immutable
POST   /v1/people/lookup         {phone} -> {onFincy:true,userId,name,orbHue} | {onFincy:false}
POST   /v1/groups                {name, memberUserIds, photoFileId?} -> members become invites
POST   /v1/groups/:id/invites/users {userId} -> 201 Invite
POST   /v1/connections           {userId} -> 201 Invite | 200 {connected:true}
GET    /v1/invites               -> {incoming:Invite[], outgoing:Invite[]}
Invite = {id, groupId|null, groupName|null, groupPhotoFileId|null, inviter:{userId,name,orbHue},
          invitee:{userId,name,orbHue}, status, createdAt}
POST   /v1/invites/:id/accept | /reject -> Invite ; DELETE /v1/invites/:id -> 204
PUT    /v1/me/push-token {deviceId, token, platform:"android"|"ios"} -> 204 ; DELETE /v1/me/push-token {deviceId} -> 204
PATCH  /v1/me                    accepts splitPush:boolean ; GET /v1/me returns splitPush
Push data: {kind:"invite"|"invite_accepted"|"split_added"|"split_edited"|"split_deleted"|"settlement", inviteId?, groupId?, splitId?}
```

Error codes:

| Status | Code | When |
|---|---|---|
| 404 | `not_found` | anything the caller may not see |
| 403 | `forbidden` | |
| 409 | `balance_not_settled` | removing a member, leaving or deleting a group with an unsettled balance |
| 409 | `group_full` | |
| 409 | `already_member` | |
| 409 | `reinvite_too_soon` | a rejected invite re-sent within 24 h |
| 400 | `invalid_file` | wrong magic bytes, size or kind; a file not owned by the caller or already attached |
| 413 | `payload_too_large` | |

## Review Focus

1. **Edit changing a split the phone already linked to a payment.** The user's share in spend must follow the edit, or clear when the user is no longer the payer or the split is deleted. Test owner: Task 6. Write `split edit from detail updates the linked txn share` and `delete clears the share`.
2. **A member removed while holding a balance, or a group deleted with open balances.** This must be refused with a clear message, never silently orphaned. Test owners: Task 2 (409) and Task 8 (UI message).
3. **A swipe on a row inside a vertical scroll.** A mostly vertical drag must scroll, never open the drawer. A rightward drag does nothing. Test owner: Task 7, `vertical drag scrolls, does not open drawer` and `right drag does nothing`.
4. **The phone lookup.** A number in `+91 98…`, `098…` or `98…` form matches the same user. A deleted account is "not on Fincy". The number never appears in logs. Test owner: Task 4, `lookup normalises formats`, `deleted user not found` and `lookup body not logged`.
5. **A split photo fetched by someone outside the split or group, including a member who left.** The answer must be 404. Test owner: Task 3, `left member cannot read group split photo`.

---

## Execution waves

Tasks in one wave touch disjoint files and may run in parallel. Backend tasks 1-5 run in order (shared `splits.service.ts`). Run the full suite after each wave.

| Wave | Tasks |
|---|---|
| 1 | Task 1 (backend splits), Task 10 (engine share), Task 13 (tab order), Task 11 (mobile API layer) |
| 2 | Task 2 (backend groups), Task 6 (split drawer), Task 12 (owed this month UI) |
| 3 | Task 3 (backend files), Task 7 (swipe and share line), Task 8 (group management UI) |
| 4 | Task 4 (backend people and invites), Task 9 (photos in app) |
| 5 | Task 5 (backend push), Task 14 (people and invites UI) |
| 6 | Task 15 (push in app), Task 16 (docs and compliance) |

---

### Task 1: Backend: split date, edit, delete, list, summary

**Files:**
- Create: `backend/src/db/migrations/Migration20261212000100_split_edit.ts`
- Modify: `backend/src/db/migrations/index.ts`, `backend/src/modules/splits/splits.entity.ts`, `backend/src/modules/splits/splits.service.ts`, `backend/src/modules/splits/splits.routes.ts`
- Test: `backend/test/modules/splits/split-edit.test.ts`

**Interfaces:**
- Produces:
  - `getSplit(em, userId, splitId): Promise<SplitDto>`
  - `updateSplit(em, userId, splitId, patch: SplitPatch, now): Promise<SplitDto>`
  - `deleteSplit(em, userId, splitId, now): Promise<void>`
  - `listSplits(em, userId, q: {groupId?, withUserId?, before?, limit}): Promise<{items: SplitDto[], nextBefore: string|null}>`
  - `balanceSummary(em, userId, month: string): Promise<BalanceSummary>`
  - `canSeeSplit(em, userId, splitId): Promise<boolean>` (Task 3 uses it)
  - `SplitDto` is extended per the wire contract (`fileIds` is `[]` until Task 3).

**Behaviour:**
- **Migration:**
  - `splits` gets `occurred_on date not null default ((now() at time zone 'Asia/Kolkata')::date)`, `updated_by uuid null` (FK users), `deleted_at timestamptz null` and `deleted_by uuid null` (FK users).
  - `note` becomes `varchar(1000)`.
  - Add an index on `splits (group_id, occurred_on desc, created_at desc)`.
- **Visibility:** in a group, the caller is a current member. Outside a group, the caller is the payer or has a share. Otherwise 404.
- **Edit and delete permission:** the same as visibility. Edit re-runs `validateParticipants` (and `requireConnected` outside a group) on the resulting payer and shares. Edit of a deleted split returns 404. `paise` without `shares`, or the reverse, returns 400 `bad_request`.
- **`occurredOn`:** valid date, ≥ 2000-01-01, ≤ IST today + 1 day. Otherwise 400 `bad_request`.
- **Balances** (`balances()` SQL) exclude `deleted_at is not null`. Group detail `expenses` lists the 20 newest non-deleted, and the response adds `nextBefore`.
- **`nextBefore`:** the opaque string `${occurredOn}|${createdAtISO}|${id}` of the last item, or null when fewer than `limit` items came back.
- **`withUserId`:** splits (any group) where both the caller and that user are payer or share-holders.
- **`balanceSummary`:**
  - `owedToYouPaise` is the sum of positive `balances()` nets; `youOwePaise` is the absolute sum of negatives.
  - `lentThisMonthPaise` is the sum, over non-deleted splits with payer = caller and `occurred_on` in the month, of shares of others.
  - `borrowedThisMonthPaise` is the sum of the caller's shares in splits paid by others in the month.
  - `month` must match `^\d{4}-(0[1-9]|1[0-2])$`, else 400.

- [ ] **Step 1: Write failing tests** in `split-edit.test.ts` (use the `testDb()` helpers and the user/group factories from `splits.test.ts`):
  - `create stores occurredOn and defaults to IST today`: create without `occurredOn` at `now=2026-12-11T20:00:00Z` (IST 12 Dec), and expect `'2026-12-12'`.
  - `create rejects future occurredOn`: `'2026-12-20'` at now 12 Dec gives 400.
  - `note up to 1000 chars accepted, 1001 rejected`.
  - `group member who is not a participant can edit and delete a group split`.
  - `outsider gets 404 on get, patch and delete`.
  - `edit with shares not summing to paise gives 400 shares_mismatch`.
  - `edit does not change split_counters`: count before equals count after.
  - `deleted split leaves balances and lists but get returns deleted:true, deletedBy`.
  - `list pages with nextBefore`: 25 splits, limit 20, then 5 and `nextBefore` null.
  - `list withUserId returns group and non-group splits shared by both`.
  - `summary`: the user pays 500000 with share 100000 and a friend's share 400000 on 2026-12-05. The friend pays 30000 split equally on 2026-11-30. At month `2026-12`, expect `lentThisMonthPaise 400000`, `borrowedThisMonthPaise 0`, and `owedToYouPaise 400000 - 15000`.
  - `summary rejects month 2026-13`.
- [ ] **Step 2:** `cd backend && npx vitest run test/modules/splits/split-edit.test.ts`. Expected: FAIL.
- [ ] **Step 3:** Implement the migration, entity fields (`occurredOn`, `updatedBy`, `deletedAt`, `deletedBy`), service functions and routes (`GET/PATCH/DELETE /splits/:id`, `GET /splits`, `GET /balances/summary`; add `occurredOn`, `fileIds` (accept, validate `.max(4)`, store nothing until Task 3) and note 1000 to `splitBody`).
- [ ] **Step 4:** Run the new test file, then `npx vitest run test/modules/splits` (the existing split tests must still pass) and `npm run typecheck`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): split date, edit, delete, list and month summary`.

### Task 2: Backend: group rename, member removal, leave, delete

**Files:**
- Create: `backend/src/db/migrations/Migration20261212000200_group_manage.ts`
- Modify: `splits.entity.ts`, `splits.service.ts`, `splits.routes.ts`, `invites.service.ts` (membership checks)
- Test: `backend/test/modules/splits/group-manage.test.ts`

**Interfaces:**
- Consumes: Task 1 `balances()` with deleted splits excluded.
- Produces:
  - `updateGroup(em, userId, groupId, patch: {name?, photoFileId?: string|null}): Promise<GroupDetail>` (Task 3 validates the photo file)
  - `removeMember(em, userId, groupId, memberId, now): Promise<void>`
  - `deleteGroup(em, userId, groupId, now): Promise<void>`
  - `isCurrentMember(em, groupId, userId): Promise<boolean>`

**Behaviour:**
- **Migration:** `groups` gets `photo_file_id uuid null` and `deleted_at timestamptz null`. `group_members` gets `left_at timestamptz null`. The unique (group, user) constraint stays. Re-adding sets `left_at = null`.
- **Every membership read** filters `left_at is null`, and group reads filter `deleted_at is null`. This covers:
  - `requireMember`, `listGroups`, member counts;
  - `getGroup` members;
  - `requireConnected`, `validateParticipants`;
  - `createSettlement`;
  - `joinByCode` cap and re-join;
  - `createInvite`.
- **`removeMember`:**
  - The caller must be a current member, and the target must be a current member (else 404).
  - The target's net in the group (`balances(em, target, groupId)`, any non-zero) must be zero, else 409 `balance_not_settled`.
  - It sets `left_at`. The last current member leaving sets the group's `deleted_at`.
- **`deleteGroup`:** any current member. Every pairwise net among members in the group must be zero, else 409. It sets `deleted_at`.
- **Name:** 1-60 chars trimmed, as in create.

- [ ] **Step 1: Write failing tests:**
  - `any member renames the group`
  - `non-member rename gives 404`
  - `remove settled member: they lose access (GET group 404) and group memberCount drops`
  - `remove member with balance gives 409 balance_not_settled`
  - `leave self works when settled`
  - `last member leaving deletes the group (absent from GET /groups)`
  - `delete group with open balance gives 409`
  - `delete settled group removes it for all members`
  - `removed member can rejoin by code and history (old splits) is still listed`
  - `removed member is not connected for non-group splits any more unless another shared group exists`
- [ ] **Step 2:** Run `npx vitest run test/modules/splits/group-manage.test.ts`. Expected: FAIL.
- [ ] **Step 3:** Implement the migration, entities, service functions and routes (`PATCH /groups/:id`, `DELETE /groups/:id/members/:userId`, `DELETE /groups/:id`). `GET /groups` and group detail return `photoFileId`.
- [ ] **Step 4:** Run `npx vitest run test/modules/splits` and `npm run typecheck`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): rename, remove members, leave and delete groups`.

### Task 3: Backend: file storage and access

**Files:**
- Create:
  - `backend/src/modules/files/files.entity.ts`
  - `backend/src/modules/files/files.service.ts`
  - `backend/src/modules/files/files.routes.ts`
  - `backend/src/modules/files/blob-store.ts` (port plus `DiskBlobStore`)
  - `backend/src/modules/files/s3-blob-store.ts`
  - `backend/src/db/migrations/Migration20261212000300_files.ts`
- Modify:
  - `backend/src/db/orm.ts` and `migrations/index.ts`;
  - `backend/src/http/v1.ts` (mount, deps `files: {blobs}`);
  - `backend/src/config.ts` and `.env.example` (`BLOB_DIR` default `var/blobs`, optional `BLOB_BUCKET`, `BLOB_REGION` default `ap-south-1`);
  - `backend/src/jobs/` (purge job);
  - `splits.service.ts` (attach and detach `fileIds`, `photoFileId`, delete blobs on split or group delete);
  - `backend/src/modules/wiring.ts` (account deletion removes owned files);
  - `backend/package.json` (`@aws-sdk/client-s3`);
  - `.gitignore` (`backend/var/`).
- Test: `backend/test/modules/files/files.test.ts` and `backend/test/modules/files/s3-blob-store.test.ts`

**Interfaces:**
- Consumes: Task 1 `canSeeSplit`, Task 2 `isCurrentMember`.
- Produces: `interface BlobStore { put(key: string, bytes: Buffer, contentType: string): Promise<void>; get(key: string): Promise<Buffer|null>; delete(key: string): Promise<void> }`, `DiskBlobStore(dir)`, `S3BlobStore(client, bucket)`, `canReadFile(em, userId, fileId): Promise<FileRow|null>` and `attachFiles(em, userId, fileIds, target: {splitId}|{groupId}): Promise<void>`.

**Behaviour:**
- **`files` table:** `id`, `owner_id` (FK users cascade), `kind` (`group_photo` or `split_photo`), `storage_key` (`files/<uuid>`), `content_type`, `bytes`, `group_id null`, `split_id null`, `created_at`.
- **Upload:**
  - `express.raw({type: ['image/jpeg','image/png','image/webp'], limit: '5mb'})` on that route only.
  - Check magic bytes: JPEG `FF D8 FF`, PNG `89 50 4E 47`, WebP `RIFF....WEBP`. A mismatch returns 400 `invalid_file`.
  - Rate limit `file_upload` 30/60 s per user.
- **Attach:**
  - `fileIds` on create or edit split, and `photoFileId` on create group (body field added) or `PATCH /groups/:id`.
  - Each file must be owned by the caller, of the right kind, and not attached elsewhere (else 400 `invalid_file`).
  - Edit sets the split's file set exactly: removed files are deleted from the store and the table.
  - Replacing or removing a group photo deletes the old one.
- **Read:** see the spec, "Backend (Part A)" under files. Anything else returns 404. Headers: `Content-Type` from the row, `Cache-Control: private, max-age=31536000, immutable`, `X-Content-Type-Options: nosniff`.
- **Purge:** a pg-boss scheduled job every hour deletes files unattached for more than 24 h (store first, then row).
- **Choice of store:** `S3BlobStore` is used when `BLOB_BUCKET` is set, otherwise `DiskBlobStore`.

- [ ] **Step 1: Write failing tests** (with a `DiskBlobStore` on a temp dir, and an S3 test with a fake `send()`):
  - `upload jpeg returns id and owner can read same bytes`
  - `png and webp accepted; text with image/jpeg header rejected invalid_file`
  - `5 MB + 1 byte gives 413`
  - `group member reads group photo; outsider 404`
  - `split participant and group member read split photo; outsider 404`
  - `left member cannot read group split photo`
  - `attaching someone else's file gives invalid_file`
  - `attaching an already attached file gives invalid_file`
  - `more than 4 fileIds gives 400`
  - `edit removing a photo deletes its blob`
  - `purge removes unattached files older than 24 h, keeps attached and fresh ones`
  - `deleting the account removes owned files`
  - `s3 store put/get/delete map to PutObject/GetObject/DeleteObject with SSE AES256 and NoSuchKey -> null`
- [ ] **Step 2:** Run `npx vitest run test/modules/files`. Expected: FAIL.
- [ ] **Step 3:** Implement. Check the current `@aws-sdk/client-s3` v3 API with context7 before writing the S3 adapter.
- [ ] **Step 4:** Run `npx vitest run test/modules/files test/modules/splits` and `npm run typecheck`. Expected: PASS, coverage 100% on the new files.
- [ ] **Step 5:** Commit `feat(files): private photo storage for groups and splits`.

### Task 4: Backend: people lookup, member invites, connections

**Files:**
- Create:
  - `backend/src/db/migrations/Migration20261212000400_member_invites.ts`
  - `backend/src/modules/splits/member-invites.service.ts`
  - `backend/src/modules/splits/people.service.ts`
- Modify: `splits.entity.ts`, `splits.service.ts` (`createGroup` sends invites; `requireConnected` adds connections), `splits.routes.ts`, `backend/src/http/` request logger (must not log the `/people/lookup` body), `backend/src/modules/wiring.ts` (account deletion removes invites and connections)
- Test: `backend/test/modules/splits/member-invites.test.ts` and `backend/test/modules/splits/people.test.ts`

**Interfaces:**
- Consumes: Task 2 membership with `left_at`.
- Produces:
  - `lookupPerson(em, userId, rawPhone): Promise<{onFincy:false}|{onFincy:true,userId,name,orbHue}>`
  - `inviteToGroup(em, userId, groupId, inviteeId, now): Promise<InviteDto>`
  - `requestConnection(em, userId, otherId, now): Promise<InviteDto|{connected:true}>`
  - `listInvites(em, userId)`
  - `acceptInvite(em, userId, inviteId, now)` and `rejectInvite(em, userId, inviteId, now)`
  - `cancelInvite(em, userId, inviteId)`
  - an `InviteEvents` hook `onInvite(invite)` / `onAccepted(invite)`, called after commit. It is a no-op by default, and Task 5 wires push into it.

**Behaviour:**
- **Tables:**
  - `group_member_invites`: `id`, `group_id null` (FK groups cascade), `inviter_id`, `invitee_id` (FK users cascade), `status` (`pending|accepted|rejected|cancelled`), `created_at`, `updated_at`, `responded_at null`.
  - Partial unique indexes: `(group_id, invitee_id) where status='pending' and group_id is not null`, and `(least(inviter_id,invitee_id), greatest(...)) where status='pending' and group_id is null`.
  - `connections(user_a, user_b)` with `check (user_a < user_b)`, unique pair.
- **Phone normalisation:** strip spaces, dashes and brackets. `+91XXXXXXXXXX` is kept; `0XXXXXXXXXX`, `91XXXXXXXXXX` and a bare 10 digits starting 6-9 become `+91…`. Any other `+<8-15 digits>` is kept. Anything else is 400 `bad_request`. Look up live users only (`deleted_at is null`), excluding the caller (the caller's own number returns `{onFincy:false}`).
- **Lookup rate limits:** `people_lookup_min` 20/60 s and `people_lookup_day` 200/86400 s per user.
- **Group invites:**
  - inviter must be a current member;
  - invitee must be a live user other than the inviter;
  - invitee already a current member gives 409 `already_member`;
  - an existing pending invite is returned as is;
  - the last rejection less than 24 h ago gives 409 `reinvite_too_soon`.
- **Accept:** the invitee only, pending only (else 404). For a group, it checks the cap of 50 (409 `group_full`) and inserts or re-activates `group_members`. For a connection, it inserts `connections`. Cancel: the inviter or any current member of the group.
- **`createGroup(name, memberUserIds, photoFileId?)`:** creates the group with only the creator as member and an invite per id. It no longer requires `requireConnected` for invitees, because invites are consent.
- **`requireConnected`:** true if they share a current group **or** have a `connections` row.

- [ ] **Step 1: Write failing tests:**
  - `lookup normalises formats`: `+91 98765 43210`, `09876543210`, `9876543210` and `919876543210` all find the same user.
  - `deleted user not found`.
  - `own number not found`.
  - `bad number 400`.
  - `lookup rate limit 21st call 429`.
  - `lookup body not logged`: capture logger output, assert the digits are absent.
  - `create group with memberUserIds makes pending invites, not members`.
  - `invitee sees incoming invite with group name and inviter`.
  - `accept makes member; reject does not`.
  - `only invitee can accept (others 404)`.
  - `reinvite within 24h after reject gives 409 reinvite_too_soon; after 24h ok`.
  - `accept at 50 members gives group_full`.
  - `connection request accept lets non-group split succeed; before accept it fails not_connected`.
  - `cancel by any member`.
  - `deleting account removes their invites and connections`.
- [ ] **Step 2:** Run `npx vitest run test/modules/splits/member-invites.test.ts test/modules/splits/people.test.ts`. Expected: FAIL.
- [ ] **Step 3:** Implement and add the routes from the wire contract. Update existing tests in `splits.test.ts` that created groups with direct members: use a test helper `addMember(em, groupId, userId)`, or invite and accept.
- [ ] **Step 4:** Run `npx vitest run test/modules/splits` and `npm run typecheck`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): people lookup, group invites with accept and reject, connections`.

### Task 5: Backend: push notifications

**Files:**
- Create:
  - `backend/src/modules/push/push.entity.ts`
  - `backend/src/modules/push/push.service.ts`
  - `backend/src/modules/push/fcm-push.ts`
  - `backend/src/modules/push/push.routes.ts`
  - `backend/src/db/migrations/Migration20261212000500_push.ts`
- Modify: `orm.ts`, `migrations/index.ts`, `v1.ts` (deps `push: PushPort`), `backend/src/jobs/boss.ts` (job `push.send`), `users` entity and `me.routes.ts` (`splitPush`), `splits.service.ts` / `member-invites.service.ts` (call notifier after commit), `wiring.ts` (account deletion wipes tokens)
- Test: `backend/test/modules/push/push.test.ts`

**Interfaces:**
- Consumes: Task 4 `InviteEvents`; Tasks 1 and 2 split create, edit and delete; settlement create.
- Produces:
  - `interface PushPort { send(tokens: string[], msg: PushMessage): Promise<{invalidTokens: string[]}> }`
  - `PushMessage = {title, body, data: Record<string,string>}`
  - `notifyUsers(em, userIds: string[], msg): Promise<void>`, which enqueues `push.send`, skips users with `split_push=false` and the actor themself.

**Behaviour:**
- **`push_tokens`:** `id`, `user_id` (FK cascade), `device_id`, `token`, `platform`, `updated_at`; unique `(user_id, device_id)` and unique `token`. PUT upserts. A token moving to another user moves its row.
- **`users.split_push boolean not null default true`**, exposed in `GET /me` and `PATCH /me`.
- **Events and messages (body text exact):**
  - Invite: "`{inviter}` added you to `{group}`", or "`{inviter}` wants to split with you".
  - Accepted (to the inviter): "`{name}` joined `{group}`", or "`{name}` accepted your split request".
  - Split added: "`{actor}` added ₹`{amount}` in `{group}`", or "… with you" outside a group. Edited: "`{actor}` edited a split in `{group}`". Deleted: "`{actor}` deleted a split in `{group}`". Recipients: every participant except the actor, plus in a group every current member.
  - Settlement: "`{actor}` recorded a ₹`{amount}` settle-up with you".
- **Amounts:** Indian grouping, no paise when whole (₹1,250 or ₹1,250.50).
- **Delivery:** the `push.send` job handler loads tokens, calls the port, and deletes `invalidTokens`. firebase-admin `getMessaging().sendEachForMulticast`: errors `messaging/registration-token-not-registered` and `messaging/invalid-registration-token` count as invalid. Android `priority: high`, channel `splits`. Check the current firebase-admin messaging API with context7.

- [ ] **Step 1: Write failing tests** with a recording fake port and the job run inline:
  - `token upsert and move between users`
  - `invite sends to invitee with kind invite and inviteId`
  - `accept notifies inviter`
  - `split create notifies other participants not actor`
  - `split_push false skips user`
  - `invalid tokens deleted`
  - `settlement notifies with amount formatted ₹1,250.50`
  - `DELETE push-token removes it`
  - `account deletion wipes tokens`
  - `fcm adapter maps not-registered errors to invalidTokens`
- [ ] **Step 2:** Run `npx vitest run test/modules/push`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `npx vitest run test/modules` and `npm run typecheck`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(push): FCM notifications for invites and split activity`.

### Task 10: Engine: your share counts as spend

**Files:**
- Modify:
  - `mobile/packages/fincy_engine/lib/src/pipeline/classify_all.dart` (`const decisionSplitShare = 'splitShare'`)
  - the classifier that sets `effectiveAmountPaise` (`classify_new.dart` and friends)
  - `mobile/packages/fincy_engine/lib/src/engine.dart` (facade methods; `LedgerEntry.myShare`, `splitId`, `paidAmount`)
- Test: `mobile/packages/fincy_engine/test/split_share_test.dart`

**Interfaces:**
- Produces (on the engine facade):
  - `Future<void> setSplitShare(int txnId, {required String splitId, required Paise myShare})`
  - `Future<void> clearSplitShare(int txnId)`
  - `Future<int?> txnForSplit(String splitId)`
  - `LedgerEntry` gets `Paise? myShare`, `String? splitId` and `Paise paidAmount` (the original bank amount).

**Behaviour:**
- **Storage:** a `UserDecisions` row with kind `splitShare` and value `'<paise>:<splitId>'`. There is one per txn: set replaces it.
- **Effective amount:** when present on a debit, the effective amount is `myShare`. The split share wins over linked-group netting (Claude's call: the user split exactly this payment).
- **Totals:** `monthSummary`, `budgetUsage` and `summarizePeriod` already read `effectiveAmountOf`, so verify each with a test. Do not add a second path.
- **Limits:** `myShare` must be 0 ≤ share ≤ amount; else throw `ArgumentError`. A 0 share keeps the payment listed, but it counts ₹0.
- **Lifecycle:** a full re-read (#123) keeps the decision. Wipe removes it.

- [ ] **Step 1: Write failing tests:**
  - `split share reduces month spend`: a 500000 debit with share 100000 gives `monthSummary.spend` 100000.
  - `budgetUsage uses share`.
  - `summarizePeriod uses share`.
  - `LedgerEntry shows myShare, splitId, paidAmount 500000 and amount 100000`.
  - `clearSplitShare restores 500000`.
  - `txnForSplit finds the txn`.
  - `share survives full re-read`.
  - `share > amount throws`.
- [ ] **Step 2:** Run `cd mobile/packages/fincy_engine && dart test test/split_share_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement. Any drift schema change bumps `schemaVersion` with a migration, but none should be needed: `UserDecisions` already exists.
- [ ] **Step 4:** Run `dart test test/split_share_test.dart` and `dart analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(engine): a split payment counts only your share`.

### Task 11: Mobile API layer for the new endpoints

**Files:**
- Modify: `mobile/lib/features/splits/splits_models.dart`, `mobile/lib/features/splits/splits_repository.dart`
- Create: `mobile/lib/features/splits/files_repository.dart`, `mobile/lib/features/splits/people_repository.dart`
- Test: `mobile/test/features/splits/splits_api_test.dart` (fake `ApiClient`, as in existing split tests)

**Interfaces:**
- Produces:
  - **Models:** `Expense` gains `occurredOn` (`DateTime`, a date), `updatedBy`, `deleted`, `deletedBy`, `fileIds` and `groupId`. `Group` and `GroupDetail` gain `photoFileId`; `GroupDetail` also gains `pendingInvites` (`List<PendingInvite>`) and `nextBefore`. New `BalanceSummary` (`owedToYou`, `youOwe`, `lentThisMonth`, `borrowedThisMonth` as int paise), `ExpensePage` (`items`, `nextBefore`), `Invite` (`id`, `groupId?`, `groupName?`, `groupPhotoFileId?`, `inviter`, `invitee` as `Member`, `status`, `createdAt`), `InviteInbox` (`incoming`, `outgoing`) and `PersonLookup` (sealed: `OnFincy(Member)` / `NotOnFincy`).
  - **`SplitRequest`** gains `occurredOn` (`DateTime?`) and `fileIds` (`List<String>`). `createSplit` returns `SplitSaved(Expense expense)`; update all callers of `const SplitSaved()`.
  - **`SplitsRepository` methods:**
    - `expense(id)`
    - `updateSplit(id, SplitRequest)`, which sends PATCH without the ticket
    - `deleteSplit(id)`
    - `expenses({groupId, withUserId, before, limit = 20})`
    - `summary(DateTime month)`
    - `renameGroup(id, name)`
    - `setGroupPhoto(id, String? fileId)`
    - `removeMember(groupId, userId)`, which throws `BalanceNotSettled` on 409 `balance_not_settled`
    - `deleteGroup(id)`, which throws the same
    - `createGroup(name, memberUserIds, {photoFileId})`
  - **`PeopleRepository`:** `lookup(phone)`, `inviteToGroup(groupId, userId)`, `requestConnection(userId)`, `invites()`, `accept(id)`, `reject(id)`, `cancel(id)`, `registerPushToken(deviceId, token, platform)`, `unregisterPushToken(deviceId)`, `setSplitPush(bool)`. It throws `ReinviteTooSoon` and `AlreadyMember` on those codes.
  - **`FilesRepository`:** `Future<String> upload(Uint8List jpeg, {required FileKind kind})` and `Future<Uint8List> bytes(String id)` (memory plus disk cache under `getApplicationCacheDirectory()/files/<id>`). `ApiClient` gets a raw-bytes `postBytes` and `getBytes` if missing.
  - **Providers:** `filesRepositoryProvider`, `peopleRepositoryProvider`, `balanceSummaryProvider` (`FutureProvider.family<BalanceSummary, YearMonth>`) and `invitesProvider`.

- [ ] **Step 1: Write failing tests:** each method hits the right verb and path with the right JSON per the wire contract, and parses the sample response. The 409 codes map to their exceptions. `bytes` is fetched once and then served from cache.
- [ ] **Step 2:** Run `cd mobile && flutter test test/features/splits/splits_api_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the test plus `flutter test test/features/splits` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): app API for edit, groups, files, people and invites`.

### Task 6: Split drawer: date, note, two-person quick choices, one entry for every in-app split

**Files:**
- Modify:
  - `mobile/lib/features/splits/split_form.dart`: add `SplitFormHost.sheet`, a date row and a note row; split helpers out if the file passes the CODING_RULES limits
  - `split_how.dart`: two-person quick choices replace the old presets
  - `split_request.dart`: `occurredOn` and `fileIds` in `buildSplitDraft`
  - `transaction_page.dart`: `_startSplit` opens the drawer
  - `mobile/lib/features/shell/shell_page.dart`: chooser
  - the Just paid and Today's cards callers
  - `group_page.dart`: Add expense
  - `answer_question.dart`
  - `alerts/payment_popup.dart`: popup host gets the new rows
- Create: `mobile/lib/features/splits/split_drawer.dart` (`Future<SplitResult?> showSplitDrawer(BuildContext, SplitNewArgs, {Expense? editing})`)
- Test: `mobile/test/features/splits/split_drawer_test.dart`; update `split_how_test.dart` and `split_form_test.dart`

**Interfaces:**
- Consumes: Task 10 `setSplitShare`, `clearSplitShare`, `txnForSplit`; Task 11 `SplitSaved(expense)`, `updateSplit` and `SplitRequest.occurredOn`.
- Produces:
  - `showSplitDrawer(context, args, {Expense? editing})`
  - `SplitNewArgs` gains `DateTime? occurredOn` (defaults to the payment's IST date for a txn, else today)
  - `SplitForm` gains `Expense? editing`
  - `linkShare(engine, {int? txnId, required Expense saved, required String meId})`: if `saved.payerUserId == meId && !saved.deleted`, call `setSplitShare(txnId ?? await txnForSplit(saved.id), …)` with the user's share (0 if absent); else `clearSplitShare` on the linked txn if any. It is called after every create, edit and delete.

**Behaviour:**
- **Chooser order:** groups and people ordered by most recent split use (the snapshot keeps `lastUsedAt` per group and person; Claude's call). The default plan is "You paid, split equally".
- **Date row:** "Today", "Yesterday", or `d MMM` (and `d MMM yyyy` if another year). Tap opens `showDatePicker` with last date IST today and first date 2000-01-01.
- **Note row:** "Add note" opens an inline text field, max 1000. The photo half of that row comes in Task 9.
- **Quick choices:** when the people chosen are exactly 2 (me plus one), `SplitHow` shows four `ChoiceChip`s first. Copy (`l10n`) is exact:
  - "You paid, split equally"
  - "You are owed the full amount"
  - "`{name}` paid, split equally"
  - "`{name}` is owed the full amount"

  Then a "More ways" divider and the existing tabs. One tap applies the choice and returns to the form.
- **Editing:** the drawer is prefilled from the `Expense`, with title "Edit split". Save calls `updateSplit`, with no ticket and no countdown.
- **Routing:** every in-app entry listed in the files opens `showSplitDrawer`. `Routes.splitNew` stays registered (deep-link fallback) and renders the same form with host page.

- [ ] **Step 1: Write failing widget tests:**
  - `drawer opens from transaction page Split this with amount and payment date`
  - `two people shows four quick choices; tapping "Rahul is owed the full amount" sets payer Rahul and my share = total`
  - `three people shows no quick choices`
  - `date row changes occurredOn sent to server`
  - `note sent`
  - `save from txn I paid calls setSplitShare with my share`
  - `save where someone else paid does not link`
  - `split edit from detail updates the linked txn share`
  - `delete clears the share`
  - `edit does not request a ticket`
  - `chooser lists recently used group first`
- [ ] **Step 2:** Run `flutter test test/features/splits/split_drawer_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/splits test/features/transaction test/features/alerts` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): split drawer from every payment, date, note, quick two-person choices`.

### Task 7: Swipe to split and "Your share" on payments

**Files:**
- Create: `mobile/lib/features/transaction/swipe_to_split.dart`
- Modify: `transaction_row.dart` (wrap eligible rows; show a split glyph plus "of ₹{paid}" when `myShare != null`) and `transaction_page.dart` (wrap the amount card; "Your share ₹X of ₹Y · {group}" line that opens the split detail from Task 8 via `showSplitDetail(context, splitId)`; until Task 8 lands, open the drawer in edit mode)
- Test: `mobile/test/features/transaction/swipe_to_split_test.dart`

**Interfaces:**
- Consumes: `showSplitDrawer` (Task 6) and `LedgerEntry.myShare`, `paidAmount`, `splitId` (Task 10).
- Produces: `SwipeToSplit({required Widget child, required bool enabled, required VoidCallback onSplit})`.

**Behaviour:**
- **Detection:** `GestureDetector.onHorizontalDrag*` starts only after a horizontal slop of 18 logical px, with |dx| > 2·|dy|. Otherwise the vertical scroll wins.
- **Leftward drag:** the child translates and reveals a teal (`accent` token) panel at the right with the split icon and "Split". At ≥ 30% width, or a fling with velocity < -700 px/s, it gives `HapticFeedback.lightImpact`, springs back and calls `onSplit`.
- **Rightward drag:** nothing.
- **Eligible:** a debit that is not excluded, not a transfer, not a linked-group row, and has no `splitId` already (a split payment opens the detail on tap instead).
- **Semantics:** `customSemanticsActions: {CustomSemanticsAction(label: l10n.split): onSplit}`.
- **Totals:** the row amount shows the effective amount (your share), so the list sums match Home totals.

- [ ] **Step 1: Write failing widget tests:**
  - `left swipe past 30% opens drawer`
  - `short left swipe springs back without opening`
  - `fling opens`
  - `vertical drag scrolls, does not open drawer`
  - `right drag does nothing`
  - `credit row has no swipe`
  - `split row shows share and "of ₹5,000"`
  - `transaction page shows Your share line`
  - `semantics action Split opens drawer`
- [ ] **Step 2:** Run `flutter test test/features/transaction/swipe_to_split_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/transaction test/features/transactions` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(transactions): swipe left to split; payments show your share`.

### Task 8: Group management and split detail

**Files:**
- Create:
  - `mobile/lib/features/splits/group_settings_sheet.dart`
  - `mobile/lib/features/splits/split_detail_sheet.dart` (`showSplitDetail(context, splitId)`)
  - `mobile/lib/features/splits/group_avatar.dart`
- Modify: `group_page.dart` (header avatar plus settings icon; expenses paged through `expenses(groupId, before)` with an infinite list; deleted rows hidden; tap opens detail), `splits_page.dart` and `person_page.dart` (avatars, detail on tap)
- Test: `mobile/test/features/splits/group_settings_test.dart` and `mobile/test/features/splits/split_detail_test.dart`

**Interfaces:**
- Consumes: Task 11 repository methods; Task 6 `showSplitDrawer(editing:)`; Task 6 `linkShare`.
- Produces: `GroupAvatar({required String groupId, String? photoFileId, required double size})` (photo via `FilesRepository.bytes`, else `Orb(id: groupId, size)`), and `showSplitDetail(BuildContext, String splitId)`.

**Behaviour:**
- **Settings sheet:**
  - name field (save on submit);
  - photo row (Task 9 fills in pick and upload; this task shows the avatar and "Remove photo" when set);
  - members with a remove icon, confirmed with a dialog naming the person; on `BalanceNotSettled` it shows "{name} has an unsettled balance in this group. Settle up first.";
  - pending invites with "Cancel";
  - "Add people" (Task 14 wires the sheet; until then hidden);
  - "Leave group" (confirm);
  - "Delete group" (confirm; on 409 "Everyone must be settled up before the group can be deleted.").
- **After leave or delete:** pop to the Splits tab and refresh.
- **Split detail sheet:**
  - amount, note, date, payer, a share per person, "Added by {name} · {date}", photos (Task 9), "Edited by {name}" if `updatedBy`;
  - actions Edit (drawer, editing) and Delete (confirm, then `deleteSplit`, then `linkShare` to clear);
  - a deleted split shows "Deleted by {name}" and no actions.

- [ ] **Step 1: Write failing widget tests:**
  - `rename saves`
  - `remove member confirm then removed`
  - `remove member with balance shows settle-up message`
  - `delete group 409 shows message`
  - `leave pops to splits`
  - `group list pages on scroll`
  - `detail shows Added by and Edit opens drawer prefilled`
  - `delete from detail calls deleteSplit and clears share`
  - `deleted split shows Deleted by and no actions`
  - `group without photo shows orb`
- [ ] **Step 2:** Run the two test files. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/splits` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): manage groups, split detail with edit and delete`.

### Task 9: Photos in the app

**Files:**
- Create: `mobile/lib/features/splits/photo_picker.dart` (`Future<Uint8List?> pickPhoto(BuildContext, {required bool square})`: a sheet with "Take photo" and "Choose from gallery" through `image_picker` `pickImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 80)`; a group photo uses maxWidth/maxHeight 512) and `mobile/lib/features/splits/split_photos_row.dart`
- Modify: `split_form.dart` (photos in the note row: up to 4 thumbs, upload on pick with a progress ring, Save waits for uploads, remove an x per thumb), `group_settings_sheet.dart` and `new_group_page.dart` (photo pick, upload, `setGroupPhoto` / `createGroup(photoFileId)`), `split_detail_sheet.dart` (thumbs; tap opens a full-screen `InteractiveViewer`), `split_snapshot.dart` (keep `photoFileId` per group), `mobile/ios/Runner/Info.plist` (`NSPhotoLibraryUsageDescription`: "Fincy uses photos you choose for group pictures and bill receipts."; update `NSCameraUsageDescription`: "Fincy uses the camera to scan payment QR codes and to photograph bills and receipts for splits.")
- Test: `mobile/test/features/splits/photos_test.dart`

**Interfaces:**
- Consumes: `FilesRepository` (Task 11) and `GroupAvatar` (Task 8).
- Produces: `pickPhoto` and `SplitPhotosRow({required List<String> fileIds, required ValueChanged<List<String>> onChanged})`.

**Behaviour:**
- **Upload failure:** the thumb shows a retry icon, and Save is blocked with "A photo didn't upload. Retry or remove it." Picking more than 4 is prevented (the add tile hides at 4).
- **Android manifest:** no new permission. Confirm the merged manifest keeps `CAMERA` removed; `image_picker` uses the system camera intent.

- [ ] **Step 1: Write failing tests** (inject the picker and a fake files repository):
  - `picked photo uploads and fileId is sent on save`
  - `save waits for in-flight upload`
  - `failed upload blocks save with message`
  - `fifth photo tile hidden`
  - `group photo set from settings`
  - `new group with photo sends photoFileId`
  - `detail thumb opens viewer`
- [ ] **Step 2:** Run `flutter test test/features/splits/photos_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/splits` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): photos on splits and groups`.

### Task 12: Owed to you this month

**Files:**
- Modify: `mobile/lib/features/splits/splits_page.dart` (header figures) and `mobile/lib/features/home/home_page.dart` (chip under the month total card)
- Test: `mobile/test/features/splits/owed_summary_test.dart`

**Interfaces:**
- Consumes: `balanceSummaryProvider` (Task 11).

**Behaviour:**
- **Splits header:** "Owed to you" `₹owedToYou`, "Lent this month" `₹lentThisMonth`, and "You owe ₹youOwe" only when > 0. Local pending-people amounts (legacy #21 entries) are still added to "Owed to you", as today.
- **Home chip:** "Owed to you ₹X" when X > 0. Tap goes to the Splits tab. It is hidden on error or while loading; it never shows a stale value (#95).

- [ ] **Step 1: Write failing tests:**
  - `splits header shows owed, lent this month, hides you owe at 0`
  - `home chip shows when owed > 0 and opens splits`
  - `home chip hidden on error`
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/splits test/features/home`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): owed to you and lent this month`.

### Task 13: Tab order in Settings

**Files:**
- Create: `mobile/lib/app/tab_order.dart` (`tabOrderProvider`: a `Notifier<List<int>>` with `set(List<int>)` and `reset()`, persisted via `keyStoreProvider` key `tab_order` as `"0,1,2,3"`) and `mobile/lib/features/profile/tab_order_page.dart`
- Modify: `mobile/lib/features/shell/fincy_nav_bar.dart` (render in order; map position to branch), `shell_page.dart` (`_goTab` takes a branch index), `mobile/lib/app/router.dart` (initial location is the first tab's branch path), `settings_pages.dart` (Appearance row "Tab order" and section `tab-order`)
- Test: `mobile/test/features/profile/tab_order_test.dart`

**Interfaces:**
- Produces: `tabOrderProvider`, and `const tabBranchPaths = ['/home','/insights','/budgets','/splits']` in `tab_order.dart` (router uses it).

**Behaviour:**
- **Stored value:** valid only if it is a permutation of 0..3. Otherwise use the default `[0,1,2,3]`.
- **Page:** a `ReorderableListView` with a drag handle per row (icon plus label as in the nav bar) and "Reset to default". Changes apply at once.

- [ ] **Step 1: Write failing tests:**
  - `default order matches today`
  - `reorder persists and nav bar shows new order`
  - `tap on moved tab opens its branch`
  - `invalid stored value falls back to default`
  - `reset restores default`
  - `app opens on first tab in order`
- [ ] **Step 2:** Run `flutter test test/features/profile/tab_order_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/features/shell test/features/profile test/app`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(settings): choose the order of the bottom tabs`.

### Task 14: People and invites in the app

**Files:**
- Create:
  - `mobile/lib/features/splits/add_person_sheet.dart`
  - `mobile/lib/features/splits/invite_to_fincy_sheet.dart`
  - `mobile/lib/features/splits/invites_card.dart`
  - `mobile/lib/features/splits/phone_number.dart` (`String? normalizeIndianPhone(String raw)`, the same rules as Task 4)
- Modify:
  - `split_form.dart`: "+ Person" opens `AddPersonSheet`
  - `split_request.dart`: new `SplitBlock.needsJoin` when any pending person is in the draft; legacy pending entries stay readable
  - `new_group_page.dart`: members via `AddPersonSheet`; Fincy users become invites
  - `group_settings_sheet.dart`: "Add people"
  - `splits_page.dart`: invites card on top
  - `home_page.dart`: slim invites banner
  - `share_text.dart`: invite message
  - `mobile/pubspec.yaml`: `flutter_native_contact_picker`, pinned to the exact current version; check pub.dev and context7
- Test: `mobile/test/features/splits/add_person_test.dart`, `invite_to_fincy_test.dart` and `invites_card_test.dart`

**Interfaces:**
- Consumes: `PeopleRepository` and `invitesProvider` (Task 11).
- Produces: `Future<PickedPerson?> showAddPersonSheet(context, {String? groupId})`, where `PickedPerson` is sealed: `FincyPerson(Member, invited: bool)` or `LocalPerson(PendingMember)`; and `showInviteToFincy(context, {required String name, required String phone})`.

**Behaviour:**
- **Sheet:**
  - search field over known people (server people plus pending people);
  - "Pick from contacts" (system picker; a contact with several numbers shows a number chooser);
  - "Type a number" (name plus phone; validated with `normalizeIndianPhone`);
  - the note line, exact: "Fincy checks the number you pick to see if they're on Fincy. Numbers of people not on Fincy stay on your phone."
- **On Fincy:** with `groupId`, `inviteToGroup`; without, `requestConnection`. Shows "Invite sent to {name}. They'll join once they accept." `ReinviteTooSoon` shows "{name} declined recently. Try again tomorrow."
- **Not on Fincy:** save to `pending_people`, then open `InviteToFincySheet`.
- **InviteToFincySheet:**
  - message, exact: "Hi {name}! {me} uses Fincy to split bills and track spending. Join me on Fincy: {link}";
  - link: `https://deepanshutyagi2004.github.io/fincy/?ref={referralCode}`, or without `?ref` if there is no code;
  - rows: SMS (`sms:{e164}?body={encoded}`), WhatsApp (`https://wa.me/{digits}?text={encoded}`; falls back to the share sheet when `canLaunchUrl` is false), More apps (`share_plus`), Copy message (clipboard plus snackbar "Message copied").
- **needsJoin block text:** "{name} needs to join Fincy first. Invite them." with an "Invite" action opening `InviteToFincySheet`.
- **Invites card:** rows "{inviter} added you to {group}" or "{inviter} wants to split with you", with Accept / Reject. Accept refreshes groups, the snapshot and balances. The Home banner reads "{n} split invite(s)" and opens the Splits tab.

- [ ] **Step 1: Write failing tests** (inject the contact picker and the URL launcher):
  - `normalizeIndianPhone formats`
  - `picked Fincy contact sends group invite and shows sent message`
  - `non-Fincy contact saved locally and invite sheet opens`
  - `SMS row launches sms: with encoded body`
  - `WhatsApp falls back to share when not installed`
  - `copy puts message on clipboard`
  - `draft with pending person blocked needsJoin`
  - `invites card accept calls accept and refreshes`
  - `reject removes row`
  - `home banner count`
  - `new group members become invites`
- [ ] **Step 2:** Run the three test files. Expected: FAIL.
- [ ] **Step 3:** Implement. Android and iOS need no new permission (the system picker); confirm the merged manifest has no `READ_CONTACTS`.
- [ ] **Step 4:** Run `flutter test test/features/splits test/features/home` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(splits): add people from contacts, invites with accept and reject, invite to Fincy`.

### Task 15: Push notifications in the app

**Files:**
- Create: `mobile/lib/app/push.dart` (`PushService`: init after sign-in, token register and refresh, unregister on sign-out, foreground handler, tap routing)
- Modify:
  - `mobile/pubspec.yaml`: `firebase_messaging`, a version compatible with `firebase_core ^5.1.0`; check context7
  - `mobile/lib/app/app.dart`: start `PushService` when signed in
  - sign-out path: unregister
  - `settings_pages.dart`: Notifications › "Split updates" switch backed by `PeopleRepository.setSplitPush` and `GET /me splitPush`
  - Android: channel `splits` ("Splits", default importance) created at start
  - iOS: `Runner.entitlements` `aps-environment`, `UIBackgroundModes` `remote-notification` in Info.plist
- Test: `mobile/test/app/push_test.dart`

**Interfaces:**
- Consumes: `PeopleRepository.registerPushToken`, `unregisterPushToken` and `setSplitPush`; `showSplitDetail` (Task 8); the invites card (Task 14).
- Produces: `PushService` with a testable `routeFor(Map<String, String> data) -> String?` (go_router location): `invite` and `invite_accepted` go to `/splits`; `split_*` go to `/splits/group/{groupId}` or the person page, then open the detail; `settlement` goes to `/splits`.

**Behaviour:**
- **Foreground message:** invalidate `invitesProvider`, `balanceSummaryProvider` and group providers, and show the Fincy snackbar with the notification body.
- **Permission:** Android 13+ `POST_NOTIFICATIONS` is already requested for payment alerts. Do not ask again here. iOS: request authorisation the first time the user opens the Splits tab.

- [ ] **Step 1: Write failing tests** (fake messaging adapter):
  - `token registered after sign-in and on refresh`
  - `unregistered on sign-out`
  - `routeFor maps each kind`
  - `foreground message refreshes invites and shows snackbar`
  - `split updates switch calls setSplitPush`
- [ ] **Step 2:** Run `flutter test test/app/push_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test test/app test/features/profile` and `flutter analyze --fatal-infos`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(push): split notifications in the app`.

### Task 16: Docs and compliance (controller)

**Files:**
- Modify:
  - `docs/ARCHITECTURE.md`: splits API, files and BlobStore, push, engine `splitShare`, tab order
  - `docs/SECURITY.md`: file access rules, S3 private plus SSE, lookup rate limits and no logging, push tokens
  - `docs/GOOGLE_PLAY_COMPLIANCE.md`: system contact picker without the permission, photo picker, system camera, FCM; Data safety: phone number (ephemeral), photos, device IDs
  - `docs/COMMON_FOOTSHOTS.md`: share is a decision; no select-all invites; edit must relink share
  - `docs/REVIEW_CHECKLIST.md` and `docs/TESTING_CHECKLIST.md`: splits drawer, swipe, invites, files
  - `docs/STATUS.md`:
    - Waiting on owner: APNs key plus Firebase iOS push; S3 bucket in ap-south-1; DPDP counsel review of the lookup and the invite message; privacy policy and Data safety updates; device check
  - `site/` privacy draft: contacts lookup, photos, push
- [ ] **Step 1:** Write the updates (short and factual).
- [ ] **Step 2:** Run the full suite from the root: `npm run analyze && npm run typecheck && npm test`. Expected: all green.
- [ ] **Step 3:** Commit `docs: splits full feature, compliance and status`.

## Final

The whole-branch review runs on Opus: cross-screen consistency (amounts on row, page, Home and Insights agree; every split entry opens the same drawer), privacy, and money math. Then use `superpowers:finishing-a-development-branch`.
