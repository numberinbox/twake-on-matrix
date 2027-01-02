import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_phone/numberinbox_phone.dart';
import 'package:twake_chat/data/contact/datasources/matrix_profile_datasource.dart';
import 'package:twake_chat/embedding/local_number_contacts.dart';
import 'package:twake_chat/embedding/person_name.dart';
import 'package:twake_chat/embedding/phone_number_resolver.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/pages/contacts_tab/providers/matrix_profile_providers.dart';
import 'package:twake_chat/presentation/model/contact/presentation_contact.dart';

const _me = '@+12125550133:numberinbox.test';
const _sara = LocalNumberContact(name: 'Sara', number: '081 234 5678');

class _NoProfiles implements MatrixProfileDatasource {
  @override
  Future<MatrixUserProfile?> fetchProfile(
    String matrixId, {
    bool fresh = false,
  }) async => null;
}

void main() {
  late List<PresentationContact> opened;
  late TextEditingController search;

  setUp(() {
    opened = [];
    search = TextEditingController();
    localNumberContacts.value = (userId: _me, contacts: const [_sara]);
  });

  tearDown(() => localNumberContacts.value = null);

  Future<void> pump(WidgetTester tester, {String userId = _me}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          matrixProfileDatasourceProvider.overrideWithValue(_NoProfiles()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                LocalNumberContactsSliver(
                  userId: userId,
                  textEditingController: search,
                  onTap: (context, contact) => opened.add(contact),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String code, String name) async {
    await tester.enterText(find.byKey(const Key('country_search')), name);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('country_$code')));
    await tester.pumpAndSettle();
  }

  testWidgets('lists the name and the number as saved', (tester) async {
    await pump(tester);
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('081 234 5678'), findsOneWidget);
  });

  testWidgets('tapping asks the country, then opens that person', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Sara'));
    await tester.pumpAndSettle();
    expect(find.byType(CountryPickerSheet), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(opened, isEmpty);

    await choose(tester, 'TH', 'Thailand');
    expect(opened.single.matrixId, '@+66812345678:numberinbox.test');
    expect(opened.single.displayName, 'Sara');
  });

  testWidgets('a chosen country is told to the app around Chat', (
    tester,
  ) async {
    final chosen = <(String, String)>[];
    hostCountryChosen = (saved, number) => chosen.add((saved, number));
    addTearDown(() => hostCountryChosen = null);
    await pump(tester);
    await tester.tap(find.text('Sara'));
    await tester.pumpAndSettle();
    await choose(tester, 'TH', 'Thailand');

    expect(chosen, [('081 234 5678', '+66812345678')]);
  });

  testWidgets('a wrong country shows an error and opens nothing', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Sara'));
    await tester.pumpAndSettle();
    await choose(tester, 'US', 'United States');
    expect(find.text('Invalid phone number'), findsOneWidget);
    expect(opened, isEmpty);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
  });

  testWidgets('search finds them by name and by number', (tester) async {
    await pump(tester);
    for (final (typed, found) in [
      ('sar', true),
      ('2345', true),
      ('081-234', true),
      ('bob', false),
    ]) {
      search.text = typed;
      await tester.pumpAndSettle();
      expect(
        find.text('Sara'),
        found ? findsOneWidget : findsNothing,
        reason: typed,
      );
    }
  });

  testWidgets('a typed local number can be picked too', (tester) async {
    await pump(tester);
    search.text = '089 999 8888';
    await tester.pumpAndSettle();
    await tester.tap(find.text('089 999 8888'));
    await tester.pumpAndSettle();
    await choose(tester, 'TH', 'Thailand');
    expect(opened.single.matrixId, '@+66899998888:numberinbox.test');
    expect(opened.single.displayName, '+66899998888');
  });

  testWidgets('a full number or plain text adds no typed row', (tester) async {
    localNumberContacts.value = null;
    await pump(tester);
    for (final typed in ['+1 212 555 0124', 'hello', '12']) {
      search.text = typed;
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNothing, reason: typed);
    }
  });

  testWidgets('another account never sees the list', (tester) async {
    await pump(tester, userId: '@+12125550999:numberinbox.test');
    expect(find.text('Sara'), findsNothing);
    await pump(tester, userId: '@alice:server');
    search.text = '089 999 8888';
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('it follows later reads of the phone', (tester) async {
    await pump(tester);
    localNumberContacts.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Sara'), findsNothing);
  });

  test('what would be listed is known to the empty-state message', () {
    bool listed(String userId, String typed) =>
        visibleLocalNumbers(userId, typed).isNotEmpty;
    expect(listed(_me, ''), isTrue);
    expect(listed(_me, 'sara'), isTrue);
    expect(listed(_me, 'bob'), isFalse);
    expect(listed('@alice:server', ''), isFalse);
  });
}
