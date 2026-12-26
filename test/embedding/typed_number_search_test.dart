import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/embedding/phone_identity.dart';

const _me = '@+12125550133:numberinbox.test';

void main() {
  test('a typed full number is searched as that number', () {
    for (final typed in ['+1 212 555 0124', ' +1 (212) 555-0124 ']) {
      expect(searchKeywordFor(typed, myUserId: _me), '+12125550124');
    }
  });

  test('it offers that person', () {
    expect(
      typedPhoneContact('+12125550124', myUserId: _me),
      '@+12125550124:numberinbox.test',
    );
  });

  test('my own number, a local number and text offer nobody', () {
    for (final typed in ['+12125550133', '0812345678', 'sara', '']) {
      expect(typedPhoneContact(typed, myUserId: _me), isNull, reason: typed);
    }
  });

  test('any other account searches exactly what was typed', () {
    expect(
      searchKeywordFor('+1 212 555 0124', myUserId: '@alice:server'),
      '+1 212 555 0124',
    );
    expect(
      typedPhoneContact('+12125550124', myUserId: '@alice:server'),
      isNull,
    );
  });
}
