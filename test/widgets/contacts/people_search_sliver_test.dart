import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:twake_chat/config/themes.dart';
import 'package:twake_chat/domain/contact/entities/unified_contact.dart';
import 'package:twake_chat/domain/people_search/entities/person.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/utils/responsive/responsive_utils.dart';
import 'package:twake_chat/pages/contacts_tab/providers/unified_contact_read_providers.dart';
import 'package:twake_chat/pages/new_private_chat/widget/no_contacts_found.dart';
import 'package:twake_chat/providers/active_user_id_provider.dart';
import 'package:twake_chat/widgets/contacts/people_search_providers.dart';
import 'package:twake_chat/widgets/contacts/people_search_sliver.dart';
import 'package:twake_chat/widgets/contacts/person_list_item.dart';
import 'package:twake_chat/widgets/twake_components/twake_loading/twake_progress_indicator.dart';

const _me = '@me:server';

void main() {
  setUpAll(() => GetIt.instance.registerSingleton(ResponsiveUtils()));
  tearDownAll(() => GetIt.instance.reset());

  group('PeopleSearchSliver directory search', _directorySearchTests);
  group('PeopleSearchSliver own user', _ownUserTests);
  group('PeopleSearchSliver typed phone number', _typedNumberTests);
}

void _typedNumberTests() {
  const me = '@+12125550133:numberinbox.test';
  const them = '@+12125550124:numberinbox.test';

  testWidgets('offersThatPersonWithoutSearchingTheServer', (tester) async {
    await _pumpSliver(
      tester,
      keyword: '+1 (212) 555-0124',
      ownId: me,
      directory: (_) async => fail('the server must not be asked'),
    );
    await tester.pump();

    expect(_listedIds(tester), [them]);
  });

  testWidgets('ofAKnownPerson_listsThemOnce', (tester) async {
    await _pumpSliver(
      tester,
      keyword: '+1 212 555 0124',
      ownId: me,
      known: const [Person(matrixId: them, displayName: 'Sara')],
    );
    await tester.pump();

    expect(_listedIds(tester), [them]);
  });

  testWidgets('myOwnNumber_isNotOffered', (tester) async {
    await _pumpSliver(tester, keyword: '+12125550133', ownId: me);
    await tester.pump();

    expect(_listedIds(tester), isEmpty);
  });

  testWidgets('forAnotherKindOfAccount_offersNobody', (tester) async {
    await _pumpSliver(tester, keyword: '+12125550124');
    await tester.pump();

    expect(_listedIds(tester), isEmpty);
  });

  testWidgets('withMatchesShownElsewhere_doesNotSayNobodyWasFound', (
    tester,
  ) async {
    await _pumpSliver(
      tester,
      keyword: 'zzz',
      listedElsewhere: (_, typed) => typed == 'zzz',
    );
    await tester.pump();

    expect(find.byType(NoContactsFound), findsNothing);
  });
}

void _directorySearchTests() {
  testWidgets('whileLoading_showsALoaderNotNoResults', (tester) async {
    final pending = Completer<List<Person>>();
    await _pumpSliver(
      tester,
      keyword: 'emma',
      directory: (_) => pending.future,
    );

    expect(find.byType(TwakeProgressIndicator), findsOneWidget);
    expect(find.text('On this server'), findsOneWidget);
    expect(find.byType(NoContactsFound), findsNothing);
  });

  testWidgets('onError_saysTheSearchFailed', (tester) async {
    await _pumpSliver(
      tester,
      keyword: 'emma',
      directory: (_) => Future.error(Exception('boom')),
    );
    await tester.pump();

    expect(find.text("Couldn't search the server"), findsOneWidget);
    expect(find.byType(NoContactsFound), findsNothing);
    expect(find.byType(TwakeProgressIndicator), findsNothing);
  });

  testWidgets('withResults_listsThemUnderOnThisServer', (tester) async {
    await _pumpSliver(
      tester,
      keyword: 'emma',
      directory: (_) async => const [
        Person(matrixId: '@emma:server', displayName: 'Emma'),
      ],
    );
    await tester.pump();

    expect(find.text('On this server'), findsOneWidget);
    expect(_listedIds(tester), ['@emma:server']);
    expect(find.byType(TwakeProgressIndicator), findsNothing);
  });

  testWidgets('withNoMatchAnywhere_showsNoResults', (tester) async {
    await _pumpSliver(tester, keyword: 'zzz');
    await tester.pump();

    expect(find.byType(NoContactsFound), findsOneWidget);
  });
}

void _ownUserTests() {
  testWidgets('typedOwnMatrixId_isNotListed', (tester) async {
    await _pumpSliver(tester, keyword: _me);
    await tester.pump();

    expect(_listedIds(tester), isEmpty);
  });

  testWidgets('ownEntryInKnownPeople_isNotListed', (tester) async {
    await _pumpSliver(
      tester,
      keyword: 'me',
      known: const [
        Person(matrixId: _me, displayName: 'Me'),
        Person(matrixId: '@mel:server', displayName: 'Mel'),
      ],
      directory: (_) async => const [Person(matrixId: _me)],
    );
    await tester.pump();

    expect(_listedIds(tester), ['@mel:server']);
  });

  testWidgets('ownEntryInRecents_isNotListed', (tester) async {
    await _pumpSliver(
      tester,
      keyword: '',
      recents: const [
        Person(matrixId: _me),
        Person(matrixId: '@ann:server'),
      ],
    );
    await tester.pump();

    expect(_listedIds(tester), ['@ann:server']);
  });
}

Future<void> _pumpSliver(
  WidgetTester tester, {
  required String keyword,
  List<Person> recents = const [],
  List<Person> known = const [],
  Future<List<Person>> Function(String term)? directory,
  String ownId = _me,
  bool Function(String? ownId, String typed)? listedElsewhere,
}) async {
  final controller = TextEditingController(text: keyword);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        activeUserIdProvider.overrideWithValue(ownId),
        recentPeopleProvider.overrideWith((ref) async => recents),
        knownPeopleProvider.overrideWith((ref) async => known),
        directoryPeopleProvider.overrideWith(
          (ref, term) => directory?.call(term) ?? Future.value(const []),
        ),
        hasDirectChatProvider.overrideWith((ref, matrixId) async => false),
        contactDisplayProvider.overrideWith(
          (ref, matrixId) async => UnifiedContact(matrixId: matrixId),
        ),
        contactAvatarProvider.overrideWith((ref, matrixId) => null),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          theme: TwakeThemes.buildTheme(context, Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                PeopleSearchSliver(
                  textEditingController: controller,
                  listedElsewhere: listedElsewhere,
                  onTap: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Iterable<String> _listedIds(WidgetTester tester) => tester
    .widgetList<PersonListItem>(find.byType(PersonListItem))
    .map((item) => item.matrixId);
