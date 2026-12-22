/** The smallest environment that `loadConfig` accepts in production. Fake values. */
export const PROD_ENV = {
  NODE_ENV: 'production',
  DATABASE_URL: 'postgres://u:p@h/db',
  JWT_PRIVATE_KEY: 'a',
  JWT_PUBLIC_KEY: 'b',
  REGISTRY_SALT: 's',
  REGISTRY_PEPPER: 'p'.repeat(32),
  TRUST_PROXY_HOPS: '1',
  BLOB_BUCKET: 'fincy-private',
  FIREBASE_PROJECT_ID: 'fincy',
  GOOGLE_PLAY_PACKAGE_NAME: 'app.fincy',
  GOOGLE_PLAY_SERVICE_ACCOUNT_JSON: '{}',
  ENTITLEMENT_PRIVATE_KEY: 'e',
};
