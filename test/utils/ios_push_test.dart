import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:mockito/mockito.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';
import 'package:twake_chat/utils/background_push.dart';
import 'package:twake_chat/utils/platform_infos.dart';

import '../domain/usecase/room/send_text_message_interactor_test.mocks.dart';
import '../fake_client.dart';

/// NumberInbox sends iPhone notifications through Firebase, with the alert set
/// by our gateway.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockClient client;
  late BackgroundPush push;

  setUp(() async {
    PlatformInfos.isTestingForIOS = true;
    client = MockClient();
    when(client.getPushers()).thenAnswer((_) async => []);
    when(client.isLogged()).thenReturn(true);
    push = BackgroundPush.clientOnly(await getClient());
    push.client = client;
  });

  tearDown(() {
    PlatformInfos.isTestingForIOS = false;
    hostChatOpened = null;
  });

  test('an iPhone pusher carries no Apple payload of its own', () async {
    await push.setupPusher(
      gatewayUrl: 'http://gateway/_matrix/push/v1/notify',
      token: 'firebase-token',
    );

    final pusher =
        verify(
              client.postPusher(captureAny, append: anyNamed('append')),
            ).captured.single
            as Pusher;
    expect(pusher.pushkey, 'firebase-token');
    expect(pusher.data.additionalProperties, isEmpty);
  });

  test('an iPhone registers its Firebase token, not the Apple one', () {
    final source = File('lib/utils/background_push.dart').readAsStringSync();

    expect(source, isNot(contains('invokeMethod("getToken")')));
    expect(source, isNot(contains('default_payload')));
  });

  test('tells the host when a notification opens chat', () async {
    var opened = 0;
    hostChatOpened = () => opened++;

    await push.iOSUserSelectedNoti({'room_id': '!room:example.com'});

    expect(opened, 1);
  });

  // The notification chat makes itself while the app is open.
  test('tells the host when a notification made by chat opens it', () async {
    var opened = 0;
    hostChatOpened = () => opened++;

    await push.onSelectNotification(
      const NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotification,
        payload: '{"room_id": "!room:example.com"}',
      ),
    );

    expect(opened, 1);
  });
}
