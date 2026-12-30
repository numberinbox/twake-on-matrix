import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/config/app_config.dart';
import 'package:twake_chat/utils/call_ring_notification.dart';
import 'package:twake_chat/utils/push_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  late List<Object?> cancelled;

  setUp(() {
    cancelled = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getActiveNotifications') {
            return [
              {'id': 1, 'channelId': AppConfig.pushNotificationsChannelId},
              {'id': 2, 'channelId': CallRingNotification.channelId},
              // A host app's own notification.
              {'id': 3, 'channelId': 'New Email'},
            ];
          }
          if (call.method == 'cancel') {
            cancelled.add((call.arguments as Map)['id']);
          }
          if (call.method == 'cancelAll') cancelled.add('all');
          return null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('on Android, reading every chat clears only chat', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlugin();
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();

    await cancelChatNotifications(FlutterLocalNotificationsPlugin());

    expect(cancelled, [1, 2]);
  });

  group('on iPhone', () {
    const apn = MethodChannel('twake_apn');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      FlutterLocalNotificationsPlugin();
      FlutterLocalNotificationsPlatform.instance =
          IOSFlutterLocalNotificationsPlugin();
    });
    tearDown(() => messenger.setMockMethodCallHandler(apn, null));

    test('only what is shown goes, not what is waiting', () async {
      messenger.setMockMethodCallHandler(apn, (call) async {
        cancelled.add(call.method);
        return null;
      });

      await cancelChatNotifications(FlutterLocalNotificationsPlugin());

      expect(cancelled, ['removeDelivered']);
    });

    test('an app that cannot do that clears everything', () async {
      // As the chat app on its own answers.
      messenger.setMockMethodCallHandler(apn, null);

      await cancelChatNotifications(FlutterLocalNotificationsPlugin());

      expect(cancelled, ['all']);
    });
  });
}
