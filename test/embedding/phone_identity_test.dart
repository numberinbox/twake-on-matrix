import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/embedding/phone_identity.dart';

void main() {
  const me = '@+12125550133:numberinbox.test';

  test('a full number is a chat address on my server', () {
    expect(
      phoneMatrixId('+1 (212) 555-0124', myUserId: me),
      '@+12125550124:numberinbox.test',
    );
  });

  test('a server with a port is kept', () {
    expect(
      phoneMatrixId('+12125550124', myUserId: '@+12125550133:host:8448'),
      '@+12125550124:host:8448',
    );
  });

  test('only a phone-number account has phone addresses', () {
    for (final other in ['@alice:server', '@12125550133:server', null, '']) {
      expect(isPhoneMatrixId(other), isFalse, reason: '$other');
      expect(phoneMatrixId('+12125550124', myUserId: other), isNull);
    }
    expect(isPhoneMatrixId(me), isTrue);
  });

  test('a number the shared parser refuses has no address', () {
    for (final number in ['0812345678', '+1 212', 'abc', '', '+1;212555']) {
      expect(phoneMatrixId(number, myUserId: me), isNull, reason: number);
    }
  });
}
