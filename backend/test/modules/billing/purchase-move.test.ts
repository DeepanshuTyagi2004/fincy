import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { deleteAccount as softDelete } from '../../../src/modules/auth/auth.service.js';
import { createBillingService } from '../../../src/modules/billing/service.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { appleFixture, billingHarness, googleFixture, NOW, PACKAGE, type AppleFixture, type BillingHarness } from '../../support/billing.js';
import { interleave } from '../../support/race.js';
import { createDevice, createUser } from '../../support/users.js';

/** An App Store subscription keeps one id per Apple ID; it moves between Fincy accounts only as in DECISIONS #207. */
let h: BillingHarness;
let n = 0;

beforeAll(async () => {
  h = await billingHarness();
});
afterAll(() => h.close());

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => h.db.orm.em.fork().execute(query, params);
const fresh = async () => (await createUser(h.db.orm.em.fork())).id;
const day = 86_400_000;

async function postApple(userId: string, jws: string) {
  return request(h.app).post('/v1/purchases/apple').set('Authorization', await h.bearer(userId)).send({ signedTransactionInfo: jws });
}
const view = async (userId: string) =>
  (await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(userId))).body;
const ownerOf = async (id: string) => (await sql('select user_id from store_purchases where store_purchase_id = ?', [id]))[0].user_id;

const deleteAccount = (userId: string) => softDelete(h.db.orm.em.fork(), userId, cleanupDeletedAccount);

/** One Apple subscription. `buy` is what the store now says: whose token, and until when. */
function subscription() {
  const id = `move-${++n}`;
  const buy = (tokenOf: string, { status = 1, expiresAt = NOW.getTime() + 30 * day } = {}): AppleFixture => {
    const f = appleFixture('active', tokenOf);
    f.transaction.originalTransactionId = id;
    f.transaction.expiresDate = expiresAt;
    f.status = status;
    h.apple.add(`jws-${id}`, f);
    return f;
  };
  return { id, jws: `jws-${id}`, buy, lapse: (tokenOf: string) => buy(tokenOf, { status: 2, expiresAt: NOW.getTime() - day }) };
}
const hook = (id: string, type = 'DID_RENEW') => {
  const uuid = `move-note-${++n}`;
  h.apple.notifications.set(uuid, { uuid, type, originalTransactionId: id, eventTime: NOW });
  return request(h.app).post('/v1/webhooks/apple').send({ signedPayload: uuid });
};
const outcomes = async () => (await sql('select outcome from store_notifications order by created_at desc limit 1'))[0].outcome;

/** `a` holds a running subscription. */
async function held() {
  const a = await fresh();
  const s = subscription();
  s.buy(a);
  expect((await postApple(a, s.jws)).status).toBe(200);
  return { a, s };
}

