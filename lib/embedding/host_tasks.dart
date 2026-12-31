import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/config/go_routes/app_routes.dart';
import 'package:twake_chat/providers/active_matrix_client_provider.dart';
import 'package:twake_chat/utils/matrix_sdk_extensions/thread/thread_rules.dart';
import 'package:twake_chat/widgets/twake_app.dart';

/// Set by a host app that keeps tasks: opens its task form, filled in. A message
/// offers "Make a task" only when it is set.
void Function(String title, String link)? hostMakeTask;

/// What a task keeps to find a message again, as Matrix writes it
/// (`matrix:roomid/…/e/…`).
String chatTaskLink(String roomId, String eventId) => Uri(
  scheme: 'matrix',
  pathSegments: ['roomid', roomId.substring(1), 'e', eventId.substring(1)],
).toString();

/// Whether [message] can be made into a task.
bool canMakeTask(Event message) =>
    hostMakeTask != null &&
    message.messageType == MessageTypes.Text &&
    !message.redacted &&
    message.status.isSent;

void makeTaskFrom(Event message, Timeline timeline) => hostMakeTask?.call(
  firstLine(
    message
        .getDisplayEvent(timeline)
        .calcUnlocalizedBody(
          hideReply: true,
          hideEdit: true,
          plaintextBody: true,
        ),
  ),
  chatTaskLink(message.room.id, message.eventId),
);

/// The first line of [text] with anything on it.
String firstLine(String text) => text
    .split('\n')
    .map((line) => line.trim())
    .firstWhere((line) => line.isNotEmpty, orElse: () => '');

/// Opens, for a host app, the message a task was made from.
class HostTasks {
  HostTasks(this._container);

  final ProviderContainer _container;

  /// Shows the message [link] names; false when it is gone, or [link] is not a
  /// message's. Throws when the server can't be asked.
  Future<bool> open(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'matrix') return false;
    final [kind, room, event, id] = uri.pathSegments.length == 4
        ? uri.pathSegments
        : const ['', '', '', ''];
    if (kind != 'roomid' || event != 'e') return false;

    final chat = _container
        .read(activeMatrixClientProvider)
        ?.getRoomById('!$room');
    if (chat == null || chat.membership != Membership.join) return false;
    final message = await chat
        .getEventById('\$$id')
        .timeout(const Duration(seconds: 10));
    if (message == null || message.redacted) return false;

    final thread = ThreadRules.threadRootOf(message);
    final target = thread == null
        ? RoomRoute(roomid: chat.id, event: message.eventId).location
        : ThreadRoute(
            roomid: chat.id,
            rootid: thread,
            event: message.eventId,
          ).location;
    // Going where it already is would not scroll to the message again.
    if (TwakeApp.router.routeInformationProvider.value.uri.toString() ==
        target) {
      TwakeApp.router.go(const RoomsRoute().location);
      await WidgetsBinding.instance.endOfFrame;
    }
    TwakeApp.router.go(target);
    return true;
  }
}
