import { describe, expect, it } from 'vitest';
import { maskPhone, toUserDto } from '../../../src/modules/users/user.dto.js';

const base = {
  id: 'u1',
  phoneE164: '+919876543210' as string | null,
  name: 'Asha',
  email: null as string | null,
  orbHue: 'violet' as const,
  language: 'en',
  registryOptIn: false,
  splitPush: true,
  createdAt: new Date('2026-12-06T10:00:00Z'),
};

describe('maskPhone', () => {
  it('masks an Indian number', () => expect(maskPhone('+919876543210')).toBe('+91 ••••• •3210'));
  it('returns null when absent', () => {
    expect(maskPhone(null)).toBeNull();
    expect(maskPhone('')).toBeNull();
  });
  it('masks a short number without country code', () => {
    expect(maskPhone('+12345')).toBe('•2345');
    expect(maskPhone('+1234')).toBe('1234');
  });
  it('keeps a longer country code', () => expect(maskPhone('+14155552671')).toBe('+1 ••••• •2671'));
});

describe('toUserDto', () => {
  it('maps fields, masks phone, ISO date, omits null email', () => {
    expect(toUserDto(base)).toEqual({
      id: 'u1',
      phone: '+91 ••••• •3210',
      name: 'Asha',
      orbHue: 'violet',
      language: 'en',
      registryOptIn: false,
      splitPush: true,
      createdAt: '2026-12-06T10:00:00.000Z',
    });
  });
  it('includes email and null phone when present/absent', () => {
    const dto = toUserDto({ ...base, phoneE164: null, email: 'a@b.co' });
    expect(dto.phone).toBeNull();
    expect(dto.email).toBe('a@b.co');
  });
});
