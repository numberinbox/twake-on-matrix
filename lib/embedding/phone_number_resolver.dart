import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as device;
import 'package:matrix/matrix.dart' hide Contact;
import 'package:numberinbox_phone/numberinbox_phone.dart';
import 'package:twake_chat/data/datasource/contact/contacts_provider.dart';
import 'package:twake_chat/domain/contact/sources/phonebook_resolver.dart';
import 'package:twake_chat/domain/model/contact/contact.dart';
import 'package:twake_chat/domain/model/contact/third_party_status.dart';
import 'package:twake_chat/domain/repository/contact/hive_contact_repository.dart';
import 'package:twake_chat/embedding/phone_identity.dart';

/// A phone contact saved without a country code: which country it belongs to
/// is asked when the user picks it.
class LocalNumberContact extends Equatable {
  const LocalNumberContact({required this.name, required this.number});

  final String name;

  /// As saved on the phone.
  final String number;

  @override
  List<Object?> get props => [name, number];
}

/// The [LocalNumberContact]s of the account [userId], read from the phone.
/// Null before the first read and after sign-out.
final localNumberContacts =
    ValueNotifier<({String userId, List<LocalNumberContact> contacts})?>(null);

/// Turns the phone's contacts into chat contacts. A NumberInbox chat address is
/// the number itself, so nothing is looked up and nothing leaves the phone.
class PhoneNumberResolver implements PhonebookResolver {
  PhoneNumberResolver(this._phone, this._store);

  final ContactsProvider _phone;
  final HiveContactRepository _store;

  int _generation = 0;
  Future<void>? _running;

  @override
  Future<void> resolve(String userId) {
    final running = _running;
    if (running != null) return running;
    late final Future<void> reading;
    reading = _resolve(userId).whenComplete(() {
      if (identical(_running, reading)) _running = null;
    });
    return _running = reading;
  }

  @override
  Future<void> cancel() async {
    _generation++;
    _running = null;
    localNumberContacts.value = null;
  }

  Future<void> _resolve(String userId) async {
    final generation = _generation;
    try {
      final saved = await _phone.getAll(
        properties: device.ContactProperties.all,
      );
      if (generation != _generation) return;
      final (contacts, local) = _sort(saved, userId);
      localNumberContacts.value = (userId: userId, contacts: local);
      // Saving never removes: start over, so deleted contacts disappear.
      await _store.deleteThirdPartyContactBox();
      if (generation != _generation) return;
      await _store.saveThirdPartyContactsForUser(userId, contacts);
    } catch (exception, stackTrace) {
      // The type only: a failure can quote the contacts.
      Logs().e(
        'PhoneNumberResolver::resolve ${exception.runtimeType}',
        null,
        stackTrace,
      );
    }
  }

  (List<Contact>, List<LocalNumberContact>) _sort(
    List<device.Contact> saved,
    String userId,
  ) {
    final mine = phoneNumberOfMatrixId(userId);
    final parser = PhoneNumberParser();
    final contacts = <String, Contact>{};
    final local = <LocalNumberContact>{};
    for (final contact in saved) {
      final name = contact.displayName ?? '';
      for (final phone in contact.phones) {
        final number = phone.number.trim();
        final e164 = parser.parseRecipientToE164(number);
        if (e164 == null) {
          if (!number.startsWith('+') && isPhoneShaped(number)) {
            local.add(LocalNumberContact(name: name, number: number));
          }
          continue;
        }
        if (e164 == mine) continue;
        // One entry per number: the app keeps one chat address per contact.
        contacts.putIfAbsent(
          e164,
          () => Contact(
            id: e164,
            displayName: name,
            phoneNumbers: {
              PhoneNumber(
                number: e164,
                matrixId: phoneMatrixId(e164, myUserId: userId),
                status: ThirdPartyStatus.active,
              ),
            },
          ),
        );
      }
    }
    return (contacts.values.toList(), local.toList());
  }
}

/// Uses [phone] for a phone-number account and [other] (Twake's lookup) for any
/// other account.
class PhonebookResolverByAccount implements PhonebookResolver {
  PhonebookResolverByAccount({required this.phone, required this.other});

  final PhonebookResolver phone;
  final PhonebookResolver other;

  @override
  Future<void> resolve(String userId) =>
      (isPhoneMatrixId(userId) ? phone : other).resolve(userId);

  @override
  Future<void> cancel() async {
    await phone.cancel();
    await other.cancel();
  }
}
