import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/di/global/get_it_initializer.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/pages/homeserver_picker/homeserver_picker.dart';
import 'package:twake_chat/providers/login_sessions_provider.dart';
import 'package:twake_chat/utils/responsive/responsive_utils.dart';
import 'package:twake_chat/widgets/twake_app.dart';

import '../../providers/fake_login_sessions.dart';
import '../../utils/fake_file_picker.dart';

class _Client extends Fake implements Client {
  final imported = <String>[];
  Object? error;

  @override
  Future<bool> importDump(String export) async {
    if (error != null) throw error!;
    imported.add(export);
    return true;
  }
}

void main() {
  late FilePickerPlatform original;
  late _Client client;
  late int logins;

  setUp(() {
    original = FilePickerPlatform.instance;
    client = _Client();
    logins = 0;
    getIt.registerSingleton(ResponsiveUtils());
  });
  tearDown(() async {
    FilePickerPlatform.instance = original;
    await GetIt.I.reset();
  });

  Future<HomeserverPickerController> open(
    WidgetTester tester,
    List<PlatformFile> files,
  ) async {
    FilePickerPlatform.instance = FakeFilePicker(files);
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sessions = FakeLoginSessions(
      loginClient: () async {
        logins++;
        return client;
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [loginSessionsProvider.overrideWithValue(sessions)],
        child: MaterialApp(
          navigatorKey: TwakeApp.routerKey,
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: ThemeData(extensions: [LinagoraTextThemeExtension.material()]),
          home: const HomeserverPicker(
            arg: HomeserverPickerArg(type: HomeserverPickerType.singleAccount),
          ),
        ),
      ),
    );
    await tester.pump();
    return tester.state<HomeserverPickerController>(
      find.byType(HomeserverPicker),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('cancelled restores nothing', (tester) async {
    final picker = await open(tester, []);
    unawaited(picker.restoreBackup());
    await settle(tester);
    expect(logins, 0);
    expect(client.imported, isEmpty);
  });

  testWidgets('a picked backup is imported as it is', (tester) async {
    final picker = await open(tester, [
      ChosenFile('backup.fluffybackup', bytes: utf8.encode('{"clients":1}')),
    ]);
    unawaited(picker.restoreBackup());
    await settle(tester);
    expect(client.imported, ['{"clients":1}']);
  });

  testWidgets('a broken backup is logged and leaves the page usable', (
    tester,
  ) async {
    client.error = const FormatException('broken backup');
    Logs().outputEvents.clear();
    final picker = await open(tester, [ChosenFile('backup.fluffybackup')]);
    unawaited(picker.restoreBackup());
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(
      Logs().outputEvents.map((e) => e.title),
      contains('HomeserverPicker::restoreBackup() [Exception]'),
    );
    expect(find.byType(HomeserverPicker), findsOneWidget);
  });

  testWidgets('leaving during the read causes no error', (tester) async {
    final read = Completer<void>();
    final picker = await open(tester, [
      ChosenFile('backup.fluffybackup', gate: read),
    ]);
    unawaited(picker.restoreBackup());
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    read.complete();
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
