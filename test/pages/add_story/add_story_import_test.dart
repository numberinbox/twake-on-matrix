import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as provider;
import 'package:twake_chat/pages/add_story/add_story.dart';
import 'package:twake_chat/widgets/matrix.dart';

import '../../utils/fake_file_picker.dart';

/// Nothing was shared into the app.
class _Matrix extends Fake implements MatrixState {
  @override
  Map<String, Object?>? get shareContent => null;

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'matrix';
}

class _Story extends AddStoryPage {
  const _Story();

  @override
  AddStoryController createState() => _State();
}

class _State extends AddStoryController {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  late FilePickerPlatform original;
  setUp(() => original = FilePickerPlatform.instance);
  tearDown(() => FilePickerPlatform.instance = original);

  Future<(AddStoryController, FakeFilePicker)> open(
    WidgetTester tester,
    List<PlatformFile> files,
  ) async {
    final picker = FakeFilePicker(files);
    FilePickerPlatform.instance = picker;
    await tester.pumpWidget(
      provider.Provider<MatrixState>.value(
        value: _Matrix(),
        child: const ProviderScope(child: _Story()),
      ),
    );
    return (tester.state<_State>(find.byType(_Story)), picker);
  }

  testWidgets('cancelled changes nothing', (tester) async {
    final (story, picker) = await open(tester, []);
    story.importMedia();
    await tester.pump();
    expect(picker.asked, [(FileType.image, null)]);
    expect(story.image, isNull);
  });

  testWidgets('a picked picture is used with its name and contents', (
    tester,
  ) async {
    final (story, _) = await open(tester, [
      ChosenFile('sun.png', bytes: [7, 8]),
    ]);
    story.importMedia();
    await tester.pump();
    expect(story.image?.name, 'sun.png');
    expect(story.image?.bytes, [7, 8]);
  });

  testWidgets('leaving during the read causes no error', (tester) async {
    final read = Completer<void>();
    final (story, _) = await open(tester, [ChosenFile('sun.png', gate: read)]);
    story.importMedia();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    read.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