describe('an App Store subscription and a second Fincy account', () => {
  it('moves when the old account is deleted, though the store still names it', async () => {
    const { a, s } = await held();
    await deleteAccount(a);
    const b = await fresh();
    const res = await postApple(b, s.jws);
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ premium: true, state: 'active' });
    expect(await ownerOf(s.id)).toBe(b);
    // Nothing is written back for the deleted account.
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [a]))[0].c).toBe(0);
    // Restore again, and a renewal that still carries the old token: both stay with the new owner.
    expect((await postApple(b, s.jws)).status).toBe(200);
    s.buy(a, { expiresAt: NOW.getTime() + 60 * day });
    expect((await hook(s.id)).status).toBe(204);
    expect(await outcomes()).toBe('applied');
    expect((await view(b)).expiresAt).toBe(new Date(NOW.getTime() + 60 * day).toISOString());

    // The new owner deletes too: the third account still gets it.
    await deleteAccount(b);
    const c = await fresh();
    expect((await postApple(c, s.jws)).status).toBe(200);
    expect(await ownerOf(s.id)).toBe(c);
  });

  it('stays when the deleted account’s subscription names some other live account', async () => {
    const { a, s } = await held();
    await deleteAccount(a);
    const [b, c] = [await fresh(), await fresh()];
    s.buy(c);
    expect((await postApple(b, s.jws)).status).toBe(409);
    s.buy('3f2b8c1e-0000-4000-8000-00000000dead');
    expect((await postApple(b, s.jws)).status).toBe(409);
    s.buy('not-an-id');
    expect((await postApple(b, s.jws)).status).toBe(409);
    expect(await ownerOf(s.id)).toBe(a);
  });

  it('stays with its owner while their period runs', async () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
    const { a, s } = await held();
    const b = await fresh();
    // Restoring on the same Apple ID: the store still names the owner.
    expect((await postApple(b, s.jws)).body.error).toBe('purchase_owned');
    // Even a change bought from the second account (an upgrade) does not take it, by any path.
    s.buy(b, { expiresAt: NOW.getTime() + 300 * day });
    expect((await postApple(b, s.jws)).body.error).toBe('purchase_owned');
    expect((await hook(s.id)).status).toBe(204);
    expect(await outcomes()).toBe('refused');
    expect(await ownerOf(s.id)).toBe(a);
    expect(await view(a)).toMatchObject({ premium: true, expiresAt: new Date(NOW.getTime() + 30 * day).toISOString() });
    expect((await view(b)).premium).toBe(false);
    warn.mockRestore();
  });

  it('a refund still ends the owner’s access, whoever’s token it carries', async () => {
    const { a, s } = await held();
    s.buy(await fresh(), { status: 5 });
    expect((await hook(s.id, 'REFUND')).status).toBe(204);
    expect((await view(a)).premium).toBe(false);
  });

  it('moves once the old period ended and the second account bought it again', async () => {
    const { a, s } = await held();
    s.lapse(a);
    await hook(s.id, 'EXPIRED');
    const b = await fresh();
    // Nothing new was bought: the lapsed subscription is still the old account's.
    expect((await postApple(b, s.jws)).status).toBe(409);
    s.buy(b);
    const res = await postApple(b, s.jws);
    expect(res.body).toMatchObject({ premium: true, state: 'active' });
    expect(await ownerOf(s.id)).toBe(b);
    expect(await view(a)).toMatchObject({ premium: false, state: 'expired' });
    const [event] = await sql("select reason, to_state from entitlement_events where user_id = ? order by created_at desc limit 1", [a]);
    expect(event).toEqual({ reason: 'purchase_moved', to_state: 'expired' });
    // The old account cannot take it back while the new period runs, and a late webhook goes to the new owner.
    expect((await postApple(a, s.jws)).status).toBe(409);
    expect((await hook(s.id)).status).toBe(204);
    expect((await view(a)).premium).toBe(false);
    expect((await view(b)).premium).toBe(true);
  });

  it('moves when the period ran out before any message said so', async () => {
    const { a, s } = await held();
    // Time passed: no webhook or job has marked the old rows yet.
    const past = new Date(NOW.getTime() - day);
    await sql('update store_purchases set expires_at = ? where store_purchase_id = ?', [past, s.id]);
    await sql('update entitlements set valid_until = ? where user_id = ?', [past, a]);
    const b = await fresh();
    s.buy(b);
    expect((await postApple(b, s.jws)).body).toMatchObject({ premium: true });
    expect(await view(a)).toMatchObject({ premium: false, state: 'expired' });
  });

  it('a refunded subscription bought again by the second account moves too', async () => {
    const { a, s } = await held();
    s.buy(a, { status: 5 });
    await hook(s.id, 'REFUND');
    const b = await fresh();
    const f = s.buy(b);
    f.transaction.purchaseDate = NOW.getTime() + 1000;
    expect((await postApple(b, s.jws)).body).toMatchObject({ premium: true });
    expect((await view(a)).premium).toBe(false);
  });

  it('the store’s message about the new purchase does not hand it to the old account first', async () => {
    const { a, s } = await held();
    s.lapse(a);
    await hook(s.id, 'EXPIRED');
    const b = await fresh();
    s.buy(b);
    expect((await hook(s.id, 'SUBSCRIBED')).status).toBe(204);
    expect((await view(a)).premium).toBe(false);
    expect((await postApple(b, s.jws)).body).toMatchObject({ premium: true });
  });

  it('nor does the daily reconcile', async () => {
    const { a, s } = await held();
    s.buy(a, { status: 3, expiresAt: NOW.getTime() - day });
    await hook(s.id, 'DID_FAIL_TO_RENEW');
    const b = await fresh();
    s.buy(b);
    await createBillingService({ config: h.config, verifiers: { play: h.play, apple: h.apple }, now: () => NOW }).reconcile(h.db.orm.em.fork());
    expect((await view(a)).premium).toBe(false);
    expect((await postApple(b, s.jws)).body).toMatchObject({ premium: true });
  });

  it('a webhook that read the row before the move applies to the new owner', async () => {
    const { a, s } = await held();
    s.lapse(a);
    await hook(s.id, 'EXPIRED');
    const b = await fresh();
    s.buy(b);
    const read = h.apple.getSnapshot.bind(h.apple);
    const spy = vi.spyOn(h.apple, 'getSnapshot').mockImplementationOnce(async (id) => {
      expect((await postApple(b, s.jws)).status).toBe(200);
      return read(id);
    });
    expect((await hook(s.id)).status).toBe(204);
    expect(await outcomes()).toBe('applied');
    expect((await view(a)).premium).toBe(false);
    expect((await view(b)).premium).toBe(true);
    spy.mockRestore();
  });

  it('two accounts presenting a deleted account’s subscription at once: exactly one gets it', async () => {
    const { a, s } = await held();
    await deleteAccount(a);
    const [b, c] = [await fresh(), await fresh()];
    const results = await Promise.all([postApple(b, s.jws), postApple(c, s.jws)]);
    expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
    expect([(await view(b)).premium, (await view(c)).premium].filter(Boolean)).toHaveLength(1);
  });

  // The move is held at the user's advisory lock: past the check that the claimant is live, nothing written yet.
  it('a move waits out a deletion of the account taking it over, which then erases what it wrote', async () => {
    const { a, s } = await held();
    s.lapse(a);
    await hook(s.id, 'EXPIRED');
    const b = await fresh();
    s.buy(b);
    const [res] = await interleave(
      h.db,
      { sql: 'select pg_advisory_xact_lock(hashtextextended(?, 0))', params: [`user:${b}`] },
      () => postApple(b, s.jws).then((r) => r),
      () => deleteAccount(b),
    );
    expect(res.status).toBe(200);
    const [row] = await sql('select user_id, account_link, raw_last_verified from store_purchases where store_purchase_id = ?', [s.id]);
    expect(row).toEqual({ user_id: b, account_link: null, raw_last_verified: null });
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [b]))[0].c).toBe(0);
  });

  // Held on the device row, the deletion has erased the user row and not committed.
  it('an account being deleted as it claims a subscription is refused', async () => {
    const { a, s } = await held();
    s.lapse(a);
    await hook(s.id, 'EXPIRED');
    const b = await fresh();
    await createDevice(h.db.orm.em.fork(), b);
    s.buy(b);
    const [, res] = await interleave(
      h.db,
      { sql: 'select 1 from devices where user_id = ? for update', params: [b] },
      () => deleteAccount(b),
      () => postApple(b, s.jws).then((r) => r),
    );
    expect(res.status).toBe(401);
    expect(await ownerOf(s.id)).toBe(a);
  });

  // Both rows exist already, so nothing is inserted: the old row is written before the new one is applied,
  // and the account has to be held before that.
  it('an upgrade waits out a deletion of its account', async () => {
    const u = await fresh();
    const [old, next] = [`up-old-${++n}`, `up-new-${++n}`];
    const post = async (purchaseToken: string) =>
      request(h.app)
        .post('/v1/purchases/google')
        .set('Authorization', await h.bearer(u))
        .send({ productId: 'premium_monthly', purchaseToken });
    for (const token of [old, next]) {
      h.play.subs.set(token, googleFixture('active', u));
      expect((await post(token)).status).toBe(200);
    }
    h.play.subs.set(next, { ...googleFixture('active', u), linkedPurchaseToken: old });
    const [res] = await interleave(
      h.db,
      { sql: 'select pg_advisory_xact_lock(hashtextextended(?, 0))', params: [`user:${u}`] },
      () => post(next).then((r) => r),
      () => deleteAccount(u),
    );
    expect(res.status).toBe(200);
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [u]))[0].c).toBe(0);
    expect((await sql('select count(*)::int as c from store_purchases where user_id = ? and account_link is not null', [u]))[0].c).toBe(0);
  });

  // Held on the device row, the deletion has erased the user row and not committed.
  it.each(['a new purchase', 'an upgrade'])('a deleted account takes nothing from %s posted during its deletion', async (what) => {
    const u = await fresh();
    await createDevice(h.db.orm.em.fork(), u);
    const [old, next] = [`gone-old-${++n}`, `gone-new-${++n}`];
    const post = async (purchaseToken: string) =>
      request(h.app)
        .post('/v1/purchases/google')
        .set('Authorization', await h.bearer(u))
        .send({ productId: 'premium_monthly', purchaseToken });
    h.play.subs.set(old, googleFixture('active', u));
    if (what === 'an upgrade') expect((await post(old)).status).toBe(200);
    h.play.subs.set(next, {
      ...googleFixture('active', u),
      acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
      ...(what === 'an upgrade' ? { linkedPurchaseToken: old } : {}),
    });
    const [, res] = await interleave(
      h.db,
      { sql: 'select 1 from devices where user_id = ? for update', params: [u] },
      () => deleteAccount(u),
      () => post(next).then((r) => r),
    );
    expect(res.status).toBe(401);
    const nothing = async () => {
      expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [u]))[0].c).toBe(0);
      expect((await sql('select count(*)::int as c from store_purchases where store_purchase_id = ?', [next]))[0].c).toBe(0);
      // Never acknowledged, so Google refunds it.
      expect(h.play.acked).not.toContain(next);
    };
    await nothing();
    // Google's own message about it changes nothing either.
    const data = Buffer.from(JSON.stringify({ packageName: PACKAGE, subscriptionNotification: { purchaseToken: next } })).toString('base64');
    await createBillingService({ config: h.config, verifiers: { play: h.play, apple: h.apple }, now: () => NOW }).googleRtdn(h.db.orm.em.fork(), {
      message: { messageId: `gone-${next}`, data },
    });
    expect(await outcomes()).toBe('unknown_purchase');
    await nothing();
  });

  it('a Google purchase never moves', async () => {
    const [a, b] = [await fresh(), await fresh()];
    const t = `move-google-${++n}`;
    const post = async (userId: string) =>
      request(h.app)
        .post('/v1/purchases/google')
        .set('Authorization', await h.bearer(userId))
        .send({ productId: 'premium_monthly', purchaseToken: t });
    h.play.subs.set(t, googleFixture('expired', a));
    expect((await post(a)).status).toBe(200);
    await deleteAccount(a);
    h.play.subs.set(t, googleFixture('active', b));
    expect((await post(b)).status).toBe(409);
  });
});
