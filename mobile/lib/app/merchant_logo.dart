/// Merchants whose logo file is bundled at `assets/merchants/logos/<id>.png`.
/// Hand-kept: add the id here in the same change as the file, so a missing
/// asset is never requested. Logos are bundled, never fetched.
const bundledMerchantLogos = <String>{};

/// The bundled logo asset for a merchant, or null when there is none.
String? merchantLogoAsset(
  String? merchantId, {
  Set<String> bundled = bundledMerchantLogos,
}) => merchantId != null && bundled.contains(merchantId)
    ? 'assets/merchants/logos/$merchantId.png'
    : null;
