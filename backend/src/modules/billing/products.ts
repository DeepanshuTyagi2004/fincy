/** Sellable products. Prices are integer paise; the store price is the truth, this is for display and tests. */
export const PRODUCTS = {
  premium_monthly: { pricePaise: 9900, periodDays: 30 },
  premium_yearly: { pricePaise: 79900, periodDays: 365 },
} as const;

export type ProductId = keyof typeof PRODUCTS;

export const TRIAL_DAYS = 7;
export const REFERRAL_DAYS = 30;

export function isKnownProduct(productId: string): productId is ProductId {
  return Object.hasOwn(PRODUCTS, productId);
}
