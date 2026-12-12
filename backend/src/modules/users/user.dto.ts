import type { ORB_HUES } from './user.entity.js';

export interface User {
  id: string;
  phone: string | null;
  name: string;
  email?: string;
  orbHue: (typeof ORB_HUES)[number];
  language: string;
  registryOptIn: boolean;
  splitPush: boolean;
  createdAt: string;
}

type UserRow = Omit<User, 'phone' | 'email' | 'createdAt'> & {
  phoneE164: string | null;
  email: string | null;
  createdAt: Date;
};

/**
 * `+919876543210` -> `+91 ••••• •3210`. Keeps the country code (digits beyond
 * a 10-digit national number) and the last 4 digits. Shorter numbers show
 * only the last 4 and no country code.
 */
export function maskPhone(e164: string | null): string | null {
  if (!e164) return null;
  const digits = e164.replace(/\D/g, '');
  const last4 = digits.slice(-4);
  const national = Math.min(digits.length, 10);
  const cc = digits.slice(0, digits.length - national);
  const hidden = Math.max(national - 4, 0);
  const tail = `${hidden ? '•' : ''}${last4}`;
  return [cc && `+${cc}`, '•'.repeat(Math.max(hidden - 1, 0)), tail].filter(Boolean).join(' ');
}

export function toUserDto(user: UserRow): User {
  return {
    id: user.id,
    phone: maskPhone(user.phoneE164),
    name: user.name,
    ...(user.email ? { email: user.email } : {}),
    orbHue: user.orbHue,
    language: user.language,
    registryOptIn: user.registryOptIn,
    splitPush: user.splitPush,
    createdAt: user.createdAt.toISOString(),
  };
}
