import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/embedding/host_theme.dart';

void main() {
  final reports = <ThemeData>[];
  void record() => reports.add(hostTheme.value!);

  setUp(() {
    hostTheme.value = null;
    reports.clear();
    hostTheme.addListener(record);
  });
  tearDown(() => hostTheme.removeListener(record));

  final light = ThemeData(brightness: Brightness.light);
  final dark = ThemeData(brightness: Brightness.dark);

  Widget chat(ThemeData theme) => Theme(
    data: theme,
    child: const ShareThemeWithHost(child: SizedBox()),
  );

  testWidgets('reports the theme chat is showing', (tester) async {
    await tester.pumpWidget(chat(light));
    await tester.pump();
    expect(hostTheme.value?.brightness, Brightness.light);
  });

  testWidgets('reports again when the theme changes', (tester) async {
    await tester.pumpWidget(chat(light));
    await tester.pump();
    await tester.pumpWidget(chat(dark));
    await tester.pump();
    expect(reports.map((theme) => theme.brightness), [
      Brightness.light,
      Brightness.dark,
    ]);
  });

  testWidgets('a rebuild with the same theme reports nothing', (tester) async {
    await tester.pumpWidget(chat(light));
    await tester.pump();
    await tester.pumpWidget(chat(light));
    await tester.pump();
    expect(reports, hasLength(1));
  });

  testWidgets('a host rebuilding on the report causes no error', (
    tester,
  ) async {
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: hostTheme,
        builder: (_, _, _) => chat(dark),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(hostTheme.value?.brightness, Brightness.dark);
  });

  testWidgets('chat removed before the report is delivered', (tester) async {
    await tester.pumpWidget(chat(light), phase: EnginePhase.build);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
