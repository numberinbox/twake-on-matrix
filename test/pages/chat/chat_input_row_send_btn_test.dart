import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/pages/chat/chat_input_row_send_btn.dart';
import 'package:twake_chat/presentation/mixins/audio_mixin.dart';
import 'package:twake_chat/widgets/twake_components/twake_icon_button.dart';

Future<List<String>> _buttonNames(
  WidgetTester tester,
  AudioRecordState state, {
  String text = '',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: Scaffold(
        body: Center(
          child: ChatInputRowSendBtn(
            inputText: ValueNotifier(text),
            onTap: () {},
            audioRecordStateNotifier: ValueNotifier(state),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final names = <String>[];
  final icons = find.byType(SvgPicture);
  for (var i = 0; i < icons.evaluate().length; i++) {
    final node = tester.getSemantics(icons.at(i));
    expect(node, containsSemantics(isButton: true, hasTapAction: true));
    names.add(node.label);
  }
  return names;
}

void main() {
  testWidgets('a draft has branded Send and keeps the pending indicator', (
    tester,
  ) async {
    final text = ValueNotifier('Hello');
    final pending = ValueNotifier(false);
    final recording = ValueNotifier(AudioRecordState.initial);
    var sent = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: const Key('branded_send_appearance'),
              child: ChatInputRowSendBtn(
                inputText: text,
                audioRecordStateNotifier: recording,
                sendingNotifier: pending,
                onTap: () => sent++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byType(TwakeIconButton);
    final gradient =
        tester.widget<TwakeIconButton>(button).buttonDecoration?.gradient
            as LinearGradient?;
    expect(gradient?.colors, const [
      Color(0xFFC12692),
      Color(0xFFB82CA9),
      Color(0xFF9D3BC1),
    ]);
    await expectLater(
      find.byKey(const Key('branded_send_appearance')),
      matchesGoldenFile('goldens/numberinbox_chat_send.png'),
    );
    await tester.tap(button);
    expect(sent, 1);
    pending.value = true;
    await tester.pump();
    expect(button, findsNothing);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    text.dispose();
    pending.dispose();
    recording.dispose();
  });

  testWidgets('the send button has a name', (tester) async {
    final handle = tester.ensureSemantics();
    final names = await _buttonNames(
      tester,
      AudioRecordState.initial,
      text: 'Hello',
    );

    expect(names, ['Send']);
    handle.dispose();
  });

  testWidgets('the desktop record button has a name', (tester) async {
    final handle = tester.ensureSemantics();
    final names = await _buttonNames(tester, AudioRecordState.initial);

    expect(names, hasLength(1));
    expect(names.single, isNotEmpty);
    handle.dispose();
  });

  testWidgets('while recording on desktop, delete and send have distinct '
      'names', (tester) async {
    final handle = tester.ensureSemantics();
    final names = await _buttonNames(tester, AudioRecordState.recording);

    expect(names, hasLength(2));
    expect(names, everyElement(isNotEmpty));
    expect(names.toSet(), hasLength(2));
    final buttons = tester.widgetList<TwakeIconButton>(
      find.byType(TwakeIconButton),
    );
    expect(
      buttons.every((button) => button.buttonDecoration?.gradient == null),
      isTrue,
    );
    handle.dispose();
  });
}
