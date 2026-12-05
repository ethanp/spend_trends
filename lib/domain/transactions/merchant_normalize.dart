/// Merchant name normalization for finances matching / display.
String normalizeMerchant(String rawDescription) {
  final collapsed = rawDescription.trim().replaceAll(RegExp(r'\s+'), ' ');
  return collapsed.toUpperCase();
}
