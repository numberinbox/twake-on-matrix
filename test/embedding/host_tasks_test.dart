import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/config/go_routes/app_routes.dart';
import 'package:twake_chat/embedding/host_tasks.dart';
import 'package:twake_chat/providers/active_matrix_client_provider.dart';
import 'package:twake_chat/widgets/twake_app.dart';

const _room = '!abc:numberinbox.test';
const _event = r'$Ev-1_x';

class _Client extends Fake implements Client {
  Room? room;

  @override
  Room? getRoomById(String id) => id == _room ? room : null;
}

class _Room extends Fake implements Room {
  Event? event;
  Object? error;

  @override
  String get id => _room;

  @override
  Membership membership = Membership.join;

  @override
  Event? get lastEvent => null;

  @override
  Future<Event?> getEventById(String id) async {
    if (error != null) throw error!;
    return id == _event ? event : null;
  }
}

class _Event extends Fake implements Event {
  _Event({this.redacted = false});

  @override
  final bool redacted;

  @override
  Map<String, Object?> get content => {};

  @override
  String get eventId => _event;
}

class _Timeline extends Fake implements Timeline {
  @override
  final Map<String, Map<String, Set<Event>>> aggregatedEvents = {};
}

void main() {
  late _Client client;
  late _Room room;
  late ProviderContainer container;
  late HostTasks chat;

  setUp(() {
    room = _Room()..event = _Event();
    client = _Client()..room = room;
    container = ProviderContainer.test(
      overrides: [activeMatrixClientProvider.overrideWith((ref) => client)],
    );
    chat = HostTasks(container);
    TwakeApp.router.go('/');
  });

  tearDown(() => hostMakeTask = null);

  Uri location() => TwakeApp.router.routeInformationProvider.value.uri;

  test('a link names the room and the message', () {
    final link = chatTaskLink(_room, _event);

    expect(link, r'matrix:roomid/abc:numberinbox.test/e/Ev-1_x');
    // As other Matrix apps read it.
    final parts = link.parseIdentifierIntoParts();
    expect(parts?.primaryIdentifier, _room);
  });

  test('a task takes the first line of the message', () {
    expect(firstLine('\n  Lunch on Friday?  \nAt noon.'), 'Lunch on Friday?');
    expect(firstLine(''), '');
  });

  testWidgets('opens the message a link names', (tester) async {
    final found = chat.open(chatTaskLink(_room, _event));
    await tester.pump();

    expect(await found, isTrue);
    expect(
      location().toString(),
      const RoomRoute(roomid: _room, event: _event).location,
    );
  });

  for (final (cause, change) in <(String, void Function())>[
    ('the message was deleted', () => room.event = _Event(redacted: true)),
    ('there is no such message', () => room.event = null),
    ('I have left the chat', () => room.membership = Membership.leave),
    ('the chat is gone', () => client.room = null),
  ]) {
    test('says it is gone when $cause', () async {
      change();
      final before = location();

      expect(await chat.open(chatTaskLink(_room, _event)), isFalse);
      expect(location(), before);
    });
  }

  test('a failed lookup is not taken for a deleted message', () async {
    room.error = Exception('offline');

    await expectLater(
      chat.open(chatTaskLink(_room, _event)),
      throwsA(isA<Exception>()),
    );
  });

  group('Make a task', () {
    Event message(
      String body, {
      String type = MessageTypes.Text,
      EventStatus status = EventStatus.synced,
    }) => Event(
      type: EventTypes.Message,
      content: {'msgtype': type, 'body': body},
      eventId: _event,
      senderId: '@+12125550123:numberinbox.test',
      originServerTs: DateTime(2027, 1, 5),
      status: status,
      room: room,
    );

    test('fills the task with the first line, without the quote', () {
      final made = <(String, String)>[];
      hostMakeTask = (title, link) => made.add((title, link));

      makeTaskFrom(
        message('> <@a:numberinbox.test> Earlier\n\nBring cake\nAt noon'),
        _Timeline(),
      );

      expect(made, [('Bring cake', chatTaskLink(_room, _event))]);
    });

    test(
      'is offered for a sent text message, with a host that keeps tasks',
      () {
        expect(canMakeTask(message('hi')), isFalse);
        hostMakeTask = (_, _) {};
        expect(canMakeTask(message('hi')), isTrue);
        expect(
          canMakeTask(message('a.png', type: MessageTypes.Image)),
          isFalse,
        );
        expect(canMakeTask(message('hi', status: EventStatus.error)), isFalse);
        expect(
          canMakeTask(message('hi', status: EventStatus.sending)),
          isFalse,
        );
      },
    );
  });

  test('opens no other kind of link', () async {
    for (final link in [
      'https://matrix.to/#/$_room/$_event',
      'matrix:u/someone:numberinbox.test',
      'numberinbox:email/abc',
      'not a link ::',
    ]) {
      expect(await chat.open(link), isFalse);
    }
  });
}
