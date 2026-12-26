import 'package:twake_chat/pages/contacts_tab/contacts_tab.dart';
import 'package:twake_chat/pages/contacts_tab/contacts_tab_view_style.dart';
import 'package:twake_chat/pages/contacts_tab/empty_contacts_body.dart';
import 'package:twake_chat/pages/new_private_chat/widget/no_contacts_found.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twake_chat/embedding/local_number_contacts.dart';
import 'package:twake_chat/embedding/phone_number_resolver.dart';
import 'package:twake_chat/providers/active_user_id_provider.dart';

class SliverEmptyContacts extends StatelessWidget {
  const SliverEmptyContacts({required this.controller, super.key});

  final ContactsTabController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.presentationContactNotifier,
        controller.presentationPhonebookContactNotifier,
        controller.presentationRecentContactNotifier,
        localNumberContacts,
      ]),
      builder: (context, _) {
        final keyword = controller.textEditingController.text;
        if (controller.isLoadingContacts ||
            controller.hasVisibleContacts ||
            (keyword.isEmpty && controller.isWaitingContacts)) {
          return const SliverToBoxAdapter();
        }
        // Only a phone-number account ever has numbers without a country.
        if (localNumberContacts.value == null) return _empty(keyword);
        return Consumer(
          builder: (context, ref, _) =>
              visibleLocalNumbers(
                ref.watch(activeUserIdProvider),
                keyword,
              ).isEmpty
              ? _empty(keyword)
              : const SliverToBoxAdapter(),
        );
      },
    );
  }

  Widget _empty(String keyword) {
    if (keyword.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyContactBody(
          onRetrySyncContacts: controller.retrySynchronizeContacts,
        ),
      );
    }
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(
          left: ContactsTabViewStyle.padding,
          top: ContactsTabViewStyle.padding,
        ),
        child: NoContactsFound(keyword: keyword),
      ),
    );
  }
}
