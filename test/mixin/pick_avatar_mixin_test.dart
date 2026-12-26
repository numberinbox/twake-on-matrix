import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:twake_chat/app_state/success.dart';
import 'package:twake_chat/domain/model/extensions/xfile/xfile_extension.dart';
import 'package:twake_chat/presentation/mixins/pick_avatar_mixin.dart';
import 'package:twake_chat/presentation/model/pick_avatar_state.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakePlatformFile extends PlatformFile {
  FakePlatformFile({required this.name, required this.filePath, this.bytes});

  @override
  final String name;
  final String filePath;
  final Uint8List? bytes;

  @override
  Uri get uri => Uri.file(filePath);
  @override
  XFile get xFile => XFile(filePath);
  @override
  int? lengthSync() => bytes?.length;
  @override
  Future<int?> length() async => lengthSync();
  @override
  Future<Uint8List> readAsBytes() async => bytes!;
  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes!);
}

class MockPickAvatarMixin with PickAvatarMixin {}

void main() {
  group('pickAvatarMixin test on Web', () {
    late PickAvatarMixin mockPickAvatarMixin;

    setUp(() {
      mockPickAvatarMixin = MockPickAvatarMixin();
    });

    test(
      'GIVEN pick file with size is 5MB'
      'THEN pickAvatarUIState should be GetAvatarOnWebUIStateSuccess',
      () async {
        final file = File('test1.png');
        final fileBytes = Uint8List.fromList(
          List.generate(5 * 1024 * 1024, (index) => index % 256),
        );
        await file.writeAsBytes(fileBytes);
        final pickedFile = FakePlatformFile(
          name: 'test1.png',
          filePath: file.path,
          bytes: fileBytes,
        );

        final matrixFile = await pickedFile.xFile
            .toMatrixFileOnWeb();

        await mockPickAvatarMixin.handlePickAvatarOnWeb(pickedFile);
        final result = mockPickAvatarMixin.pickAvatarUIState.value
            .getSuccessOrNull<GetAvatarOnWebUIStateSuccess>();

        expect(result?.matrixFile?.bytes, matrixFile.bytes);
        expect(result?.matrixFile?.name, matrixFile.name);
        expect(result?.matrixFile?.mimeType, matrixFile.mimeType);

        await file.delete();
      },
    );

    test('GIVEN pick file with size is 11MB'
        'THEN pickAvatarUIState should be GetAvatarInitialUIState'
        'THEN show snackbar with message file too big', () async {
      final file = File('test1.png');
      final fileBytes = Uint8List.fromList(
        List.generate(11 * 1024 * 1024, (index) => index % 256),
      );
      await file.writeAsBytes(fileBytes);
      final pickedFile = FakePlatformFile(
          name: 'test1.png',
          filePath: file.path,
          bytes: fileBytes,
        );

      await mockPickAvatarMixin.handlePickAvatarOnWeb(pickedFile);

      expect(
        mockPickAvatarMixin.pickAvatarUIState.value.getFailureOrNull(),
        isA<GetAvatarBigSizeUIStateFailure>(),
      );

      await file.delete();
    });
  });
}
