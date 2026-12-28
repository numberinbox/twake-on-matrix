import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/config/numberinbox_chat_brand.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the dedicated Chat mark decodes as a square vector asset', () async {
    const asset = 'assets/images/numberinbox_chat_mark.svg';
    final source = await rootBundle.loadString(asset);
    expect(source, contains('<linearGradient'));
    final info = await vg.loadPicture(const SvgAssetLoader(asset), null);
    expect(info.size.width, greaterThan(0));
    expect(info.size.width, info.size.height);
    info.picture.dispose();
  });

  double contrast(Color first, Color second) {
    final values = [first.computeLuminance(), second.computeLuminance()]
      ..sort();
    return (values.last + 0.05) / (values.first + 0.05);
  }

  test('white content stays readable across the gradient', () {
    final colors = NumberInboxChatBrand.actionGradient.colors;
    for (var stop = 0; stop < colors.length - 1; stop++) {
      for (var sample = 0; sample <= 100; sample++) {
        final background = Color.lerp(
          colors[stop],
          colors[stop + 1],
          sample / 100,
        )!;
        expect(
          contrast(NumberInboxChatBrand.actionForeground, background),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
    for (final brightness in Brightness.values) {
      final (foreground, background) = NumberInboxChatBrand.selectedTab(
        brightness,
      );
      expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('the mark keeps its silhouette at UI sizes on light and dark', (
    tester,
  ) async {
    const proof = Key('chat_mark_sizes');
    final pictures = <Widget>[
      for (final size in [20.0, 24.0, 48.0, 56.0, 96.0])
        SvgPicture.asset(
          NumberInboxChatBrand.markAsset,
          width: size,
          height: size,
        ),
    ];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: proof,
            child: SizedBox(
              width: 330,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final background in [
                    Colors.white,
                    const Color(0xFF282C36),
                  ])
                    ColoredBox(
                      color: background,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: pictures,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(proof),
      matchesGoldenFile('goldens/numberinbox_chat_mark.png'),
    );
  });
}
