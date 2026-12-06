import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// The Ed25519 public key (base64url, 32 bytes) that checks entitlement
/// tokens. Set per build with `--dart-define=FINCY_ENTITLEMENT_PUBLIC_KEY=...`.
/// The default is a placeholder that verifies nothing, so an unconfigured
/// build stays Free. The owner supplies the real key (spec §10); see
/// SECURITY.md §5.2.
const entitlementPublicKey = String.fromEnvironment(
  'FINCY_ENTITLEMENT_PUBLIC_KEY',
  defaultValue: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
);

/// How long a token still counts after its `exp` when the phone is offline.
const entitlementGrace = Duration(hours: 72);

/// A token whose signature, device and times were checked.
class VerifiedToken {
  const VerifiedToken({
    required this.expiresAt,
    required this.subject,
    this.issuedAt,
  });

  /// The `sub` claim: the Fincy user the token was issued to.
  final String subject;

  /// The `iat` claim (UTC), the backend's clock when it issued the token.
  final DateTime? issuedAt;

  /// The token's own `exp` (UTC).
  final DateTime expiresAt;

  /// Last instant the token keeps Premium, offline grace included.
  DateTime get graceEndsAt => expiresAt.add(entitlementGrace);
}

/// Checks a compact JWS (`header.payload.signature`, EdDSA) against
/// [publicKey]: the signature, the `dev` claim equal to [deviceId], a string
/// `sub` and a numeric `exp`. Returns null for anything wrong; never throws. Expiry is
/// left to the caller, which owns the grace rule.
Future<VerifiedToken?> verifyEntitlementToken(
  String token, {
  required List<int> publicKey,
  required String deviceId,
}) async {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final header =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[0]))))
            as Map<String, Object?>;
    if (header['alg'] != 'EdDSA') return null;
    final signature = base64Url.decode(base64Url.normalize(parts[2]));
    final ok = await Ed25519().verify(
      utf8.encode('${parts[0]}.${parts[1]}'),
      signature: Signature(
        signature,
        publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
      ),
    );
    if (!ok) return null;
    final claims =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
            as Map<String, Object?>;
    final exp = claims['exp'];
    final sub = claims['sub'];
    final iat = claims['iat'];
    if (claims['dev'] != deviceId || exp is! int || sub is! String) {
      return null;
    }
    DateTime utc(int seconds) =>
        DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    return VerifiedToken(
      expiresAt: utc(exp),
      subject: sub,
      issuedAt: iat is int ? utc(iat) : null,
    );
  } on Object {
    return null;
  }
}
