// Removes personal data from text before it leaves the phone in a crash
// report.

/// Keys whose values are personal or secret, in `key: value`, `key=value`
/// and `"key": "value"` forms (a `Map.toString()`, a JSON dump, a URL query).
const List<String> _secretKeys = [
  'name',
  'first_name',
  'last_name',
  'full_name',
  'phone',
  'phone_number',
  'email',
  'token',
  'access_token',
  'fcm_token',
  'password',
  'password_confirmation',
  'otp',
  'code',
  'iccid',
  'activation_code',
  'lpa',
  'smdp_address',
  'matching_id',
  'qr_code',
  'authorization',
];

final RegExp _keyValue = RegExp(
  '(["\']?)\\b(${_secretKeys.join('|')})\\b\\1(\\s*[:=]\\s*)'
  '("[^"]*"|\'[^\']*\'|[^,;&}\\]\\s][^,;&}\\]\\n]*)',
  caseSensitive: false,
);

final RegExp _bearer = RegExp(r'Bearer\s+\S+', caseSensitive: false);

final RegExp _email = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+');

/// `LPA:1$smdp.example.com$MATCHING-ID` activation codes.
final RegExp _lpa = RegExp(r'LPA:\S+', caseSensitive: false);

/// Sanctum tokens: `12|abcdef…`.
final RegExp _sanctum = RegExp(r'\b\d+\|[A-Za-z0-9]{16,}');

/// Phone numbers, ICCIDs, card and order numbers: 7 or more digits, maybe
/// with a leading `+` and single spaces or hyphens between them.
final RegExp _longNumber = RegExp(r'\+?\d(?:[ -]?\d){6,}');

/// Opaque strings of 32+ characters that have a digit (FCM and API tokens,
/// hashes). Long Dart identifiers have no digits, so they stay.
final RegExp _opaque = RegExp(r'[A-Za-z0-9_\-:]{32,}');

/// [text] with phone numbers, emails, tokens, ICCIDs, activation codes and
/// the values of personal keys replaced by placeholders.
///
/// A safety net for exception messages, which may quote data (for example
/// a `FormatException` that prints the JSON it couldn't read). Names in free
/// text can't be recognised, so code that reports errors must still avoid
/// putting personal data in messages.
String scrubPersonalData(String text) {
  return text
      .replaceAllMapped(
        _keyValue,
        (m) => '${m[1]}${m[2]}${m[1]}${m[3]}<redacted>',
      )
      .replaceAll(_bearer, 'Bearer <token>')
      .replaceAll(_lpa, '<activation-code>')
      .replaceAll(_email, '<email>')
      .replaceAll(_sanctum, '<token>')
      .replaceAllMapped(
        _opaque,
        (m) => RegExp(r'\d').hasMatch(m[0]!) ? '<redacted>' : m[0]!,
      )
      .replaceAll(_longNumber, '<number>');
}
