import 'merchant_full_logos.g.dart';
import 'merchant_logos.g.dart';

export 'merchant_full_logos.g.dart' show FullLogo, bundledFullLogos;

/// Merchants that show another merchant's logo: one brand split into two
/// directory entries (Amazon Pay pays others, so it is its own merchant).
const _logoOf = {'amazon_pay': 'amazon'};

String? _logoId(String? merchantId) => _logoOf[merchantId] ?? merchantId;

/// The bundled one-colour logo asset for a merchant, or null when there is
/// none. These are Simple Icons SVGs (`tool/gen_merchant_logos.dart`), never
/// fetched.
String? merchantLogoAsset(
  String? merchantId, {
  Set<String> bundled = bundledMerchantLogos,
}) {
  final id = _logoId(merchantId);
  return id != null && bundled.contains(id)
      ? 'assets/merchants/logos/$id.svg'
      : null;
}

/// The asset path of a merchant's original full-colour logo, or null (#114).
/// It wins over [merchantLogoAsset]; `tool/gen_full_logos.dart` bundles it.
String? merchantFullLogoAsset(
  String? merchantId, {
  Map<String, FullLogo> bundled = bundledFullLogos,
}) {
  final id = _logoId(merchantId);
  final logo = id == null ? null : bundled[id];
  return logo == null ? null : 'assets/merchants/logos/full/$id.${logo.ext}';
}
