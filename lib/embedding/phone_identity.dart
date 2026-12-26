import 'package:numberinbox_phone/numberinbox_phone.dart';

/// The chat address of a NumberInbox user is their phone number:
/// `@+12125550123:server`.
final _phoneMatrixId = RegExp(r'^@(\+\d+):(.+)$');

/// Whether [userId] is a phone-number chat address. Everything NumberInbox adds
/// to the chat applies only to such accounts.
bool isPhoneMatrixId(String? userId) =>
    userId != null && _phoneMatrixId.hasMatch(userId);

/// The phone number of the chat address [userId], or null.
String? phoneNumberOfMatrixId(String? userId) =>
    userId == null ? null : _phoneMatrixId.firstMatch(userId)?.group(1);

/// The chat address of [number] on the server of [myUserId].
///
/// Null unless I am a phone-number account and [number] is a complete, valid
/// number with its country code: no country is ever guessed.
String? phoneMatrixId(String number, {required String? myUserId}) {
  final server = myUserId == null
      ? null
      : _phoneMatrixId.firstMatch(myUserId)?.group(2);
  if (server == null) return null;
  final e164 = PhoneNumberParser().parseRecipientToE164(number.trim());
  return e164 == null ? null : '@$e164:$server';
}

/// What contact search looks for when [typed] is entered: a full number is
/// searched in the form chat addresses hold, anything else as typed.
String searchKeywordFor(String typed, {required String? myUserId}) {
  if (!isPhoneMatrixId(myUserId)) return typed;
  return PhoneNumberParser().parseRecipientToE164(typed.trim()) ?? typed;
}

/// The person a typed full number stands for. Null for my own number.
String? typedPhoneContact(String typed, {required String? myUserId}) {
  final matrixId = phoneMatrixId(typed, myUserId: myUserId);
  return matrixId == myUserId ? null : matrixId;
}
