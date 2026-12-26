import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/di/global/get_it_initializer.dart';
import 'package:twake_chat/domain/contact/entities/contact_source_kind.dart';
import 'package:twake_chat/domain/contact/entities/contact_source_value.dart';
import 'package:twake_chat/domain/contact/entities/unified_contact.dart';
import 'package:twake_chat/domain/direct_chat/entities/gone_direct_chats.dart';
import 'package:twake_chat/domain/direct_chat/usecases/get_gone_direct_chats_usecase.dart';
import 'package:twake_chat/domain/direct_chat/usecases/get_gone_direct_chats_usecase.provider.dart';
import 'package:twake_chat/domain/usecase/search/search_recent_chat_interactor.dart';
import 'package:twake_chat/pages/contacts_tab/contacts_controller.dart';
import 'package:twake_chat/presentation/mixins/contacts_view_controller_mixin.dart';
import 'package:twake_chat/presentation/model/contact/get_presentation_contacts_success.dart';
import 'package:twake_chat/presentation/model/contact/presentation_contact.dart';
import 'package:twake_chat/presentation/model/contact/presentation_contact_success.dart';
import 'package:twake_chat/providers/active_user_id_provider.dart';


const _me = '@+12125550133:numberinbox.test';
const _sara = '@+12125550124:numberinbox.test';

class _Screen with ContactsViewControllerMixin {
  @override
  bool get enableRecentContacts => false;

  // The device permission check is not what is under test.
  @override
  bool get enablePhonebookLookup => false;
}

class _Client extends Fake implements Client {
  _Client(this.userID);

  @override
  final String? userID;

  @override
  List<Room> get rooms => const [];
}

class _NoneGone extends Fake implements GetGoneDirectChatsUseCase {
  @override
  GoneDirectChats execute() => const GoneDirectChats();
}

class _Recents extends SearchRecentChatInteractor {}

class _Contacts extends ContactsController {
  @override
  Stream<List<UnifiedContact>> build() => Stream.value(const [
    UnifiedContact(
      matrixId: _sara,
      canonicalDisplayName: 'Sara',
      sources: [ContactSourceValue(kind: ContactSourceKind.tomAddressBook)],
    ),
  ]);

  // Fetching from the server is not what is under test.
  @override
  Future<void> refresh({bool resolvePhonebook = false}) async {}
}

void main() {
  // Made inside the test: its debouncer must run on the test's fake clock.
  _Screen? current;
  _Screen screen() => current!;

  setUp(() {
    getIt.registerSingleton<SearchRecentChatInteractor>(_Recents());
    current = null;
  });

  tearDown(() async {
    current?.disposeContactsMixin();
    await getIt.reset();
  });

  Future<Object?> search(
    WidgetTester tester,
    String typed, {
    String me = _me,
  }) async {
    current?.disposeContactsMixin();
    current = _Screen();
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          activeUserIdProvider.overrideWithValue(me),
          contactsControllerProvider.overrideWith(_Contacts.new),
          getGoneDirectChatsUseCaseProvider.overrideWithValue(_NoneGone()),
        ],
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    ProviderScope.containerOf(
      context,
    ).listen(contactsControllerProvider, (_, _) {});
    await tester.pump();
    await tester.pump();
    screen().synchronizeContactsOnContactTab(
      context: context,
      client: _Client(me),
      matrixLocalizations: const MatrixDefaultLocalizations(),
    );
    // The keyword listener is attached after the permission check.
    await tester.pump();
    screen().textEditingController.text = typed;
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    return screen().presentationContactNotifier.value.fold(
      (_) => null,
      (success) => success,
    );
  }

  List<String?> saved(Object? state) =>
      state is GetPresentationContactsSuccess<PresentationContact>
      ? [for (final c in state.contacts) c.displayName]
      : const [];

  String? offered(Object? state) => state is PresentationExternalContactSuccess
      ? state.contact.matrixId
      : null;

  testWidgets('a typed number that is not saved offers that person', (
    tester,
  ) async {
    final state = await search(tester, '+1 212 555 0125');
    expect(offered(state), '@+12125550125:numberinbox.test');
  });

  testWidgets('a saved contact is found under their name however the number '
      'is typed', (tester) async {
    final state = await search(tester, '+1 (212) 555-0124');
    expect(screen().textEditingController.text, '+1 (212) 555-0124');
    expect(saved(state), ['Sara']);
    expect(offered(state), isNull);
  });

  testWidgets('my own number and text offer nobody', (tester) async {
    for (final typed in ['+12125550133', 'zed']) {
      expect(offered(await search(tester, typed)), isNull, reason: typed);
    }
  });

  testWidgets('another kind of account offers no phone person', (tester) async {
    final state = await search(tester, '+12125550125', me: '@alice:server');
    expect(offered(state), isNull);
  });
}
