import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/diagnostics/scrub.dart';

void main() {
  test('removes phone numbers, ICCIDs and order numbers', () {
    final out = scrubPersonalData(
      'call +962791234567 or 079 123 4567, ICCID 8996201234567890123',
    );
    expect(out, isNot(contains('791234567')));
    expect(out, isNot(contains('123 4567')));
    expect(out, isNot(contains('8996201234567890123')));
    expect(out, contains('<number>'));
  });

  test('removes emails, bearer and Sanctum tokens', () {
    final out = scrubPersonalData(
      'omar@example.com sent Authorization: Bearer 12|abcdefghijklmnopqrstu '
      'and 7|AbCdEfGhIjKlMnOpQrStUv',
    );
    expect(out, isNot(contains('omar@example.com')));
    expect(out, isNot(contains('abcdefghijklmnopqrstu')));
    expect(out, isNot(contains('AbCdEfGhIjKlMnOpQrStUv')));
  });

  test('removes activation codes and long opaque tokens', () {
    final out = scrubPersonalData(
      r'code LPA:1$smdp.example.com$K2-1ABCD-XYZ fcm '
      'dQw4w9WgXcQ:APA91bHun4MxP5egoKMwt2KZFBaFUH',
    );
    expect(out, isNot(contains('smdp.example.com')));
    expect(out, isNot(contains('APA91bHun4MxP5egoKMwt2KZFBaFUH')));
  });

  test('removes the values of personal keys in maps and JSON', () {
    final map = scrubPersonalData(
      'Invalid user: {id: 5, name: Omar Hasan, phone: x, email: null}',
    );
    expect(map, isNot(contains('Omar Hasan')));
    expect(map, contains('name: <redacted>'));
    final json = scrubPersonalData('{"name":"Omar Hasan","locale":"ar"}');
    expect(json, isNot(contains('Omar Hasan')));
    expect(json, contains('"locale":"ar"'));
  });

  test('keeps ordinary error text readable', () {
    const text =
        "type 'Null' is not a subtype of type 'String' in type cast "
        '(error_code: server_error, route /esims/:id)';
    expect(scrubPersonalData(text), text);
  });
}
