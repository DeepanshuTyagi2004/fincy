import 'merchant_logos.g.dart';

/// The bundled logo asset for a merchant, or null when there is none. Logos
/// are bundled Simple Icons SVGs (`tool/gen_merchant_logos.dart`), never
/// fetched.
String? merchantLogoAsset(
  String? merchantId, {
  Set<String> bundled = bundledMerchantLogos,
}) => merchantId != null && bundled.contains(merchantId)
    ? 'assets/merchants/logos/$merchantId.svg'
    : null;
