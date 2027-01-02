import 'package:twake_chat/embedding/person_name.dart';
import 'package:flutter/material.dart';
import 'package:numberinbox_phone/numberinbox_phone.dart';
import 'package:twake_chat/embedding/phone_identity.dart';
import 'package:twake_chat/embedding/phone_number_resolver.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/presentation/model/contact/presentation_contact.dart';

final _numberSearch = RegExp(r'^[\d\s().+-]+$');
final _notDigit = RegExp(r'\D');

/// The numbers without a country code to show for the account [userId] when
/// [typed] is searched: the saved ones that match, or else the typed number
/// itself when it looks like one.
List<LocalNumberContact> visibleLocalNumbers(String? userId, String typed) {
  if (!isPhoneMatrixId(userId)) return const [];
  final saved = localNumberContacts.value;
  final contacts = saved != null && saved.userId == userId
      ? saved.contacts
      : const <LocalNumberContact>[];
  final keyword = typed.trim();
  if (keyword.isEmpty) return contacts;

  final digits = _numberSearch.hasMatch(keyword)
      ? keyword.replaceAll(_notDigit, '')
      : '';
  final matches = [
    for (final contact in contacts)
      if (contact.name.toLowerCase().contains(keyword.toLowerCase()) ||
          (digits.isNotEmpty &&
              contact.number.replaceAll(_notDigit, '').contains(digits)))
        contact,
  ];
  if (matches.isEmpty &&
      !keyword.startsWith('+') &&
      isPhoneShaped(keyword) &&
      // Fewer digits than this is still being typed.
      keyword.replaceAll(_notDigit, '').length >= 6 &&
      PhoneNumberParser().parseRecipientToE164(keyword) == null) {
    return [LocalNumberContact(name: '', number: keyword)];
  }
  return matches;
}

/// Lists the contacts saved without a country code. Picking one asks for the
/// country, as writing an email to it does.
class LocalNumberContactsSliver extends StatelessWidget {
  const LocalNumberContactsSliver({
    super.key,
    required this.userId,
    required this.textEditingController,
    required this.onTap,
  });

  /// The signed-in account.
  final String? userId;
  final TextEditingController textEditingController;
  final void Function(BuildContext context, PresentationContact contact) onTap;

  Future<void> _pick(
    BuildContext context,
    String userId,
    LocalNumberContact contact,
  ) async {
    final e164 = await resolvePhoneNumber(
      context,
      contact.number,
      name: contact.name,
      errorText: L10n.of(context)!.invalidPhoneNumber,
    );
    if (e164 == null) return;
    hostCountryChosen?.call(contact.number, e164);
    if (!context.mounted) return;
    onTap(
      context,
      PresentationContact(
        matrixId: phoneMatrixId(e164, myUserId: userId),
        displayName: contact.name.isEmpty ? e164 : contact.name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        textEditingController,
        localNumberContacts,
      ]),
      builder: (context, _) {
        final contacts = visibleLocalNumbers(
          userId,
          textEditingController.text,
        );
        return SliverList.builder(
          itemCount: contacts.length,
          itemBuilder: (context, index) {
            final contact = contacts[index];
            final named = contact.name.isNotEmpty;
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.phone_outlined)),
              title: Text(named ? contact.name : contact.number),
              subtitle: named ? Text(contact.number) : null,
              onTap: () => _pick(context, userId!, contact),
            );
          },
        );
      },
    );
  }
}
