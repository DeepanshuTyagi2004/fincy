import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import { balances } from './splits.service.js';

export type PersonLookup = { onFincy: false; self?: true } | { onFincy: true; userId: string; name: string; orbHue: string };

/**
 * A phone number as E.164, or 400 `bad_request`. Spaces, dashes and brackets are dropped.
 * Indian forms (`+91...`, `0...`, `91...`, bare 10 digits starting 6-9) become `+91` plus 10 digits;
 * any other `+` number of 8-15 digits is kept.
 */
export function normalizePhone(raw: string): string {
  const s = raw.replace(/[\s\-()]/g, '');
  if (/^\+91\d{10}$/.test(s)) return s;
  if (/^0\d{10}$/.test(s)) return `+91${s.slice(1)}`;
  if (/^91\d{10}$/.test(s)) return `+${s}`;
  if (/^[6-9]\d{9}$/.test(s)) return `+91${s}`;
  if (/^\+\d{8,15}$/.test(s)) return s;
  throw new HttpError(400, 'bad_request');
}

/**
 * Finds a live Fincy user by phone number. Deleted accounts read as not on Fincy. The caller's own number
 * reads as `{ onFincy: false, self: true }` so the app can say "that is you". The number is never logged. The route rate-limits per user.
 */
export async function lookupPerson(em: EntityManager, userId: string, rawPhone: string): Promise<PersonLookup> {
  const phone = normalizePhone(rawPhone);
  const [found] = (await em.execute('select id, name, orb_hue from users where phone_e164 = ? and deleted_at is null', [
    phone,
  ] as never[])) as unknown as { id: string; name: string; orb_hue: string }[];
  if (found === undefined) return { onFincy: false };
  if (found.id === userId) return { onFincy: false, self: true };
  return { onFincy: true, userId: found.id, name: found.name, orbHue: found.orb_hue };
}

export interface Person {
  userId: string;
  name: string;
  orbHue: string;
}

/**
 * Everyone the caller can split with: accepted connections, people in a current shared group, and people
 * with an open balance (live accounts only, never the caller). No phone numbers.
 */
export async function listPeople(em: EntityManager, userId: string): Promise<Person[]> {
  const owed = (await balances(em, userId)).map((b) => b.userId);
  const owedMarks = owed.length === 0 ? 'null' : owed.map(() => '?').join(', ');
  const found = (await em.execute(
    `select u.id, u.name, u.orb_hue from users u
      where u.deleted_at is null and u.id <> ?
        and (u.id in (${owedMarks})
          or exists (select 1 from connections c where (c.user_a_id = ? and c.user_b_id = u.id) or (c.user_b_id = ? and c.user_a_id = u.id))
          or exists (select 1 from group_members me join group_members other on other.group_id = me.group_id
                      join groups g on g.id = me.group_id
                      where me.user_id = ? and me.left_at is null and other.user_id = u.id and other.left_at is null and g.deleted_at is null))
      order by u.name, u.id`,
    [userId, ...owed, userId, userId, userId] as never[],
  )) as unknown as { id: string; name: string; orb_hue: string }[];
  return found.map((r) => ({ userId: r.id, name: r.name, orbHue: r.orb_hue }));
}
