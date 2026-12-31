import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/embedding/host_tasks.dart';
import 'package:twake_chat/pages/chat/events/message/message_content_with_timestamp_builder.dart';
import 'package:twake_chat/pages/chat/events/message/message_context_menu_action.dart';

import '../../../../lenient_database.dart';

late Room _room;

/// The menu a long press on a message shows on a phone.
List<MessageContextMenuAction> _menu() =>
    MessageContentWithTimestampBuilder.singleMessageContextMenuOf(
      Event(
        senderId: _room.client.userID!,
        type: EventTypes.Message,
        room: _room,
        eventId: r'$cake',
        status: EventStatus.synced,
        content: {'msgtype': MessageTypes.Text, 'body': 'Bring cake'},
        originServerTs: DateTime.utc(2027, 1, 5),
      ),
      canReply: true,
      canStartThread: true,
      canMoveToThread: false,
      canEdit: false,
      canSeeEditHistory: false,
      isSaved: false,
      canSeeSeenBy: false,
      canTranslate: false,
    );

void main() {
  setUpAll(() async => _room = await getLenientRoom('!task:example.com'));
  tearDown(() => hostMakeTask = null);

  test('a long press offers Make a task on the first page', () {
    hostMakeTask = (_, _) {};

    final first = MessageContextMenuAction.pagesOf(_menu()).first;

    expect(first, contains(MessageContextMenuAction.makeTask));
  });

  test('without a host that keeps tasks it is not offered', () {
    expect(_menu(), isNot(contains(MessageContextMenuAction.makeTask)));
  });

  testWidgets('Make a task pops makeTask', (tester) async {
    Object? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<Object?>(
                MaterialPageRoute<Object?>(
                  builder: (menuContext) => TextButton(
                    onPressed: () =>
                        MessageContextMenuAction.makeTask.onTap(menuContext),
                    child: const Text('menu'),
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('menu'));
    await tester.pumpAndSettle();

    expect(result, 'makeTask');
  });
}
