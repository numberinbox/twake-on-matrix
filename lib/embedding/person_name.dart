import 'package:matrix/matrix.dart';
import 'package:twake_chat/embedding/phone_identity.dart';

/// The name the phone has for a number. The app around Chat gives it; Chat on
/// its own has none.
String? Function(String number)? hostPersonName;

/// Told when a country is chosen for a number [saved] without one.
void Function(String saved, String number)? hostCountryChosen;

/// The contact's name for a phone-number account, or null.
String? contactNameOf(String? matrixId) {
  final number = phoneNumberOfMatrixId(matrixId);
  return number == null ? null : hostPersonName?.call(number);
}

extension PersonUserName on User {
  /// The contact's name, else the one the SDK gives.
  String personDisplayname({
    MatrixLocalizations i18n = const MatrixDefaultLocalizations(),
  }) => contactNameOf(id) ?? calcDisplayname(i18n: i18n);
}

extension PersonRoomName on Room {
  /// A direct chat with no name of its own is called after the contact.
  String personRoomName([
    MatrixLocalizations i18n = const MatrixDefaultLocalizations(),
  ]) {
    // Only a number with a contact changes the name: nothing else is asked.
    final contact = contactNameOf(directChatMatrixID);
    if (contact != null &&
        name.isEmpty &&
        (canonicalAlias.localpart?.isEmpty ?? true)) {
      return contact;
    }
    return getLocalizedDisplayname(i18n);
  }
}
