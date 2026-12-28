import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:twake_chat/domain/model/file_info/file_info.dart';
import 'package:twake_chat/domain/model/file_info/image_file_info.dart';
import 'package:twake_chat/domain/model/file_info/video_file_info.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';
import 'package:twake_chat/pages/chat/send_media_native_dialog/send_media_native_dialog.dart';

void main() {
  for (final file in <FileInfo>[
    ImageFileInfo('photo.jpg', filePath: 'photo.jpg'),
    VideoFileInfo('clip.mp4', filePath: 'clip.mp4'),
  ]) {
    testWidgets('enabled Send uses the gradient and returns ${file.fileName}', (
      tester,
    ) async {
      SendMediaNativeResult? sent;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [LinagoraTextThemeExtension.material()]),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => sent = await SendMediaNativeDialog.show(
                  context,
                  files: [file],
                  pendingText: 'Caption',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final send = find.byType(FloatingActionButton);
      expect(send, findsOneWidget);
      final brandedInk = find.descendant(
        of: send,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Ink &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).gradient is LinearGradient,
        ),
      );
      expect(brandedInk, findsOneWidget);
      final gradient =
          (tester.widget<Ink>(brandedInk).decoration as BoxDecoration).gradient!
              as LinearGradient;
      expect(gradient.colors, const [
        Color(0xFFC12692),
        Color(0xFFB82CA9),
        Color(0xFF9D3BC1),
      ]);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(sent?.caption, 'Caption');
      expect(sent?.files, [file]);
    });
  }

  testWidgets('disabled media Send keeps its normal fill', (tester) async {
    final theme = ThemeData(
      extensions: [LinagoraTextThemeExtension.material()],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: const SendMediaNativeDialog(files: []),
      ),
    );
    await tester.pumpAndSettle();

    final button = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(button.onPressed, isNull);
    expect(button.backgroundColor, theme.disabledColor);
    expect(button.child, isA<Icon>());
  });

  testWidgets('focuses the caption field when it opens', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [LinagoraTextThemeExtension.material()]),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => SendMediaNativeDialog.show(
                context,
                files: [ImageFileInfo('photo.jpg', filePath: 'photo.jpg')],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final caption = tester.widget<EditableText>(find.byType(EditableText));
    expect(caption.focusNode.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });
}
