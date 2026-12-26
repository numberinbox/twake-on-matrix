import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twake_chat/main.dart';
import 'package:twake_chat/widgets/twake_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a host gets the app and its container, and runApp is not used',
    () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer.test();
      final mounted = <(Widget, ProviderContainer)>[];
      final before = WidgetsBinding.instance.rootElement;

      await startGui(container, mount: (app, host) => mounted.add((app, host)));

      expect(mounted, hasLength(1));
      final (app, host) = mounted.single;
      expect(host, same(container));
      expect(app, isA<UncontrolledProviderScope>());
      app as UncontrolledProviderScope;
      expect(app.container, same(container));
      expect(app.child, isA<TwakeApp>());
      expect(WidgetsBinding.instance.rootElement, same(before));
    },
  );
}
