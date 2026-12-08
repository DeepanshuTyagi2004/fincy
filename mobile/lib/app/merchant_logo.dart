import 'merchant_full_logos.g.dart';
import 'merchant_logos.g.dart';

export 'merchant_full_logos.g.dart' show FullLogo, bundledFullLogos;

/// The bundled one-colour logo asset for a merchant, or null when there is
/// none. These are Simple Icons SVGs (`tool/gen_merchant_logos.dart`), never
/// fetched.
String? merchantLogoAsset(
  String? merchantId, {
  Set<String> bundled = bundledMerchantLogos,
}) => merchantId != null && bundled.contains(merchantId)
    ? 'assets/merchants/logos/$merchantId.svg'
    : null;

/// The asset path of a merchant's original full-colour logo, or null (#114).
/// It wins over [merchantLogoAsset]; `tool/gen_full_logos.dart` bundles it.
String? merchantFullLogoAsset(
  String? merchantId, {
  Map<String, FullLogo> bundled = bundledFullLogos,
}) {
  final logo = merchantId == null ? null : bundled[merchantId];
  return logo == null
      ? null
      : 'assets/merchants/logos/full/$merchantId.${logo.ext}';
}
