import { exportPKCS8, exportSPKI, generateKeyPair } from 'jose';

export interface TestKeys {
  privateKey: string;
  publicKey: string;
}

/** Ed25519 key pair as PEM strings, the same format as the JWT_* env vars. */
export async function generateTestKeys(): Promise<TestKeys> {
  const { privateKey, publicKey } = await generateKeyPair('EdDSA', { extractable: true });
  return { privateKey: await exportPKCS8(privateKey), publicKey: await exportSPKI(publicKey) };
}
