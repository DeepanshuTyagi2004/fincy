/// [raw] as a phone number in the form the server matches on, or null when it
/// is not a number. The same rules as the server's `normalizePhone`: spaces,
/// dashes and brackets are dropped; `+91` plus ten digits is kept; `0` plus ten
/// digits, `91` plus ten digits and a bare ten digits starting 6-9 become
/// `+91` plus ten digits; any other `+` and 8-15 digits is kept.
String? normalizeIndianPhone(String raw) {
  final s = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  if (RegExp(r'^\+91\d{10}$').hasMatch(s)) return s;
  if (RegExp(r'^0\d{10}$').hasMatch(s)) return '+91${s.substring(1)}';
  if (RegExp(r'^91\d{10}$').hasMatch(s)) return '+$s';
  if (RegExp(r'^[6-9]\d{9}$').hasMatch(s)) return '+91$s';
  if (RegExp(r'^\+\d{8,15}$').hasMatch(s)) return s;
  return null;
}
