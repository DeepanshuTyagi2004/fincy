import { describe, expect, it } from 'vitest';
import { noPremium } from '../../src/modules/ports.js';

describe('noPremium', () => {
  it('is never premium and cannot grant', async () => {
    const em = {} as never;
    expect(await noPremium.isPremium(em, 'u', new Date())).toBe(false);
    await expect(noPremium.grantReferral(em, 'u', 7)).rejects.toThrow('not wired');
  });
});
