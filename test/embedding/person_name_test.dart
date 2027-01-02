import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/data/assistant_consent/models/room_assistant_consent_reader.dart';
import 'package:twake_chat/data/datasource_impl/call/call_people.dart';
import 'package:twake_chat/data/datasource_impl/spaces/room_list_entry_mapper.dart';
import 'package:twake_chat/domain/matrix_events/call_event_types.dart';
import 'package:twake_chat/embedding/person_name.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/pages/chat/events/message/display_name_widget.dart';
import 'package:twake_chat/utils/room_status_extension.dart';

import '../fake_client.dart' show MockDatabase;

const _dana = '@+12125550134:numberinbox.test';

void main() {
  late Client client;

  setUp(() {
    client = Client('names', database: MockDatabase());
    hostPersonName = (number) => number == '+12125550134' ? 'Dana' : null;
  });
  tearDown(() => hostPersonName = null);

  Room directChat({String partner = _dana, String? name}) {
    final room = Room(
      id: '!dm',
      client: client,
      summary: RoomSummary.fromJson({
        'm.heroes': [partner],
      }),
    );
    client.rooms.add(room);
    client.accountData['m.direct'] = BasicEvent(
      type: 'm.direct',
      content: {
        partner: ['!dm'],
      },
    );
    if (name != null) {
      room.setState(
        StrippedStateEvent(
          type: EventTypes.RoomName,
          content: {'name': name},
          senderId: partner,
          stateKey: '',
        ),
      );
    }
    return room;
  }

  String listName(Room room) => roomListEntriesOf(
    [room],
    directChats: client.directChats,
    assistantConsent: const RoomAssistantConsentReader(),
  ).single.name;

  test(
    'the chat list and notifications call a direct chat after the contact',
    () {
      final room = directChat();
      expect(listName(room), 'Dana');
      expect(room.personRoomName(), 'Dana');
    },
  );

  test('a chat with a name of its own keeps it', () {
    final room = directChat(name: 'Book club');
    expect(listName(room), 'Book club');
    expect(room.personRoomName(), 'Book club');
  });

  test('an account that is not a number is left as it is', () {
    final room = directChat(partner: '@bot:numberinbox.test');
    expect(listName(room), room.getLocalizedDisplayname());
    expect(contactNameOf('@bot:numberinbox.test'), isNull);
  });

  testWidgets('a message shows its sender by contact name', (tester) async {
    final room = directChat(name: 'Book club');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DisplayNameWidget(
            event: Event(
              type: EventTypes.Message,
              content: {'msgtype': 'm.text', 'body': 'hi'},
              senderId: _dana,
              eventId: r'$1',
              originServerTs: DateTime(2027),
              room: room,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dana'), findsOneWidget);
  });

  testWidgets('"is typing" names the contact', (tester) async {
    final room = directChat(name: 'Book club');
    room.ephemerals['m.typing'] = BasicEvent(
      type: 'm.typing',
      content: {
        'user_ids': [_dana],
      },
    );
    client.accountData.remove('m.direct');
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Builder(
          builder: (built) {
            context = built;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(room.getLocalizedTypingText(L10n.of(context)!), contains('Dana'));
  });

  test('a call lists its people by contact name', () async {
    final room = directChat(name: 'Book club');
    room.setState(
      StrippedStateEvent(
        type: CallEventTypes.callMember,
        senderId: _dana,
        stateKey: '${_dana}_DEVICE',
        content: {'device_id': 'DEVICE', 'application': 'm.call'},
      ),
    );
    // Already loaded, as an opened call's room is.
    room.partial = false;
    final people = await CallPeople(client, room).watch().first;
    expect(people.single.displayName, 'Dana');
  });
}
