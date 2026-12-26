import 'dart:async';

import 'package:flutter_contacts/flutter_contacts.dart' as device;
import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/data/contact/sources/phonebook_source.dart';
import 'package:twake_chat/data/datasource/contact/contacts_provider.dart';
import 'package:twake_chat/data/hive/dto/contact/contact_hive_obj.dart';
import 'package:twake_chat/data/hive/extension/contact_hive_obj_extension.dart';
import 'package:twake_chat/domain/contact/sources/phonebook_resolver.dart';
import 'package:twake_chat/domain/model/contact/contact.dart';
import 'package:twake_chat/domain/model/extensions/contact/contact_extension.dart';
import 'package:twake_chat/domain/repository/contact/hive_contact_repository.dart';
import 'package:twake_chat/embedding/phone_number_resolver.dart';

const _me = '@+12125550133:numberinbox.test';

class _Phone implements ContactsProvider {
  List<device.Contact> contacts = [];
  Object? error;
  Completer<void>? gate;

  @override
  Future<List<device.Contact>> getAll({dynamic properties}) async {
    await gate?.future;
    if (error != null) throw error!;
    return contacts;
  }
}

/// Like the Hive box: saving never removes anything by itself, and a contact
/// comes back only with what the app's stored form keeps.
class _Store implements HiveContactRepository {
  final saved = <String, Contact>{};

  @override
  Future<List<Contact>> getThirdPartyContactByUserId(String userId) async => [
    for (final entry in saved.entries)
      if (entry.key.startsWith('$userId|')) entry.value,
  ];

  @override
  Future<void> saveThirdPartyContactsForUser(
    String userId,
    List<Contact> contacts,
  ) async {
    for (final contact in contacts) {
      saved['$userId|${contact.id}'] = ContactHiveObj.fromJson(
        contact.toHiveObj().toJson(),
      ).toContact();
    }
  }

  @override
  Future<void> deleteThirdPartyContactBox() async => saved.clear();
}

device.Contact _contact(String id, String name, List<String> numbers) =>
    device.Contact(
      id: id,
      displayName: name,
      phones: [for (final n in numbers) device.Phone(number: n)],
    );

class _Recording implements PhonebookResolver {
  final calls = <String>[];

  @override
  Future<void> resolve(String userId) async => calls.add('resolve $userId');

  @override
  Future<void> cancel() async => calls.add('cancel');
}

void main() {
  late _Phone phone;
  late _Store store;
  late PhoneNumberResolver resolver;

  setUp(() {
    phone = _Phone();
    store = _Store();
    resolver = PhoneNumberResolver(phone, store);
    localNumberContacts.value = null;
  });

  /// What the contact list is built from.
  Future<List<(String, String?, bool)>> chatContacts() async => [
    for (final value in await PhonebookSource(store).fetch(_me))
      (value.matrixId, value.value.displayName, value.value.active),
  ];

  test('each full number gets its chat address and is active', () async {
    phone.contacts = [
      _contact('1', 'Sara', ['+1 212 555 0124']),
    ];
    await resolver.resolve(_me);
    expect(await chatContacts(), [
      ('@+12125550124:numberinbox.test', 'Sara', true),
    ]);
    expect(localNumberContacts.value?.contacts, isEmpty);
  });

  test('a contact with two numbers gives two chat contacts', () async {
    phone.contacts = [
      _contact('1', 'Sara', ['+1 212 555 0124', '+66 81 234 5678']),
    ];
    await resolver.resolve(_me);
    expect((await chatContacts()).map((c) => c.$1), [
      '@+12125550124:numberinbox.test',
      '@+66812345678:numberinbox.test',
    ]);
  });

  test('a number without a country code is never guessed', () async {
    phone.contacts = [
      _contact('1', 'Local', ['081 234 5678', '0066 81 234 5678']),
    ];
    await resolver.resolve(_me);
    expect(await chatContacts(), isEmpty);
    expect(localNumberContacts.value?.userId, _me);
    expect(localNumberContacts.value?.contacts, const [
      LocalNumberContact(name: 'Local', number: '081 234 5678'),
      LocalNumberContact(name: 'Local', number: '0066 81 234 5678'),
    ]);
  });

  test('my own number, bad numbers and no numbers are left out', () async {
    phone.contacts = [
      _contact('1', 'Me', ['+1 212 555 0133']),
      _contact('2', 'Bad', ['+1 212', 'call me']),
      const device.Contact(id: '3', displayName: 'Mail only'),
    ];
    await resolver.resolve(_me);
    expect(await chatContacts(), isEmpty);
    expect(localNumberContacts.value?.contacts, isEmpty);
  });

  test('the same number saved twice is listed once', () async {
    phone.contacts = [
      _contact('1', 'Sara', ['+12125550124', '0812345678']),
      _contact('2', 'Sara', ['+1 212 555 0124', '0812345678']),
    ];
    await resolver.resolve(_me);
    expect(await chatContacts(), hasLength(1));
    expect(localNumberContacts.value?.contacts, hasLength(1));
  });

  test('a contact deleted from the phone disappears', () async {
    phone.contacts = [
      _contact('1', 'Sara', ['+12125550124']),
      _contact('2', 'Ann', ['+12125550125']),
    ];
    await resolver.resolve(_me);
    phone.contacts = [phone.contacts.last];
    await resolver.resolve(_me);
    expect((await chatContacts()).map((c) => c.$2), ['Ann']);
  });

  test('a failed read keeps what was saved', () async {
    phone.contacts = [
      _contact('1', 'Sara', ['+12125550124', '0812345678']),
    ];
    await resolver.resolve(_me);
    phone.error = StateError('no permission');
    await resolver.resolve(_me);
    expect(await chatContacts(), hasLength(1));
    expect(localNumberContacts.value?.contacts, hasLength(1));
  });

  test('a read that ends after sign-out is dropped', () async {
    phone
      ..contacts = [
        _contact('1', 'Sara', ['+12125550124', '0812345678']),
      ]
      ..gate = Completer();
    final reading = resolver.resolve(_me);
    await resolver.cancel();
    phone.gate!.complete();
    await reading;
    expect(await chatContacts(), isEmpty);
    expect(localNumberContacts.value, isNull);
  });

  test('sign-out empties the list of numbers without a country', () async {
    phone.contacts = [
      _contact('1', 'Local', ['0812345678']),
    ];
    await resolver.resolve(_me);
    await resolver.cancel();
    expect(localNumberContacts.value, isNull);
  });

  test('a phone-number account uses this, any other uses Twake', () async {
    final twake = _Recording();
    final phones = _Recording();
    final chooser = PhonebookResolverByAccount(phone: phones, other: twake);
    await chooser.resolve(_me);
    await chooser.resolve('@alice:server');
    await chooser.cancel();
    expect(phones.calls, ['resolve $_me', 'cancel']);
    expect(twake.calls, ['resolve @alice:server', 'cancel']);
  });
}
