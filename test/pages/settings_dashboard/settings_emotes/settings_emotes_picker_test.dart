import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/di/global/get_it_initializer.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/pages/settings_dashboard/settings_emotes/settings_emotes.dart';
import 'package:twake_chat/providers/matrix_client_provider.dart';
import 'package:twake_chat/utils/responsive/responsive_utils.dart';
import 'package:twake_chat/widgets/twake_app.dart';

import '../../../utils/fake_file_picker.dart';

/// A real 1x1 PNG, so that the upload has a picture to describe.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

class _Client extends Fake implements Client {
  final uploads = <(String?, Uint8List)>[];

  @override
  Future<Uri> uploadContent(
    Uint8List file, {
    String? filename,
    String? contentType,
  }) async {
    uploads.add((filename, file));
    return Uri.parse('mxc://server/emote');
  }
}

class _Emotes extends EmotesSettings {
  const _Emotes();

  @override
  EmotesSettingsController createState() => _State();
}

class _State extends EmotesSettingsController {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  late FilePickerPlatform original;
  late _Client client;

  setUp(() {
    original = FilePickerPlatform.instance;
    client = _Client();
    getIt.registerSingleton(ResponsiveUtils());
  });
  tearDown(() async {
    FilePickerPlatform.instance = original;
    await GetIt.I.reset();
  });

  Future<(EmotesSettingsController, FakeFilePicker)> open(
    WidgetTester tester,
    List<PlatformFile> files,
  ) async {
    final picker = FakeFilePicker(files);
    FilePickerPlatform.instance = picker;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [matrixClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          navigatorKey: TwakeApp.routerKey,
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: ThemeData(extensions: [LinagoraTextThemeExtension.material()]),
          home: const _Emotes(),
        ),
      ),
    );
    return (tester.state<_State>(find.byType(_Emotes)), picker);
  }

  /// Runs the pick and lets the picture decoding, which is real work, finish.
  Future<void> pick(
    WidgetTester tester,
    EmotesSettingsController page, [
    ValueNotifier<ImagePackImageContent?>? target,
  ]) async {
    page.imagePickerAction(target ?? page.newImageController);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('cancelled uploads nothing', (tester) async {
    final (page, picker) = await open(tester, []);
    await pick(tester, page);
    expect(picker.asked, [(FileType.image, null)]);
    expect(client.uploads, isEmpty);
    expect(page.newImageController.value, isNull);
  });

  testWidgets('a picked picture is uploaded with its name', (tester) async {
    final (page, _) = await open(tester, [
      ChosenFile('smile.png', bytes: _png),
    ]);
    await pick(tester, page);
    for (var i = 0; i < 100 && client.uploads.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(seconds: 1));
    }
    expect(client.uploads.single.$1, 'smile.png');
    expect(client.uploads.single.$2, isNotEmpty);
    expect(page.newImageController.value?.url.toString(), 'mxc://server/emote');
  });

  testWidgets('leaving during the read causes no error', (tester) async {
    final read = Completer<void>();
    final (page, _) = await open(tester, [
      ChosenFile('smile.png', bytes: _png, gate: read),
    ]);
    final target = ValueNotifier<ImagePackImageContent?>(null);
    page.imagePickerAction(target);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    read.complete();
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
  });
}
